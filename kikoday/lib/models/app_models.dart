import 'package:flutter/material.dart';
import '../services/rust_core.dart';
import '../theme/app_theme.dart';

enum CoachId { kiko, stella, wendy, emily }

enum MascotPose { wave, peek, stretch, run, eat, think, happy }

class CoachProfile {
  final CoachId id;
  final String code;
  final String name;
  final String handle;
  final String tag;
  final String roleTitle;
  final String greeting;
  final Color primary;
  final Color soft;
  final Color deep;

  const CoachProfile({
    required this.id,
    required this.code,
    required this.name,
    required this.handle,
    required this.tag,
    required this.roleTitle,
    required this.greeting,
    required this.primary,
    required this.soft,
    required this.deep,
  });

  static const List<CoachProfile> all = [
    CoachProfile(
      id: CoachId.kiko,
      code: '#01',
      name: 'KIKO',
      handle: 'kiko',
      tag: 'Pintar',
      roleTitle: 'Asisten Harian & Catatan',
      greeting: 'Yo! Tag @kiko kapan aja buat catat makan, jadwal, atau ajak temen!',
      primary: AppColors.purple,
      soft: AppColors.purpleSoft,
      deep: AppColors.purpleDark,
    ),
    CoachProfile(
      id: CoachId.stella,
      code: '#02',
      name: 'STELLA',
      handle: 'stella',
      tag: 'Stretchy',
      roleTitle: 'Coach Lari & Bugar',
      greeting: 'Ayo gerak hari ini! Pemanasan dulu sebelum lari ya~',
      primary: AppColors.greenBean,
      soft: AppColors.greenBeanSoft,
      deep: AppColors.greenBeanDeep,
    ),
    CoachProfile(
      id: CoachId.wendy,
      code: '#03',
      name: 'WENDY',
      handle: 'wendy',
      tag: 'Wellness',
      roleTitle: 'Teman Makan & Minum',
      greeting: 'Jangan telat makan & minum air ya, aku bantu ingetin!',
      primary: AppColors.pinkHot,
      soft: Color(0xFFFFE5F3),
      deep: AppColors.pinkDeep,
    ),
    CoachProfile(
      id: CoachId.emily,
      code: '#04',
      name: 'EMILY',
      handle: 'emily',
      tag: 'Energy',
      roleTitle: 'Pengatur Jadwal & Mood',
      greeting: 'Gaspol produktif bareng temen! Energi penuh buat hari ini!',
      primary: AppColors.amber,
      soft: AppColors.amberSoft,
      deep: AppColors.amberDeep,
    ),
  ];

  static CoachProfile byId(CoachId id) =>
      all.firstWhere((c) => c.id == id, orElse: () => all.first);

  static CoachProfile byName(String? raw) {
    final v = (raw ?? 'kiko').toLowerCase();
    return all.firstWhere((c) => c.id.name == v, orElse: () => all.first);
  }
}

enum NoteCategory { harian, kerja, belanja, kesehatan }

extension NoteCategoryX on NoteCategory {
  String get label => switch (this) {
        NoteCategory.harian => 'Harian',
        NoteCategory.kerja => 'Kerja',
        NoteCategory.belanja => 'Belanja',
        NoteCategory.kesehatan => 'Sehat',
      };

  Color get color => switch (this) {
        NoteCategory.harian => AppColors.sky,
        NoteCategory.kerja => AppColors.purpleSoft,
        NoteCategory.belanja => AppColors.amberSoft,
        NoteCategory.kesehatan => AppColors.mint,
      };
}

class NoteItem {
  final String id;
  final String title;
  final String detail;
  final String timeLabel; // e.g. "09:00"
  final NoteCategory category;
  final bool done;
  final bool important;
  final DateTime createdAt;

  const NoteItem({
    required this.id,
    required this.title,
    this.detail = '',
    this.timeLabel = '',
    this.category = NoteCategory.harian,
    this.done = false,
    this.important = false,
    required this.createdAt,
  });

