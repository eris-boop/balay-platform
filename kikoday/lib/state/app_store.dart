import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/bot_engine.dart';
import '../models/app_models.dart';
import '../services/api_client.dart';
import '../services/rust_core.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';

class FriendRequestItem {
  final int requestId;
  final int userId;
  final String username;
  final String displayName;
  final Color avatarColor;
  final String statusText;

  const FriendRequestItem({
    required this.requestId,
    required this.userId,
    required this.username,
    required this.displayName,
    required this.avatarColor,
    this.statusText = '',
  });
}

class OnlineUserCandidate {
  final int id;
  final String username;
  final String displayName;
  final String statusText;
  final Color avatarColor;
  final bool online;
  final String relation; // none, pending_out, pending_in, accepted

  const OnlineUserCandidate({
    required this.id,
    required this.username,
    required this.displayName,
    required this.statusText,
    required this.avatarColor,
    required this.online,
    required this.relation,
  });

  String get initials {
    final parts = displayName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return displayName.isNotEmpty
        ? displayName.substring(0, displayName.length.clamp(1, 2)).toUpperCase()
        : '?';
  }
}

/// Pure online cloud AppStore backed exclusively by Hostinger MySQL API.
/// Zero fake friends, zero simulated replies, zero local demo fallback.
class AppStore extends ChangeNotifier {
  static const String _tokenKey = 'balay_auth_token';
  static const String _cachedUserKey = 'balay_cached_user_v1';
  static const String _moodKey = 'balay_mood_v2';

  final BalayApiClient api = BalayApiClient();
  final SparkleController sparkles = SparkleController();

  bool _loaded = false;
  bool get loaded => _loaded;

  bool isAuthenticated = false;
  bool get needsAuth => !isAuthenticated;
  bool get isOnlineCloud => isAuthenticated;

  int? userId;
  String userEmail = '';
  String userName = '';
  String userHandle = '';
  CoachId activeCoachId = CoachId.kiko;
  int mealTarget = 3;
  int waterTarget = 8;
  int sugarTarget = 25; // WHO recommended daily added sugar limit (g)
  int waterGlasses = 0;
  int focusMinutesToday = 0;
  int xp = 100;
  int streakDays = 1;
  bool mealReminder = true;
  bool runReminder = true;
  bool groupBotAutoJoin = true;

  // Weekly mood check-in faces (index 0..5 = Mon..Sat, values 0..4)
  int selectedDayIndex = 1;
  List<int> moodLevels = [2, 4, 3, 2, 4, 3];

  List<NoteItem> notes = [];
  List<MealScheduleSlot> mealSchedule = [];
  List<MealLog> mealLogs = [];
  List<RunSession> runs = [];
  List<Friend> friends = [];
  List<FriendRequestItem> friendRequests = [];
  List<ChatThread> threads = [];
  List<CalendarEvent> events = [];
  List<HabitItem> habits = [];
  Map<String, LangProgress> learning = {};

  LangProgress progressFor(String code) =>
      learning[code] ?? LangProgress(lang: code);

  List<CalendarEvent> eventsForDate(String ymd) =>
      events.where((e) => e.occursOnDate(ymd)).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  int eventCountForDate(String ymd) =>
      events.where((e) => e.occursOnDate(ymd)).length;

  int get todayCarbs => todayMeals.fold(0, (s, m) => s + m.carbsG);
  int get todaySugar => todayMeals.fold(0, (s, m) => s + m.sugarG);
  int get todayProtein => todayMeals.fold(0, (s, m) => s + m.proteinG);
  int get todayFat => todayMeals.fold(0, (s, m) => s + m.fatG);
  int get todayFiber => todayMeals.fold(0, (s, m) => s + m.fiberG);
  int get todaySodium => todayMeals.fold(0, (s, m) => s + m.sodiumMg);
  double get todaySugarTeaspoons => RustCore.sugarTeaspoons(todaySugar);
  int get completedHabitsCount => habits.where((h) => h.doneToday).length;

  final Set<String> typingThreadIds = {};
  String? lastSyncError;

  CoachProfile get activeCoach => CoachProfile.byId(activeCoachId);

  int get level => (xp ~/ 100) + 1;
  double get levelProgress => (xp % 100) / 100.0;
  int get levelPercent => xp % 100;

  List<MealLog> get todayMeals {
    final now = DateTime.now();
    return mealLogs
        .where((m) =>
            m.loggedAt.year == now.year &&
            m.loggedAt.month == now.month &&
            m.loggedAt.day == now.day)
        .toList();
  }

  int get todayCalories => todayMeals.fold(0, (s, m) => s + m.calories);
  int get completedNotesCount => notes.where((n) => n.done).length;
  int get pendingNotesCount => notes.where((n) => !n.done).length;
  int get totalUnreadChats =>
      threads.fold(0, (s, t) => s + t.unreadCount) + friendRequests.length;

  double get totalRunKmCompleted =>
      runs.where((r) => r.completed).fold(0.0, (s, r) => s + r.targetKm);

  RunSession? get nextRun {
    final upcoming = runs.where((r) => !r.completed).toList();
    return upcoming.isEmpty ? null : upcoming.first;
  }

  ChatThread get botThread => threads.firstWhere(
        (t) => t.kind == ChatKind.bot,
        orElse: () => ChatThread(
          id: 't_bot',
          title: activeCoach.name,
          subtitle: 'Asisten Harian • Siap bantu',
          kind: ChatKind.bot,
          hasBot: true,
          pinned: true,
          accentColor: activeCoach.primary,
          messages: const [],
        ),
      );

  bool hasMealTypeToday(MealType type) =>
      todayMeals.any((m) => m.type == type);

  String _id(String p) => '${p}_${DateTime.now().microsecondsSinceEpoch}';

  Color _hexColor(String? hex, Color fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceAll('#', '');
    final val = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return val != null ? Color(val) : fallback;
  }