  NoteItem copyWith({
    String? title,
    String? detail,
    String? timeLabel,
    NoteCategory? category,
    bool? done,
    bool? important,
  }) =>
      NoteItem(
        id: id,
        title: title ?? this.title,
        detail: detail ?? this.detail,
        timeLabel: timeLabel ?? this.timeLabel,
        category: category ?? this.category,
        done: done ?? this.done,
        important: important ?? this.important,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'detail': detail,
        'timeLabel': timeLabel,
        'category': category.name,
        'done': done,
        'important': important,
        'createdAt': createdAt.toIso8601String(),
      };

  factory NoteItem.fromJson(Map<String, dynamic> j) => NoteItem(
        id: j['id'] as String,
        title: j['title'] as String,
        detail: (j['detail'] ?? '') as String,
        timeLabel: (j['timeLabel'] ?? '') as String,
        category: NoteCategory.values.firstWhere(
          (e) => e.name == j['category'],
          orElse: () => NoteCategory.harian,
        ),
        done: (j['done'] ?? false) as bool,
        important: (j['important'] ?? false) as bool,
        createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
      );
}

enum MealType { sarapan, siang, camilan, malam }

extension MealTypeX on MealType {
  String get label => switch (this) {
        MealType.sarapan => 'Sarapan',
        MealType.siang => 'Makan Siang',
        MealType.camilan => 'Camilan',
        MealType.malam => 'Makan Malam',
      };

  String get shortLabel => switch (this) {
        MealType.sarapan => 'Pagi',
        MealType.siang => 'Siang',
        MealType.camilan => 'Snack',
        MealType.malam => 'Malam',
      };

  String get defaultTime => switch (this) {
        MealType.sarapan => '07:30',
        MealType.siang => '12:30',
        MealType.camilan => '15:30',
        MealType.malam => '19:30',
      };

  int get defaultCalories => switch (this) {
        MealType.sarapan => 380,
        MealType.siang => 620,
        MealType.camilan => 190,
        MealType.malam => 520,
      };
}

class MealScheduleSlot {
  final String id;
  final MealType type;
  final String timeLabel; // e.g. "07:30"
  final String menuHint;
  final bool enabled;

  const MealScheduleSlot({
    required this.id,
    required this.type,
    required this.timeLabel,
    this.menuHint = '',
    this.enabled = true,
  });

  MealScheduleSlot copyWith({
    String? timeLabel,
    String? menuHint,
    bool? enabled,
  }) =>
      MealScheduleSlot(
        id: id,
        type: type,
        timeLabel: timeLabel ?? this.timeLabel,
        menuHint: menuHint ?? this.menuHint,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'timeLabel': timeLabel,
        'menuHint': menuHint,
        'enabled': enabled,
      };

  factory MealScheduleSlot.fromJson(Map<String, dynamic> j) => MealScheduleSlot(
        id: j['id'] as String,
        type: MealType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => MealType.sarapan,
        ),
        timeLabel: (j['timeLabel'] ?? '07:30') as String,
        menuHint: (j['menuHint'] ?? '') as String,
        enabled: (j['enabled'] ?? true) as bool,
      );
}

class MealLog {
  final String id;
  final MealType type;
  final String name;
  final int calories;
  final int carbsG;
  final int sugarG;
  final int proteinG;
  final int fatG;
  final int fiberG;
  final int sodiumMg;
  final int healthScore;
  final String glycemicLevel; // rendah | sedang | tinggi
  final String aiTip;
  final DateTime loggedAt;

  const MealLog({
    required this.id,
    required this.type,
    required this.name,
    required this.calories,
    this.carbsG = 0,
    this.sugarG = 0,
    this.proteinG = 0,
    this.fatG = 0,
    this.fiberG = 0,
    this.sodiumMg = 0,
    this.healthScore = 7,
    this.glycemicLevel = 'sedang',
    this.aiTip = '',
    required this.loggedAt,
  });