  String _colorHex(Color c) =>
      '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  // ==================== BOOTSTRAP ====================

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Purge any legacy offline/demo keys so users are ALWAYS purely online!
      await prefs.remove('balay_demo_mode');
      await prefs.remove('balay_local_v1');
      await prefs.remove('kikoday_state_v1');

      final rawMood = prefs.getString(_moodKey);
      if (rawMood != null && rawMood.isNotEmpty) {
        final parsed = rawMood.split(',').map((e) => int.tryParse(e) ?? 3).toList();
        if (parsed.length == 6) moodLevels = parsed;
      }

      final savedToken = prefs.getString(_tokenKey);
      if (savedToken != null && savedToken.isNotEmpty) {
        api.token = savedToken;
        // Restore real signed-in user profile header immediately while cloud refreshes
        final cachedUserRaw = prefs.getString(_cachedUserKey);
        if (cachedUserRaw != null && cachedUserRaw.isNotEmpty) {
          try {
            final parsed = jsonDecode(cachedUserRaw);
            if (parsed is Map<String, dynamic>) _applyCloudUser(parsed);
          } catch (_) {}
        }
        try {
          await refreshCloudState();
          isAuthenticated = true;
          _loaded = true;
          notifyListeners();
          return;
        } on BalayApiException catch (e) {
          if (e.statusCode == 401) {
            api.token = null;
            await prefs.remove(_tokenKey);
            await prefs.remove(_cachedUserKey);
          } else {
            // Transient network/server glitch: NEVER kick user out of login!
            isAuthenticated = true;
            lastSyncError = e.message;
            _loaded = true;
            notifyListeners();
            return;
          }
        } catch (_) {
          isAuthenticated = true;
          lastSyncError = 'Koneksi sedang lambat. Tarik untuk sinkron ulang.';
          _loaded = true;
          notifyListeners();
          return;
        }
      }
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  Future<void> setDayMood(int dayIdx, int moodLevel) async {
    if (dayIdx < 0 || dayIdx >= moodLevels.length) return;
    selectedDayIndex = dayIdx;
    moodLevels = List<int>.from(moodLevels)..[dayIdx] = moodLevel.clamp(0, 4);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_moodKey, moodLevels.join(','));
    } catch (_) {}
  }

  // ==================== ONLINE AUTH ====================

  Future<void> register({
    required String displayName,
    required String username,
    required String email,
    required String password,
    String phone = '',
  }) async {
    final res = await api.post('auth/register', {
      'displayName': displayName.trim(),
      'username': username.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase(),
      'email': email.trim().toLowerCase(),
      'password': password,
      'phone': phone.trim(),
    });
    final token = res['token'].toString();
    api.token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    isAuthenticated = true;
    await refreshCloudState();
    sparkles.burst();
    notifyListeners();
  }

  Future<void> login({
    required String identifier,
    required String password,
  }) async {
    final res = await api.post('auth/login', {
      'identifier': identifier.trim().replaceFirst(RegExp(r'^@+'), ''),
      'password': password,
    });
    final token = res['token'].toString();
    api.token = token;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
    isAuthenticated = true;
    await refreshCloudState();
    sparkles.burst();
    notifyListeners();
  }

  Future<void> logout() async {
    if (isAuthenticated) {
      try {
        await api.post('auth/logout', {});
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_cachedUserKey);
    api.token = null;
    isAuthenticated = false;
    userId = null;
    userEmail = '';
    userName = '';
    userHandle = '';
    notes = [];
    mealSchedule = [];
    mealLogs = [];
    runs = [];
    friends = [];
    friendRequests = [];
    threads = [];
    events = [];
    learning = {};
    notifyListeners();
  }

  Future<void> refreshCloudState() async {
    final data = await api.get('state');
    final uMap = data['user'] as Map<String, dynamic>;
    _applyCloudUser(uMap);
    SharedPreferences.getInstance()
        .then((p) => p.setString(_cachedUserKey, jsonEncode(uMap)))
        .catchError((_) => false);

    notes = ((data['notes'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return NoteItem(
        id: '${j['id']}',
        title: (j['title'] ?? '').toString(),
        detail: (j['detail'] ?? '').toString(),
        timeLabel: (j['timeLabel'] ?? '').toString(),
        category: NoteCategory.values.firstWhere(
          (c) => c.name == j['category'],
          orElse: () => NoteCategory.harian,
        ),
        done: j['done'] == true,
        important: j['important'] == true,
        createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
      );
    }).toList();

    mealSchedule = ((data['mealSchedule'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return MealScheduleSlot(
        id: '${j['id']}',
        type: MealType.values.firstWhere(
          (t) => t.name == j['type'],
          orElse: () => MealType.siang,
        ),
        timeLabel: (j['timeLabel'] ?? '07:30').toString(),
        menuHint: (j['menuHint'] ?? '').toString(),
        enabled: j['enabled'] != false,
      );
    }).toList();

    mealLogs = ((data['mealLogs'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return MealLog(
        id: '${j['id']}',
        type: MealType.values.firstWhere(
          (t) => t.name == j['type'],
          orElse: () => MealType.siang,
        ),
        name: (j['name'] ?? '').toString(),
        calories: (j['calories'] as num?)?.toInt() ?? 400,
        carbsG: (j['carbsG'] as num?)?.toInt() ?? 0,
        sugarG: (j['sugarG'] as num?)?.toInt() ?? 0,
        proteinG: (j['proteinG'] as num?)?.toInt() ?? 0,
        fatG: (j['fatG'] as num?)?.toInt() ?? 0,
        fiberG: (j['fiberG'] as num?)?.toInt() ?? 0,
        sodiumMg: (j['sodiumMg'] as num?)?.toInt() ?? 0,
        healthScore: (j['healthScore'] as num?)?.toInt() ?? 7,
        glycemicLevel: (j['glycemicLevel'] ?? 'sedang').toString(),
        aiTip: (j['aiTip'] ?? '').toString(),
        loggedAt: DateTime.tryParse('${j['loggedAt']}') ?? DateTime.now(),
      );
    }).toList();

    waterGlasses = (data['waterGlasses'] as num?)?.toInt() ?? 0;
    focusMinutesToday = (data['focusMinutesToday'] as num?)?.toInt() ?? 0;

    habits = ((data['habits'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return HabitItem(
        id: '${j['id']}',
        title: (j['title'] ?? '').toString(),
        iconKey: (j['iconKey'] ?? 'star').toString(),
        colorHex: (j['colorHex'] ?? '#7BE2BA').toString(),
        streak: (j['streak'] as num?)?.toInt() ?? 0,
        doneToday: j['doneToday'] == true,
      );
    }).toList();

    runs = ((data['runs'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return RunSession(
        id: '${j['id']}',
        title: (j['title'] ?? 'Lari').toString(),
        dayLabel: (j['dayLabel'] ?? 'Hari ini').toString(),
        timeLabel: (j['timeLabel'] ?? '17:00').toString(),
        targetKm: (j['targetKm'] as num?)?.toDouble() ?? 3.5,
        targetMinutes: (j['targetMinutes'] as num?)?.toInt() ?? 25,
        location: (j['location'] ?? 'Taman Kota').toString(),
        completed: j['completed'] == true,
        actualSeconds: (j['actualSeconds'] as num?)?.toInt() ?? 0,
        friendIds: ((j['friendIds'] as List?) ?? []).map((x) => '$x').toList(),
      );
    }).toList();

    _applyFriendsAndRequests(data);

    final coach = activeCoach;
    final botMsgs = ((data['botMessages'] as List?) ?? [])
        .map((e) => _parseCloudMessage(e as Map<String, dynamic>))
        .toList();

    final botTh = ChatThread(
      id: 't_bot',
      title: coach.name,
      subtitle: 'Asisten Harian • Online',
      kind: ChatKind.bot,
      hasBot: true,
      pinned: true,
      accentColor: coach.primary,
      unreadCount: 0,
      messages: botMsgs,
    );

    final existingMsgMap = {for (final t in threads) t.id: t.messages};
    final serverThreads = ((data['threads'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      final tid = '${j['id']}';
      final kind = j['kind'] == 'group' ? ChatKind.group : ChatKind.direct;
      final members = ((j['members'] as List?) ?? [])
          .map((m) => '${(m as Map<String, dynamic>)['id']}')
          .where((id) => id != '$userId')
          .toList();
      final lastMsg = j['lastMessage'] is Map<String, dynamic>
          ? _parseCloudMessage(j['lastMessage'] as Map<String, dynamic>)
          : null;
      final prevMsgs = existingMsgMap[tid] ?? <ChatMessage>[];
      return ChatThread(
        id: tid,
        title: (j['title'] ?? 'Obrolan').toString(),
        subtitle: (j['subtitle'] ?? '').toString(),
        kind: kind,
        memberIds: members,
        hasBot: j['hasBot'] != false,
        pinned: false,
        accentColor: _hexColor(j['accentColor'] as String?, AppColors.purple),
        unreadCount: (j['unreadCount'] as num?)?.toInt() ?? 0,
        messages: prevMsgs.isNotEmpty ? prevMsgs : (lastMsg != null ? [lastMsg] : <ChatMessage>[]),
      );
    }).toList();

    threads = [botTh, ...serverThreads];

    events = ((data['events'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return CalendarEvent(
        id: '${j['id']}',
        title: (j['title'] ?? '').toString(),
        notes: (j['notes'] ?? '').toString(),
        eventDate: (j['eventDate'] ?? '').toString(),
        startTime: (j['startTime'] ?? '09:00').toString(),
        endTime: (j['endTime'] ?? '10:00').toString(),
        location: (j['location'] ?? '').toString(),
        colorHex: (j['colorHex'] ?? '#97B2FF').toString(),
        category: (j['category'] ?? 'kegiatan').toString(),
        completed: j['completed'] == true,
        repeatDays: (j['repeatDays'] ?? '').toString(),
        completedDates: ((j['completedDates'] as List?) ?? []).map((x) => '$x').toList(),
      );
    }).toList();

    final lrRaw = data['learning'];
    learning = {};
    if (lrRaw is Map<String, dynamic>) {
      for (final entry in lrRaw.entries) {
        final j = entry.value as Map<String, dynamic>;
        learning[entry.key] = LangProgress(
          lang: entry.key,
          level: (j['level'] as num?)?.toInt() ?? 1,
          xp: (j['xp'] as num?)?.toInt() ?? 0,
          completedNodes: ((j['completedNodes'] as List?) ?? []).map((x) => '$x').toList(),
        );
      }
    }

    lastSyncError = null;
    notifyListeners();
  }

  void _applyCloudUser(Map<String, dynamic> u) {
    userId = (u['id'] as num?)?.toInt();
    userName = (u['displayName'] ?? '').toString();
    userHandle = (u['username'] ?? '').toString();
    userEmail = (u['email'] ?? '').toString();
    activeCoachId = CoachProfile.byName(u['coachId'] as String?).id;
    mealTarget = (u['mealTarget'] as num?)?.toInt() ?? 3;
    waterTarget = (u['waterTarget'] as num?)?.toInt() ?? 8;
    sugarTarget = (u['sugarTarget'] as num?)?.toInt() ?? 25;
    mealReminder = u['mealReminder'] != false;
    runReminder = u['runReminder'] != false;
    groupBotAutoJoin = u['botAutoJoin'] != false;
    xp = (u['xp'] as num?)?.toInt() ?? 100;
    streakDays = (u['streakDays'] as num?)?.toInt() ?? 1;
  }

  void _applyFriendsAndRequests(Map<String, dynamic> data) {
    friends = ((data['friends'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return Friend(
        id: '${j['id']}',
        name: (j['displayName'] ?? j['username'] ?? '').toString(),
        handle: (j['username'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        statusText: (j['statusText'] ?? 'Aktif di Balay!').toString(),
        avatarColor: _hexColor(j['avatarColor'] as String?, AppColors.sky),
        online: j['online'] == true,
      );
    }).toList();

    friendRequests = ((data['friendRequests'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return FriendRequestItem(
        requestId: (j['requestId'] as num).toInt(),
        userId: (j['userId'] as num).toInt(),
        username: (j['username'] ?? '').toString(),
        displayName: (j['displayName'] ?? '').toString(),
        avatarColor: _hexColor(j['avatarColor'] as String?, AppColors.pink),
        statusText: (j['statusText'] ?? '').toString(),
      );
    }).toList();
  }

  ChatMessage _parseCloudMessage(Map<String, dynamic> j) {
    final cardRaw = j['card'];
    return ChatMessage(
      id: '${j['id']}',
      senderId: (j['senderId'] ?? 'bot').toString(),
      senderName: (j['senderName'] ?? '').toString(),
      text: (j['text'] ?? '').toString(),
      sentAt: DateTime.tryParse('${j['sentAt']}') ?? DateTime.now(),
      read: true,
      isBot: j['isBot'] == true,
      reaction: j['reaction'] as String?,
      replyPreview: j['replyPreview'] as String?,
      card: cardRaw is Map<String, dynamic> ? ChatActionCard.fromJson(cardRaw) : null,
    );
  }

  // ==================== PROFILE & COACH ====================

  void selectCoach(CoachId id) {
    activeCoachId = id;
    final coach = CoachProfile.byId(id);
    threads = threads.map((t) {
      if (t.kind == ChatKind.bot) {
        return ChatThread(
          id: t.id,
          title: coach.name,
          subtitle: 'Asisten Harian • Online',
          kind: ChatKind.bot,
          hasBot: true,
          pinned: true,
          accentColor: coach.primary,
          unreadCount: t.unreadCount,
          messages: [
            ...t.messages,
            ChatMessage(
              id: _id('m'),
              senderId: 'bot',
              senderName: coach.name,
              text: coach.greeting,
              sentAt: DateTime.now(),
              isBot: true,
            ),
          ],
        );
      }
      return t;
    }).toList();
    sparkles.burst();
    api.put('me', {'coachId': id.name}).catchError((_) => <String, dynamic>{});
    notifyListeners();
  }

  Future<void> updateProfile({
    String? name,
    int? mealGoal,
    int? waterGoal,
    int? sugarGoal,
    bool? mealRem,
    bool? runRem,
    bool? botAutoJoin,
  }) async {
    if (name != null && name.trim().isNotEmpty) userName = name.trim().toUpperCase();
    if (mealGoal != null) mealTarget = mealGoal.clamp(1, 8);
    if (waterGoal != null) waterTarget = waterGoal.clamp(4, 16);
    if (sugarGoal != null) sugarTarget = sugarGoal.clamp(10, 100);
    if (mealRem != null) mealReminder = mealRem;
    if (runRem != null) runReminder = runRem;
    if (botAutoJoin != null) groupBotAutoJoin = botAutoJoin;
    notifyListeners();
    try {
      await api.put('me', {
        'displayName': userName,
        'mealTarget': mealTarget,
        'waterTarget': waterTarget,
        'sugarTarget': sugarTarget,
        'mealReminder': mealReminder,
        'runReminder': runReminder,
        'botAutoJoin': groupBotAutoJoin,
      });
    } catch (_) {}
  }

  // ==================== NOTES ====================

  void addNote({
    required String title,
    String detail = '',
    String timeLabel = '',
    NoteCategory category = NoteCategory.harian,
    bool important = false,
  }) {
    final tempId = _id('n');
    notes = [
      NoteItem(
        id: tempId,
        title: title.trim(),
        detail: detail.trim(),
        timeLabel: timeLabel.trim(),
        category: category,
        important: important,
        createdAt: DateTime.now(),
      ),
      ...notes,
    ];
    xp += 10;
    sparkles.burst();
    notifyListeners();

    api.post('notes/add', {
      'title': title.trim(),
      'detail': detail.trim(),
      'timeLabel': timeLabel.trim(),
      'category': category.name,
      'important': important,
    }).then((res) {
      final serverId = '${res['id']}';
      notes = notes
          .map((n) => n.id == tempId
              ? NoteItem(
                  id: serverId,
                  title: n.title,
                  detail: n.detail,
                  timeLabel: n.timeLabel,
                  category: n.category,
                  done: n.done,
                  important: n.important,
                  createdAt: n.createdAt,
                )
              : n)
          .toList();
      notifyListeners();
    }).catchError((_) {});
  }

  void toggleNote(String id) {
    bool becameDone = false;
    notes = notes.map((n) {
      if (n.id == id) {
        becameDone = !n.done;
        if (becameDone) xp += 12;
        return n.copyWith(done: becameDone);
      }
      return n;
    }).toList();
    if (becameDone) sparkles.burst();
    notifyListeners();
    api.post('notes/toggle', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  void deleteNote(String id) {
    notes = notes.where((n) => n.id != id).toList();
    notifyListeners();
    api.post('notes/delete', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  void updateNote({
    required String id,
    required String title,
    String detail = '',
    String timeLabel = '',
    NoteCategory category = NoteCategory.harian,
    bool important = false,
  }) {
    notes = notes
        .map((n) => n.id == id
            ? n.copyWith(
                title: title.trim(),
                detail: detail.trim(),
                timeLabel: timeLabel.trim(),
                category: category,
                important: important,
              )
            : n)
        .toList();
    sparkles.burst();
    notifyListeners();
    api.post('notes/update', {
      'id': id,
      'title': title.trim(),
      'detail': detail.trim(),
      'timeLabel': timeLabel.trim(),
      'category': category.name,
      'important': important,
    }).catchError((_) => <String, dynamic>{});
  }

  // ==================== GOOGLE CALENDAR STYLE EVENTS ====================

  void addEvent({
    required String title,
    String notes = '',
    required String eventDate,
    String startTime = '09:00',
    String endTime = '10:00',
    String location = '',
    String colorHex = '#97B2FF',
    String category = 'kegiatan',
    String repeatDays = '',
  }) {
    final tempId = _id('ev');
    events = [
      ...events,
      CalendarEvent(
        id: tempId,
        title: title.trim(),
        notes: notes.trim(),
        eventDate: eventDate,
        startTime: startTime,
        endTime: endTime,
        location: location.trim(),
        colorHex: colorHex,
        category: category,
        repeatDays: repeatDays,
      ),
    ];
    xp += 10;
    sparkles.burst();
    notifyListeners();

    api.post('events/add', {
      'title': title.trim(),
      'notes': notes.trim(),
      'eventDate': eventDate,
      'startTime': startTime,
      'endTime': endTime,
      'location': location.trim(),
      'colorHex': colorHex,
      'category': category,
      'repeatDays': repeatDays,
    }).then((res) {
      final sid = '${res['id']}';
      events = events
          .map((e) => e.id == tempId
              ? CalendarEvent(
                  id: sid,
                  title: e.title,
                  notes: e.notes,
                  eventDate: e.eventDate,
                  startTime: e.startTime,
                  endTime: e.endTime,
                  location: e.location,
                  colorHex: e.colorHex,
                  category: e.category,
                  completed: e.completed,
                  repeatDays: e.repeatDays,
                  completedDates: e.completedDates,
                )
              : e)
          .toList();
      notifyListeners();
    }).catchError((_) {});
  }

  void updateEvent(CalendarEvent updated) {
    events = events.map((e) => e.id == updated.id ? updated : e).toList();
    sparkles.burst();
    notifyListeners();
    api.post('events/update', {
      'id': updated.id,
      'title': updated.title,
      'notes': updated.notes,
      'eventDate': updated.eventDate,
      'startTime': updated.startTime,
      'endTime': updated.endTime,
      'location': updated.location,
      'colorHex': updated.colorHex,
      'category': updated.category,
      'repeatDays': updated.repeatDays,
    }).catchError((_) => <String, dynamic>{});
  }

  void toggleEvent(String id, {String? dateYmd}) {
    bool doneNow = false;
    bool useDateKey = false;
    events = events.map((e) {
      if (e.id != id) return e;
      if (e.isRecurring && dateYmd != null) {
        useDateKey = true;
        final list = List<String>.from(e.completedDates);
        if (list.contains(dateYmd)) {
          list.remove(dateYmd);
        } else {
          list.add(dateYmd);
          doneNow = true;
          xp += 10;
        }
        return e.copyWith(completedDates: list);
      }
      doneNow = !e.completed;
      if (doneNow) xp += 10;
      return e.copyWith(completed: doneNow);
    }).toList();
    if (doneNow) sparkles.burst();
    notifyListeners();
    api.post('events/toggle', {
      'id': id,
      if (useDateKey && dateYmd != null) 'date': dateYmd,
    }).catchError((_) => <String, dynamic>{});
  }

  void deleteEvent(String id) {
    events = events.where((e) => e.id != id).toList();
    notifyListeners();
    api.post('events/delete', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  // ==================== LANGUAGE LEARNING (EN / DE / JA / ZH) ====================

  Future<void> completeLanguageUnit({
    required String langCode,
    required String unitId,
    required int xpEarned,
  }) async {
    final cur = progressFor(langCode);
    final nodes = List<String>.from(cur.completedNodes);
    if (!nodes.contains(unitId)) nodes.add(unitId);
    final newXp = cur.xp + xpEarned;
    final newLevel = (newXp ~/ 60) + 1;
    learning = {
      ...learning,
      langCode: cur.copyWith(xp: newXp, level: newLevel, completedNodes: nodes),
    };
    xp += xpEarned;
    sparkles.burst();
    notifyListeners();
    try {
      await api.post('learning/progress', {
        'lang': langCode,
        'level': newLevel,
        'xp': newXp,
        'completedNodes': nodes,
        'xpGain': xpEarned,
      });
    } catch (_) {}
  }

  Future<Map<String, dynamic>> askLanguageTutor({
    required String langCode,
    required String prompt,
    String mode = 'chat',
  }) async {
    final lv = progressFor(langCode).level;
    return await api.post('learning/tutor', {
      'lang': langCode,
      'level': lv,
      'prompt': prompt,
      'mode': mode,
    });
  }

  // ==================== MEALS & WATER ====================

  Future<Map<String, dynamic>> analyzeMealNutrition(String foodText) async {
    return await api.post('meals/analyze', {'text': foodText.trim()});
  }

  void logMeal({
    required MealType type,
    required String name,
    int? calories,
    int carbsG = 0,
    int sugarG = 0,
    int proteinG = 0,
    int fatG = 0,
    int fiberG = 0,
    int sodiumMg = 0,
    int healthScore = 7,
    String glycemicLevel = 'sedang',
    String aiTip = '',
  }) {
    final tempId = _id('ml');
    final cal = calories ?? type.defaultCalories;
    final cleanName = name.trim().isEmpty ? type.label : name.trim();
    mealLogs = [
      MealLog(
        id: tempId,
        type: type,
        name: cleanName,
        calories: cal,
        carbsG: carbsG,
        sugarG: sugarG,
        proteinG: proteinG,
        fatG: fatG,
        fiberG: fiberG,
        sodiumMg: sodiumMg,
        healthScore: healthScore,
        glycemicLevel: glycemicLevel,
        aiTip: aiTip,
        loggedAt: DateTime.now(),
      ),
      ...mealLogs,
    ];
    xp += 15;
    sparkles.burst();
    notifyListeners();

    api.post('meals/log', {
      'type': type.name,
      'name': cleanName,
      'calories': cal,
      'carbsG': carbsG,
      'sugarG': sugarG,
      'proteinG': proteinG,
      'fatG': fatG,
      'fiberG': fiberG,
      'sodiumMg': sodiumMg,
      'healthScore': healthScore,
      'glycemicLevel': glycemicLevel,
      'aiTip': aiTip,
    }).then((res) {
      final sid = '${res['id']}';
      mealLogs = mealLogs
          .map((m) => m.id == tempId
              ? MealLog(
                  id: sid,
                  type: m.type,
                  name: m.name,
                  calories: m.calories,
                  carbsG: m.carbsG,
                  sugarG: m.sugarG,
                  proteinG: m.proteinG,
                  fatG: m.fatG,
                  fiberG: m.fiberG,
                  sodiumMg: m.sodiumMg,
                  healthScore: m.healthScore,
                  glycemicLevel: m.glycemicLevel,
                  aiTip: m.aiTip,
                  loggedAt: m.loggedAt,
                )
              : m)
          .toList();
      notifyListeners();
    }).catchError((_) {});
  }

  // ==================== DAILY HABITS & FOCUS TIMER ====================

  void addHabit({
    required String title,
    String iconKey = 'star',
    String colorHex = '#7BE2BA',
  }) {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final tempId = _id('hb');
    habits = [
      ...habits,
      HabitItem(id: tempId, title: clean, iconKey: iconKey, colorHex: colorHex),
    ];
    xp += 5;
    sparkles.burst();
    notifyListeners();

    api.post('habits/add', {
      'title': clean,
      'iconKey': iconKey,
      'colorHex': colorHex,
    }).then((res) {
      final sid = '${res['id']}';
      habits = habits
          .map((h) => h.id == tempId
              ? HabitItem(
                  id: sid,
                  title: h.title,
                  iconKey: h.iconKey,
                  colorHex: h.colorHex,
                  streak: h.streak,
                  doneToday: h.doneToday,
                )
              : h)
          .toList();
      notifyListeners();
    }).catchError((_) {});
  }

  void toggleHabit(String id) {
    bool completed = false;
    habits = habits.map((h) {
      if (h.id != id) return h;
      completed = !h.doneToday;
      if (completed) xp += 12;
      return h.copyWith(
        doneToday: completed,
        streak: completed ? h.streak + 1 : (h.streak - 1).clamp(0, 999),
      );
    }).toList();
    if (completed) sparkles.burst();
    notifyListeners();
    api.post('habits/toggle', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  void deleteHabit(String id) {
    habits = habits.where((h) => h.id != id).toList();
    notifyListeners();
    api.post('habits/delete', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  void logFocusSession({required int minutes, required String label}) {
    focusMinutesToday += minutes;
    xp += minutes.clamp(10, 60);
    sparkles.burst();
    notifyListeners();
    api.post('focus/log', {'minutes': minutes, 'label': label})
        .catchError((_) => <String, dynamic>{});
  }

  void deleteMealLog(String id) {
    mealLogs = mealLogs.where((m) => m.id != id).toList();
    notifyListeners();
    api.post('meals/delete', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  void updateMealSlot(String id, {String? timeLabel, String? menuHint, bool? enabled}) {
    mealSchedule = mealSchedule.map((s) {
      if (s.id == id) return s.copyWith(timeLabel: timeLabel, menuHint: menuHint, enabled: enabled);
      return s;
    }).toList();
    notifyListeners();
    api.post('meals/slot', {
      'id': id,
      'timeLabel': timeLabel,
      'menuHint': menuHint,
    }).catchError((_) => <String, dynamic>{});
  }

  void changeWater(int delta) {
    waterGlasses = (waterGlasses + delta).clamp(0, 20);
    if (delta > 0) {
      xp += 4;
      if (waterGlasses == waterTarget) sparkles.burst();
    }
    notifyListeners();
    api.post('water/set', {'glasses': waterGlasses}).catchError((_) => <String, dynamic>{});
  }

  // ==================== RUNS ====================

  void addRun({
    required String title,
    required String dayLabel,
    required String timeLabel,
    required double targetKm,
    required int targetMinutes,
    String location = 'Taman Kota',
    List<String> friendIds = const [],
  }) {
    final tempId = _id('r');
    runs = [
      RunSession(
        id: tempId,
        title: title.trim().isEmpty ? 'Sesi Lari' : title.trim(),
        dayLabel: dayLabel,
        timeLabel: timeLabel,
        targetKm: targetKm,
        targetMinutes: targetMinutes,
        location: location.trim().isEmpty ? 'Taman Kota' : location.trim(),
        friendIds: friendIds,
      ),
      ...runs,
    ];
    xp += 12;
    sparkles.burst();
    notifyListeners();

    api.post('runs/add', {
      'title': title.trim(),
      'dayLabel': dayLabel,
      'timeLabel': timeLabel,
      'targetKm': targetKm,
      'targetMinutes': targetMinutes,
      'location': location.trim(),
      'friendIds': friendIds,
    }).then((res) {
      final sid = '${res['id']}';
      runs = runs
          .map((r) => r.id == tempId
              ? RunSession(
                  id: sid,
                  title: r.title,
                  dayLabel: r.dayLabel,
                  timeLabel: r.timeLabel,
                  targetKm: r.targetKm,
                  targetMinutes: r.targetMinutes,
                  location: r.location,
                  completed: r.completed,
                  actualSeconds: r.actualSeconds,
                  friendIds: r.friendIds,
                )
              : r)
          .toList();
      notifyListeners();
    }).catchError((_) {});
  }

  void completeRun(String id, int actualSeconds) {
    runs = runs.map((r) => r.id == id ? r.copyWith(completed: true, actualSeconds: actualSeconds) : r).toList();
    xp += 35;
    sparkles.burst();
    notifyListeners();
    api.post('runs/complete', {'id': id, 'actualSeconds': actualSeconds}).catchError((_) => <String, dynamic>{});
  }

  void toggleRunCompleted(String id) {
    bool doneNow = false;
    runs = runs.map((r) {
      if (r.id == id) {
        doneNow = !r.completed;
        if (doneNow) xp += 30;
        return r.copyWith(completed: doneNow);
      }
      return r;
    }).toList();
    if (doneNow) sparkles.burst();
    notifyListeners();
    api.post('runs/toggle', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  void deleteRun(String id) {
    runs = runs.where((r) => r.id != id).toList();
    notifyListeners();
    api.post('runs/delete', {'id': id}).catchError((_) => <String, dynamic>{});
  }

  // ==================== REAL ONLINE FRIENDS & GROUPS ====================

  Friend? friendById(String id) {
    for (final f in friends) {
      if (f.id == id) return f;
    }
    return null;
  }

  ChatThread? threadById(String id) {
    for (final t in threads) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<List<OnlineUserCandidate>> searchOnlineUsers(String query) async {
    final clean = query.trim().replaceAll('@', '');
    if (clean.length < 2) return [];
    final res = await api.get('users/search', query: {'q': clean});
    return ((res['users'] as List?) ?? []).map((e) {
      final j = e as Map<String, dynamic>;
      return OnlineUserCandidate(
        id: (j['id'] as num).toInt(),
        username: (j['username'] ?? '').toString(),
        displayName: (j['displayName'] ?? '').toString(),
        statusText: (j['statusText'] ?? '').toString(),
        avatarColor: _hexColor(j['avatarColor'] as String?, AppColors.sky),
        online: j['online'] == true,
        relation: (j['relation'] ?? 'none').toString(),
      );
    }).toList();
  }

  Future<String> sendFriendRequest({int? targetUserId, String? username}) async {
    final res = await api.post('friends/request', {
      'userId': ?targetUserId,
      'username': ?username,
    });
    final st = (res['status'] ?? 'pending').toString();
    if (st == 'accepted') {
      sparkles.burst();
      await refreshThreadsOnly();
    }
    return st;
  }

  Future<String?> respondFriendRequest(int requestId, bool accept) async {
    final res = await api.post('friends/respond', {
      'requestId': requestId,
      'accept': accept,
    });
    if (accept) sparkles.burst();
    await refreshThreadsOnly();
    return res['threadId']?.toString();
  }

  Future<void> refreshThreadsOnly() async {
    if (!isAuthenticated) return;
    try {
      final data = await api.get('threads');
      _applyFriendsAndRequests(data);
      final existingMsgMap = {for (final t in threads) t.id: t.messages};
      final botTh = botThread;
      final serverThreads = ((data['threads'] as List?) ?? []).map((e) {
        final j = e as Map<String, dynamic>;
        final tid = '${j['id']}';
        final kind = j['kind'] == 'group' ? ChatKind.group : ChatKind.direct;
        final members = ((j['members'] as List?) ?? [])
            .map((m) => '${(m as Map<String, dynamic>)['id']}')
            .where((id) => id != '$userId')
            .toList();
        final lastMsg = j['lastMessage'] is Map<String, dynamic>
            ? _parseCloudMessage(j['lastMessage'] as Map<String, dynamic>)
            : null;
        final prev = existingMsgMap[tid] ?? <ChatMessage>[];
        return ChatThread(
          id: tid,
          title: (j['title'] ?? 'Obrolan').toString(),
          subtitle: (j['subtitle'] ?? '').toString(),
          kind: kind,
          memberIds: members,
          hasBot: j['hasBot'] != false,
          accentColor: _hexColor(j['accentColor'] as String?, AppColors.purple),
          unreadCount: (j['unreadCount'] as num?)?.toInt() ?? 0,
          messages: prev.isNotEmpty ? prev : (lastMsg != null ? [lastMsg] : []),
        );
      }).toList();
      threads = [botTh, ...serverThreads];
      notifyListeners();
    } catch (_) {}
  }

  Future<void> pollThreadMessages(String threadId) async {
    if (!isAuthenticated || threadId == 't_bot') return;
    try {
      final th = threadById(threadId);
      final lastId = (th != null && th.messages.isNotEmpty)
          ? (int.tryParse(th.messages.last.id) ?? 0)
          : 0;
      final res = await api.get('threads/messages', query: {
        'threadId': threadId,
        'afterId': '$lastId',
      });
      final fresh = ((res['messages'] as List?) ?? [])
          .map((e) => _parseCloudMessage(e as Map<String, dynamic>))
          .toList();
      if (fresh.isEmpty) return;
      threads = threads.map((t) {
        if (t.id != threadId) return t;
        final known = t.messages.map((m) => m.id).toSet();
        final appended = fresh.where((m) => !known.contains(m.id)).toList();
        if (appended.isEmpty) return t;
        return t.copyWith(unreadCount: 0, messages: [...t.messages, ...appended]);
      }).toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<ChatThread> createGroup({
    required String name,
    required List<String> memberIds,
    bool includeBot = true,
    Color? accentColor,
  }) async {
    final res = await api.post('threads/group', {
      'title': name.trim(),
      'memberIds': memberIds.map((e) => int.tryParse(e) ?? 0).where((x) => x > 0).toList(),
      'hasBot': includeBot,
      'accentColor': _colorHex(accentColor ?? AppColors.purple),
    });
    await refreshThreadsOnly();
    sparkles.burst();
    final newId = '${res['threadId']}';
    return threadById(newId) ?? threads.last;
  }

  void toggleGroupBot(String threadId) {
    threads = threads.map((t) => t.id == threadId && t.kind == ChatKind.group ? t.copyWith(hasBot: !t.hasBot) : t).toList();
    notifyListeners();
    api.post('threads/toggle-bot', {'threadId': int.tryParse(threadId) ?? 0})
        .then((_) => pollThreadMessages(threadId))
        .catchError((_) {});
  }

  void markThreadRead(String threadId) {
    var changed = false;
    threads = threads.map((t) {
      if (t.id == threadId && t.unreadCount > 0) {
        changed = true;
        return t.copyWith(unreadCount: 0);
      }
      return t;
    }).toList();
    if (changed) notifyListeners();
    if (threadId != 't_bot') pollThreadMessages(threadId);
  }

  void reactToMessage(String threadId, String messageId, String emoji) {
    sparkles.burst();
    threads = threads.map((t) {
      if (t.id != threadId) return t;
      return t.copyWith(
        messages: t.messages.map((m) {
          if (m.id != messageId) return m;
          return m.reaction == emoji ? m.copyWith(clearReaction: true) : m.copyWith(reaction: emoji);
        }).toList(),
      );
    }).toList();
    notifyListeners();
    if (threadId != 't_bot') {
      api.post('messages/react', {'messageId': int.tryParse(messageId) ?? 0, 'emoji': emoji})
          .catchError((_) => <String, dynamic>{});
    }
  }

  void toggleRunPollRsvp(String threadId, String messageId) {
    sparkles.burst();
    api.post('messages/rsvp', {'messageId': int.tryParse(messageId) ?? 0}).then((res) {
      final rawCard = res['card'];
      if (rawCard is Map<String, dynamic>) {
        final updated = ChatActionCard.fromJson(rawCard);
        threads = threads.map((t) {
          if (t.id != threadId) return t;
          return t.copyWith(
            messages: t.messages.map((m) => m.id == messageId ? m.copyWith(card: updated) : m).toList(),
          );
        }).toList();
        notifyListeners();
      }
    }).catchError((_) {});
  }

  Future<void> sendMessage(
    String threadId,
    String text, {
    String? replyPreview,
    ChatActionCard? customCard,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty && customCard == null) return;
    final thread = threadById(threadId);
    if (thread == null) return;

    final userMsg = ChatMessage(
      id: _id('m'),
      senderId: 'me',
      senderName: 'Kamu',
      text: trimmed,
      sentAt: DateTime.now(),
      read: true,
      replyPreview: replyPreview,
      card: customCard,
    );
    _appendMessage(threadId, userMsg);

    // Direct assistant chat (real server-side AI)
    if (thread.kind == ChatKind.bot) {
      typingThreadIds.add(threadId);
      notifyListeners();
      try {
        final res = await api.post('bot/send', {'text': trimmed});
        typingThreadIds.remove(threadId);
        final bMsg = _parseCloudMessage(res['botMessage'] as Map<String, dynamic>);
        _appendMessage(threadId, bMsg);
        if (bMsg.card != null &&
            (bMsg.card!.kind == MessageCardKind.mealLogged ||
                bMsg.card!.kind == MessageCardKind.noteAdded ||
                bMsg.card!.kind == MessageCardKind.runAdded)) {
          sparkles.burst();
          await refreshCloudState();
        }
      } catch (_) {
        typingThreadIds.remove(threadId);
        _appendMessage(
          threadId,
          ChatMessage(
            id: _id('err'),
            senderId: 'bot',
            senderName: activeCoach.name,
            text: 'Koneksi sedang sibuk. Coba kirim ulang sebentar lagi ya!',
            sentAt: DateTime.now(),
            isBot: true,
          ),
        );
      }
      return;
    }

    // Real DM / Group message — NO fake friend replies ever!
    final mentionsBot = thread.hasBot && BotEngine.mentionsBot(trimmed, activeCoach);
    if (mentionsBot) {
      typingThreadIds.add(threadId);
      notifyListeners();
    }
    try {
      final res = await api.post('messages/send', {
        'threadId': int.tryParse(threadId) ?? 0,
        'text': trimmed,
        'replyPreview': ?replyPreview,
        if (customCard != null) 'card': customCard.toJson(),
      });
      typingThreadIds.remove(threadId);
      final saved = _parseCloudMessage(res['message'] as Map<String, dynamic>);
      threads = threads.map((t) {
        if (t.id != threadId) return t;
        return t.copyWith(messages: t.messages.map((m) => m.id == userMsg.id ? saved : m).toList());
      }).toList();
      if (res['botMessage'] is Map<String, dynamic>) {
        final bMsg = _parseCloudMessage(res['botMessage'] as Map<String, dynamic>);
        _appendMessage(threadId, bMsg);
        sparkles.burst();
        refreshCloudState();
      } else {
        notifyListeners();
      }
    } catch (_) {
      typingThreadIds.remove(threadId);
      notifyListeners();
    }
  }

  void _appendMessage(String threadId, ChatMessage msg) {
    threads = threads.map((t) => t.id == threadId ? t.copyWith(messages: [...t.messages, msg]) : t).toList();
    notifyListeners();
  }

  Future<bool> openWhatsApp({String? phone, required String message}) async {
    final cleanPhone = (phone ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    final encoded = Uri.encodeComponent(message);
    final url = cleanPhone.isNotEmpty
        ? 'https://wa.me/$cleanPhone?text=$encoded'
        : 'https://wa.me/?text=$encoded';
    try {
      return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  String buildDailyShareSummary() {
    final nr = nextRun;
    return 'Rekap Harian Balay (${userName.split(' ').first})\n'
        '• Makan: ${todayMeals.length}/$mealTarget kali ($todayCalories kkal)\n'
        '• Air putih: $waterGlasses/$waterTarget gelas\n'
        '• Catatan selesai: $completedNotesCount/${notes.length}\n'
        '${nr != null ? "• Lari: ${nr.dayLabel} ${nr.timeLabel} (${nr.targetKm} km)" : "• Lari: Belum dijadwalkan"}\n'
        'Add aku di Balay: @$userHandle';
  }
}

class AppStoreScope extends InheritedNotifier<AppStore> {
  const AppStoreScope({
    super.key,
    required AppStore store,
    required super.child,
  }) : super(notifier: store);

  static AppStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStoreScope>();
    assert(scope != null, 'AppStoreScope not found in widget tree');
    return scope!.notifier!;
  }
}