  double get sugarTeaspoons => RustCore.sugarTeaspoons(sugarG);

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'name': name,
        'calories': calories,
        'carbsG': carbsG,
        'sugarG': sugarG,
        'proteinG': proteinG,
        'fatG': fatG,
        'fiberG': fiberG,
        'sodiumMg': sodiumMg,
        'healthScore': healthScore,
        'glycemicLevel': glycemicLevel,
        'aiTip': aiTip,
        'loggedAt': loggedAt.toIso8601String(),
      };

  factory MealLog.fromJson(Map<String, dynamic> j) => MealLog(
        id: j['id'] as String,
        type: MealType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => MealType.siang,
        ),
        name: j['name'] as String,
        calories: (j['calories'] as num?)?.toInt() ?? 400,
        carbsG: (j['carbsG'] as num?)?.toInt() ?? 0,
        sugarG: (j['sugarG'] as num?)?.toInt() ?? 0,
        proteinG: (j['proteinG'] as num?)?.toInt() ?? 0,
        fatG: (j['fatG'] as num?)?.toInt() ?? 0,
        fiberG: (j['fiberG'] as num?)?.toInt() ?? 0,
        sodiumMg: (j['sodiumMg'] as num?)?.toInt() ?? 0,
        healthScore: (j['healthScore'] as num?)?.toInt() ?? 7,
        glycemicLevel: (j['glycemicLevel'] ?? 'sedang').toString(),
        aiTip: (j['aiTip'] ?? '') as String,
        loggedAt: DateTime.tryParse('${j['loggedAt']}') ?? DateTime.now(),
      );
}

class RunSession {
  final String id;
  final String title;
  final String dayLabel; // e.g. "Hari ini", "Besok", "Sabtu"
  final String timeLabel; // e.g. "17:00"
  final double targetKm;
  final int targetMinutes;
  final String location;
  final bool completed;
  final int actualSeconds;
  final List<String> friendIds;

  const RunSession({
    required this.id,
    required this.title,
    required this.dayLabel,
    required this.timeLabel,
    required this.targetKm,
    required this.targetMinutes,
    this.location = 'Taman Kota',
    this.completed = false,
    this.actualSeconds = 0,
    this.friendIds = const [],
  });

  RunSession copyWith({
    String? title,
    String? dayLabel,
    String? timeLabel,
    double? targetKm,
    int? targetMinutes,
    String? location,
    bool? completed,
    int? actualSeconds,
    List<String>? friendIds,
  }) =>
      RunSession(
        id: id,
        title: title ?? this.title,
        dayLabel: dayLabel ?? this.dayLabel,
        timeLabel: timeLabel ?? this.timeLabel,
        targetKm: targetKm ?? this.targetKm,
        targetMinutes: targetMinutes ?? this.targetMinutes,
        location: location ?? this.location,
        completed: completed ?? this.completed,
        actualSeconds: actualSeconds ?? this.actualSeconds,
        friendIds: friendIds ?? this.friendIds,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'dayLabel': dayLabel,
        'timeLabel': timeLabel,
        'targetKm': targetKm,
        'targetMinutes': targetMinutes,
        'location': location,
        'completed': completed,
        'actualSeconds': actualSeconds,
        'friendIds': friendIds,
      };

  factory RunSession.fromJson(Map<String, dynamic> j) => RunSession(
        id: j['id'] as String,
        title: j['title'] as String,
        dayLabel: (j['dayLabel'] ?? 'Hari ini') as String,
        timeLabel: (j['timeLabel'] ?? '17:00') as String,
        targetKm: (j['targetKm'] as num?)?.toDouble() ?? 3.0,
        targetMinutes: (j['targetMinutes'] as num?)?.toInt() ?? 25,
        location: (j['location'] ?? 'Taman Kota') as String,
        completed: (j['completed'] ?? false) as bool,
        actualSeconds: (j['actualSeconds'] as num?)?.toInt() ?? 0,
        friendIds: ((j['friendIds'] as List?) ?? const []).map((e) => '$e').toList(),
      );
}

class Friend {
  final String id;
  final String name;
  final String handle; // e.g. "raka.p"
  final String phone; // e.g. "6281234567890"
  final String statusText;
  final Color avatarColor;
  final bool online;

  const Friend({
    required this.id,
    required this.name,
    required this.handle,
    required this.phone,
    this.statusText = 'Siap jalan!',
    required this.avatarColor,
    this.online = false,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name.substring(0, name.length.clamp(1, 2)).toUpperCase() : '?';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'handle': handle,
        'phone': phone,
        'statusText': statusText,
        'avatarColor': avatarColor.toARGB32(),
        'online': online,
      };

  factory Friend.fromJson(Map<String, dynamic> j) => Friend(
        id: j['id'] as String,
        name: j['name'] as String,
        handle: (j['handle'] ?? j['name']) as String,
        phone: (j['phone'] ?? '') as String,
        statusText: (j['statusText'] ?? 'Aktif di Balay') as String,
        avatarColor: Color((j['avatarColor'] as num?)?.toInt() ?? AppColors.purple.toARGB32()),
        online: (j['online'] ?? false) as bool,
      );
}

enum ChatKind { bot, direct, group }

enum MessageCardKind { none, mealLogged, noteAdded, runAdded, summary, runPoll, plan, attachment }

class ChatActionCard {
  final MessageCardKind kind;
  final String title;
  final String subtitle;
  final List<String> lines;
  final String badge;
  final List<String> pollJoinedIds; // for runPoll RSVP!
  final String? linkedTime;
  final double? linkedKm;
  final String? attachmentUrl;
  final String? attachmentName;
  final String? attachmentMime;
  final int? attachmentSizeBytes;
  final String? attachmentKind; // 'image' | 'file'

  const ChatActionCard({
    required this.kind,
    required this.title,
    required this.subtitle,
    this.lines = const [],
    this.badge = '',
    this.pollJoinedIds = const [],
    this.linkedTime,
    this.linkedKm,
    this.attachmentUrl,
    this.attachmentName,
    this.attachmentMime,
    this.attachmentSizeBytes,
    this.attachmentKind,
  });

  String get formattedSize {
    final b = attachmentSizeBytes ?? 0;
    if (b >= 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
    if (b >= 1024) return '${(b / 1024).round()} KB';
    return '$b B';
  }

  ChatActionCard copyWith({
    List<String>? pollJoinedIds,
  }) =>
      ChatActionCard(
        kind: kind,
        title: title,
        subtitle: subtitle,
        lines: lines,
        badge: badge,
        pollJoinedIds: pollJoinedIds ?? this.pollJoinedIds,
        linkedTime: linkedTime,
        linkedKm: linkedKm,
        attachmentUrl: attachmentUrl,
        attachmentName: attachmentName,
        attachmentMime: attachmentMime,
        attachmentSizeBytes: attachmentSizeBytes,
        attachmentKind: attachmentKind,
      );

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'title': title,
        'subtitle': subtitle,
        'lines': lines,
        'badge': badge,
        'pollJoinedIds': pollJoinedIds,
        'linkedTime': linkedTime,
        'linkedKm': linkedKm,
        'attachmentUrl': ?attachmentUrl,
        'attachmentName': ?attachmentName,
        'attachmentMime': ?attachmentMime,
        'attachmentSizeBytes': ?attachmentSizeBytes,
        'attachmentKind': ?attachmentKind,
      };

  factory ChatActionCard.fromJson(Map<String, dynamic> j) => ChatActionCard(
        kind: MessageCardKind.values.firstWhere(
          (e) => e.name == j['kind'],
          orElse: () => MessageCardKind.none,
        ),
        title: (j['title'] ?? '') as String,
        subtitle: (j['subtitle'] ?? '') as String,
        lines: ((j['lines'] as List?) ?? const []).map((e) => '$e').toList(),
        badge: (j['badge'] ?? '') as String,
        pollJoinedIds: ((j['pollJoinedIds'] as List?) ?? const []).map((e) => '$e').toList(),
        linkedTime: j['linkedTime'] as String?,
        linkedKm: (j['linkedKm'] as num?)?.toDouble(),
        attachmentUrl: j['attachmentUrl'] as String?,
        attachmentName: j['attachmentName'] as String?,
        attachmentMime: j['attachmentMime'] as String?,
        attachmentSizeBytes: (j['attachmentSizeBytes'] as num?)?.toInt(),
        attachmentKind: j['attachmentKind'] as String?,
      );
}

class ChatMessage {
  final String id;
  final String senderId; // 'me', 'bot', or friend.id
  final String senderName;
  final String text;
  final DateTime sentAt;
  final bool read;
  final bool isBot;
  final String? reaction;
  final String? replyPreview;
  final ChatActionCard? card;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.sentAt,
    this.read = true,
    this.isBot = false,
    this.reaction,
    this.replyPreview,
    this.card,
  });

  ChatMessage copyWith({
    String? reaction,
    bool clearReaction = false,
    bool? read,
    ChatActionCard? card,
  }) =>
      ChatMessage(
        id: id,
        senderId: senderId,
        senderName: senderName,
        text: text,
        sentAt: sentAt,
        read: read ?? this.read,
        isBot: isBot,
        reaction: clearReaction ? null : (reaction ?? this.reaction),
        replyPreview: replyPreview,
        card: card ?? this.card,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderId': senderId,
        'senderName': senderName,
        'text': text,
        'sentAt': sentAt.toIso8601String(),
        'read': read,
        'isBot': isBot,
        'reaction': reaction,
        'replyPreview': replyPreview,
        'card': card?.toJson(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: j['id'] as String,
        senderId: j['senderId'] as String,
        senderName: (j['senderName'] ?? '') as String,
        text: (j['text'] ?? '') as String,
        sentAt: DateTime.tryParse('${j['sentAt']}') ?? DateTime.now(),
        read: (j['read'] ?? true) as bool,
        isBot: (j['isBot'] ?? false) as bool,
        reaction: j['reaction'] as String?,
        replyPreview: j['replyPreview'] as String?,
        card: j['card'] is Map<String, dynamic>
            ? ChatActionCard.fromJson(j['card'] as Map<String, dynamic>)
            : null,
      );
}

class ChatThread {
  final String id;
  final String title;
  final String subtitle;
  final ChatKind kind;
  final List<String> memberIds; // friend IDs
  final bool hasBot;
  final bool pinned;
  final Color accentColor;
  final int unreadCount;
  final List<ChatMessage> messages;

  const ChatThread({
    required this.id,
    required this.title,
    this.subtitle = '',
    required this.kind,
    this.memberIds = const [],
    this.hasBot = true,
    this.pinned = false,
    required this.accentColor,
    this.unreadCount = 0,
    this.messages = const [],
  });

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;

  ChatThread copyWith({
    String? title,
    String? subtitle,
    List<String>? memberIds,
    bool? hasBot,
    bool? pinned,
    int? unreadCount,
    List<ChatMessage>? messages,
  }) =>
      ChatThread(
        id: id,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        kind: kind,
        memberIds: memberIds ?? this.memberIds,
        hasBot: hasBot ?? this.hasBot,
        pinned: pinned ?? this.pinned,
        accentColor: accentColor,
        unreadCount: unreadCount ?? this.unreadCount,
        messages: messages ?? this.messages,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'kind': kind.name,
        'memberIds': memberIds,
        'hasBot': hasBot,
        'pinned': pinned,
        'accentColor': accentColor.toARGB32(),
        'unreadCount': unreadCount,
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory ChatThread.fromJson(Map<String, dynamic> j) => ChatThread(
        id: j['id'] as String,
        title: j['title'] as String,
        subtitle: (j['subtitle'] ?? '') as String,
        kind: ChatKind.values.firstWhere(
          (e) => e.name == j['kind'],
          orElse: () => ChatKind.direct,
        ),
        memberIds: ((j['memberIds'] as List?) ?? const []).map((e) => '$e').toList(),
        hasBot: (j['hasBot'] ?? true) as bool,
        pinned: (j['pinned'] ?? false) as bool,
        accentColor: Color((j['accentColor'] as num?)?.toInt() ?? AppColors.purple.toARGB32()),
        unreadCount: (j['unreadCount'] as num?)?.toInt() ?? 0,
        messages: ((j['messages'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ChatMessage.fromJson)
            .toList(),
      );
}


class CalendarEvent {
  final String id;
  final String title;
  final String notes;
  final String eventDate; // YYYY-MM-DD (start date)
  final String startTime; // HH:MM
  final String endTime; // HH:MM
  final String location;
  final String colorHex;
  final String category;
  final bool completed;
  final String repeatDays; // e.g. "" (once), "1,2,3,4,5,6,7" (daily), "1" (Mon), "5" (Fri)
  final List<String> completedDates; // YYYY-MM-DD list for recurring check-offs

  const CalendarEvent({
    required this.id,
    required this.title,
    this.notes = '',
    required this.eventDate,
    this.startTime = '09:00',
    this.endTime = '10:00',
    this.location = '',
    this.colorHex = '#97B2FF',
    this.category = 'kegiatan',
    this.completed = false,
    this.repeatDays = '',
    this.completedDates = const [],
  });

  Color get color {
    final clean = colorHex.replaceAll('#', '');
    final v = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return v != null ? Color(v) : const Color(0xFF97B2FF);
  }

  List<int> get repeatDayList => repeatDays
      .split(',')
      .map((s) => int.tryParse(s.trim()))
      .whereType<int>()
      .where((d) => d >= 1 && d <= 7)
      .toList();

  bool get isRecurring => repeatDayList.isNotEmpty;

  bool occursOnDate(String ymd) {
    if (!isRecurring) return eventDate == ymd;
    final tgt = DateTime.tryParse(ymd);
    final start = DateTime.tryParse(eventDate);
    if (tgt == null) return eventDate == ymd;
    if (start != null && tgt.isBefore(DateTime(start.year, start.month, start.day))) {
      return false;
    }
    return repeatDayList.contains(tgt.weekday);
  }

  bool isCompletedOn(String ymd) =>
      isRecurring ? completedDates.contains(ymd) : completed;

  String get repeatLabel {
    final d = repeatDayList..sort();
    if (d.isEmpty) return 'Sekali';
    if (d.length == 7) return 'Setiap hari';
    if (d.join(',') == '1,2,3,4,5') return 'Sen–Jum';
    if (d.join(',') == '6,7') return 'Sab–Min';
    const names = {1: 'Sen', 2: 'Sel', 3: 'Rab', 4: 'Kam', 5: 'Jum', 6: 'Sab', 7: 'Min'};
    return d.map((i) => names[i] ?? '').join(', ');
  }

  CalendarEvent copyWith({
    String? title,
    String? notes,
    String? eventDate,
    String? startTime,
    String? endTime,
    String? location,
    String? colorHex,
    String? category,
    bool? completed,
    String? repeatDays,
    List<String>? completedDates,
  }) =>
      CalendarEvent(
        id: id,
        title: title ?? this.title,
        notes: notes ?? this.notes,
        eventDate: eventDate ?? this.eventDate,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        location: location ?? this.location,
        colorHex: colorHex ?? this.colorHex,
        category: category ?? this.category,
        completed: completed ?? this.completed,
        repeatDays: repeatDays ?? this.repeatDays,
        completedDates: completedDates ?? this.completedDates,
      );
}

class LangProgress {
  final String lang;
  final int level;
  final int xp;
  final List<String> completedNodes;

  const LangProgress({
    required this.lang,
    this.level = 1,
    this.xp = 0,
    this.completedNodes = const [],
  });

  LangProgress copyWith({
    int? level,
    int? xp,
    List<String>? completedNodes,
  }) =>
      LangProgress(
        lang: lang,
        level: level ?? this.level,
        xp: xp ?? this.xp,
        completedNodes: completedNodes ?? this.completedNodes,
      );
}

class HabitItem {
  final String id;
  final String title;
  final String iconKey;
  final String colorHex;
  final int streak;
  final bool doneToday;

  const HabitItem({
    required this.id,
    required this.title,
    this.iconKey = 'star',
    this.colorHex = '#7BE2BA',
    this.streak = 0,
    this.doneToday = false,
  });

  Color get color {
    final clean = colorHex.replaceAll('#', '');
    final v = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    return v != null ? Color(v) : const Color(0xFF7BE2BA);
  }

  IconData get icon {
    switch (iconKey) {
      case 'book':
        return Icons.menu_book_rounded;
      case 'sugar':
        return Icons.no_drinks_rounded;
      case 'walk':
        return Icons.directions_walk_rounded;
      case 'water':
        return Icons.water_drop_rounded;
      case 'sleep':
        return Icons.bedtime_rounded;
      case 'stretch':
        return Icons.self_improvement_rounded;
      default:
        return Icons.star_rounded;
    }
  }

  HabitItem copyWith({int? streak, bool? doneToday}) => HabitItem(
        id: id,
        title: title,
        iconKey: iconKey,
        colorHex: colorHex,
        streak: streak ?? this.streak,
        doneToday: doneToday ?? this.doneToday,
      );
}
