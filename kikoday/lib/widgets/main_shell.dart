import 'dart:async';
import 'package:flutter/material.dart';
import '../screens/activity_screen.dart';
import '../screens/calendar_screen.dart';
import '../screens/call_screen.dart';
import '../screens/chat_list_screen.dart';
import '../screens/chat_room_screen.dart';
import '../screens/focus_screen.dart';
import '../screens/home_screen.dart';
import '../screens/learn_screen.dart';
import '../screens/progress_screen.dart';
import '../screens/run_timer_screen.dart';
import '../services/app_updater.dart';
import '../services/balay_notify.dart';
import '../services/call_service.dart';
import '../services/run_service.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../models/app_models.dart';
import 'balay_animations.dart';
import 'common_ui.dart';
import 'floating_nav.dart';
import 'motion_art.dart';
import 'notification_toast.dart';
import 'quick_add_sheet.dart';
import 'update_sheet.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;
  Timer? _updateTimer;
  Timer? _notifyPollTimer;
  StreamSubscription<Map<String, dynamic>>? _nativeActionSub;
  StreamSubscription<RunSnapshot>? _runTickSub;
  RunSnapshot? _activeRunSnap;

  int _lastSeenMsgId = 0;
  int _lastSeenCallId = 0;
  int _lastSeenReqId = 0;
  int _activeIncomingNotifCallId = 0;
  bool _seededMsgBaseline = false;
  bool _callScreenOpen = false;
  bool _syncedNativeSchedules = false;

  @override
  void initState() {
    super.initState();

    // Ask Android permissions & start background poller cleanly
    if (BalayNotify.isAndroidNative) {
      BalayNotify.requestPermissions();
      BalayNotify.startBackgroundPoll();
      _checkInitialNotificationAction();
      _nativeActionSub = CallService.watchEvents().listen((ev) {
        if (!mounted) return;
        _handleNativeAction(ev);
      });
    }

    // Listen to background running workout service for the live floating banner!
    if (RunService.isAndroidNative) {
      RunService.getState().then((s) {
        if (mounted) setState(() => _activeRunSnap = s.running ? s : null);
      });
      _runTickSub = RunService.watchTicks().listen((s) {
        if (mounted) setState(() => _activeRunSnap = s.running ? s : null);
      });
    }

    // Auto-check for newer Android APK silently on launch
    if (AppUpdater.isAndroidNative) {
      _updateTimer = Timer(const Duration(seconds: 2), () async {
        final res = await AppUpdater.checkForUpdate();
        if (!mounted || !res.hasUpdate || res.latest == null) return;
        showBalayUpdateSheet(
          context,
          latest: res.latest!,
          installedVersion: res.installedVersion,
        );
      });
    }

    // Foreground live notification + incoming call poller (Android & Web!)
    _notifyPollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted) _pollLiveNotifications();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pollLiveNotifications();
    });
  }

  Future<void> _checkInitialNotificationAction() async {
    final action = await BalayNotify.consumeInitialAction();
    if (!mounted || action == null) return;
    _handleNativeAction(action);
  }

  void _handleNativeAction(Map<String, dynamic> ev) {
    final act = ev['action']?.toString() ?? '';
    if (act == 'call_accept') {
      final cid = (ev['callId'] as num?)?.toInt() ?? 0;
      if (cid <= 0 || _callScreenOpen) return;
      _openIncomingCall(
        callId: cid,
        callerName: (ev['callerName'] ?? 'Teman').toString(),
        callerHandle: '',
        callerColorHex: (ev['callerColor'] ?? '#98DCF5').toString(),
        autoAccept: true,
      );
    } else if (act == 'open_thread') {
      final tid = (ev['threadId'] as num?)?.toInt() ?? 0;
      if (tid > 0) _openChatThread('$tid');
    } else if (act == 'open_run') {
      final rid = (ev['runId'] ?? '').toString();
      final store = AppStoreScope.of(context);
      final match = store.runs.where((r) => r.id == rid).toList();
      final targetRun = match.isNotEmpty
          ? match.first
          : (store.nextRun ??
              RunSession(
                id: rid.isNotEmpty ? rid : 'active',
                title: _activeRunSnap?.title ?? 'Sesi Lari',
                dayLabel: 'Hari ini',
                timeLabel: 'Sekarang',
                targetKm: _activeRunSnap?.targetKm ?? 4.0,
                targetMinutes: _activeRunSnap?.targetMinutes ?? 25,
                location: 'Luar Ruangan',
              ));
      Navigator.of(context).push(balayRoute(RunTimerScreen(run: targetRun)));
    }
  }

  Future<void> _pollLiveNotifications() async {
    final store = AppStoreScope.of(context);
    if (!store.isAuthenticated) return;

    // Schedule real Android reminders once state loads
    if (!_syncedNativeSchedules && store.mealSchedule.isNotEmpty) {
      _syncedNativeSchedules = true;
      BalayNotify.syncSchedules(
        mealSlots: store.mealSchedule,
        mealReminder: store.mealReminder,
        events: store.events,
      );
    }

    try {
      final res = await store.api.get('notifications/poll?afterMsgId=$_lastSeenMsgId');
      if (!mounted) return;

      // 1. Incoming REAL voice call (auto-dismisses notification if caller hangs up!)
      final inc = res['incomingCall'];
      if (inc is Map<String, dynamic>) {
        final cid = (inc['id'] as num?)?.toInt() ?? 0;
        if (cid > 0 && cid != _lastSeenCallId && !_callScreenOpen) {
          _lastSeenCallId = cid;
          _activeIncomingNotifCallId = cid;
          final callerName = (inc['callerName'] ?? 'Teman').toString();
          final callerHandle = (inc['callerUsername'] ?? '').toString();
          final callerColor = (inc['callerColor'] ?? '#98DCF5').toString();
          final callerPhone = (inc['callerPhone'] ?? '').toString();

          BalayNotify.show(
            channel: 'balay_calls',
            id: 7700 + (cid % 100),
            title: 'Panggilan Masuk • $callerName',
            body: 'Ketuk Terima untuk mulai teleponan!',
            isCall: true,
            callId: cid,
            callerName: callerName,
            callerColor: callerColor,
          );

          _openIncomingCall(
            callId: cid,
            callerName: callerName,
            callerHandle: callerHandle,
            callerColorHex: callerColor,
            callerPhone: callerPhone,
            autoAccept: false,
          );
        }
      } else if (_activeIncomingNotifCallId > 0) {
        BalayNotify.cancel(7700 + (_activeIncomingNotifCallId % 100));
        _activeIncomingNotifCallId = 0;
      }

      // 2. New real chat messages
      final msgs = (res['newMessages'] as List?) ?? const [];
      if (msgs.isNotEmpty) {
        int maxId = _lastSeenMsgId;
        for (final raw in msgs) {
          if (raw is! Map) continue;
          final mid = (raw['id'] as num?)?.toInt() ?? 0;
          if (mid > maxId) maxId = mid;
        }
        if (_seededMsgBaseline && maxId > _lastSeenMsgId) {
          final latest = msgs.first as Map;
          final tid = (latest['threadId'] as num?)?.toInt() ?? 0;
          final title = (latest['title'] ?? 'Pesan Baru').toString();
          final body = (latest['text'] ?? '').toString();
          BalayToastOverlay.show(
            context,
            title: title,
            body: body,
            icon: Icons.chat_bubble_rounded,
            accent: AppColors.purple,
            onTap: () => _openChatThread('$tid'),
          );
          BalayNotify.show(
            channel: 'balay_chats',
            id: 4100 + (maxId % 500),
            title: title,
            body: body,
            threadId: tid,
          );
        }
        _lastSeenMsgId = maxId;
        _seededMsgBaseline = true;
      } else if (!_seededMsgBaseline) {
        _seededMsgBaseline = true;
      }

      // 3. New friend requests
      final reqs = (res['friendRequests'] as List?) ?? const [];
      if (reqs.isNotEmpty) {
        final r = reqs.first as Map;
        final rid = (r['requestId'] as num?)?.toInt() ?? 0;
        if (rid > 0 && rid != _lastSeenReqId) {
          final firstCheck = _lastSeenReqId == 0;
          _lastSeenReqId = rid;
          if (!firstCheck) {
            final name = (r['displayName'] ?? 'Teman baru').toString();
            final un = (r['username'] ?? '').toString();
            BalayToastOverlay.show(
              context,
              title: 'Permintaan Pertemanan',
              body: '$name (@$un) ingin berteman denganmu!',
              icon: Icons.person_add_alt_1_rounded,
              accent: Editorial.mint,
              onTap: () => setState(() => _tab = 3),
            );
            BalayNotify.show(
              channel: 'balay_chats',
              id: 5100 + (rid % 200),
              title: 'Permintaan Pertemanan',
              body: '$name (@$un) ingin berteman denganmu!',
            );
          }
        }
      }
    } catch (_) {}
  }

  void _openIncomingCall({
    required int callId,
    required String callerName,
    required String callerHandle,
    required String callerColorHex,
    String? callerPhone,
    required bool autoAccept,
  }) {
    final clean = callerColorHex.replaceAll('#', '');
    final val = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
    _callScreenOpen = true;
    Navigator.of(context)
        .push(
          balayRoute(
            CallScreen(
              callId: callId,
              peerName: callerName,
              peerHandle: callerHandle,
              peerColor: val != null ? Color(val) : const Color(0xFF98DCF5),
              peerPhone: callerPhone,
              isIncoming: true,
              autoAccept: autoAccept,
            ),
          ),
        )
        .whenComplete(() {
      _callScreenOpen = false;
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _notifyPollTimer?.cancel();
    _nativeActionSub?.cancel();
    _runTickSub?.cancel();
    super.dispose();
  }

  void _openChatThread(String threadId) {
    Navigator.of(context).push(balayRoute(ChatRoomScreen(threadId: threadId)));
  }

  void _openFocusScreen() {
    Navigator.of(context).push(balayRoute(const FocusScreen()));
  }

  void _openActivityScreen(int initialSubTab) {
    var sub = initialSubTab;
    Navigator.of(context).push(
      balayRoute(
        StatefulBuilder(
          builder: (ctx, setSub) => Scaffold(
            backgroundColor: AppColors.pearl,
            body: Stack(
              children: [
                ActivityScreen(
                  subTab: sub,
                  onSubTabChanged: (s) => setSub(() => sub = s),
                ),
                Positioned(
                  left: 14,
                  top: MediaQuery.of(ctx).padding.top + 8,
                  child: Material(
                    color: AppColors.canvas,
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStoreScope.of(context);

    final pages = [
      HomeScreen(
        onNavigateTab: (i) => setState(() => _tab = i),
        onOpenActivitySubTab: _openActivityScreen,
        onOpenQuickAdd: () => showQuickAddSheet(
          context: context,
          store: store,
          onOpenChatThread: _openChatThread,
        ),
        onOpenChatThread: _openChatThread,
        onOpenFocus: _openFocusScreen,
      ),
      CalendarScreen(onOpenActivityNotes: () => _openActivityScreen(0)),
      const LearnScreen(),
      ChatListScreen(onOpenThread: _openChatThread),
      const ProgressScreen(),
    ];

    return Scaffold(
      backgroundColor: AppColors.pearl,
      body: Stack(
        children: [
          ...List.generate(pages.length, (i) {
            final active = i == _tab;
            return IgnorePointer(
              ignoring: !active,
              child: AnimatedOpacity(
                opacity: active ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                child: AnimatedSlide(
                  offset: active ? Offset.zero : Offset(i > _tab ? 0.035 : -0.035, 0.0),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  child: pages[i],
                ),
              ),
            );
          }),
          if (_activeRunSnap != null && _activeRunSnap!.running)
            Positioned(
              left: 16,
              right: 16,
              bottom: 84,
              child: SpringTap(
                onTap: () {
                  final s = _activeRunSnap!;
                  final match = store.runs.where((r) => r.id == s.runId).toList();
                  final run = match.isNotEmpty
                      ? match.first
                      : RunSession(
                          id: s.runId,
                          title: s.title,
                          dayLabel: 'Hari ini',
                          timeLabel: 'Sekarang',
                          targetKm: s.targetKm,
                          targetMinutes: s.targetMinutes,
                          location: 'Aktif di latar',
                        );
                  Navigator.of(context).push(balayRoute(RunTimerScreen(run: run)));
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Editorial.ink,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: AppShadows.softCard,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _activeRunSnap!.paused
                              ? Editorial.amber.withValues(alpha: 0.22)
                              : Editorial.mint.withValues(alpha: 0.22),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _activeRunSnap!.paused ? Icons.pause_rounded : Icons.directions_run_rounded,
                          size: 19,
                          color: _activeRunSnap!.paused ? Editorial.amber : Editorial.mint,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_activeRunSnap!.title} • ${formatTimer(_activeRunSnap!.elapsedSeconds)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.label(size: 12, weight: FontWeight.w800, color: Colors.white),
                            ),
                            Text(
                              '${_activeRunSnap!.distanceKm.toStringAsFixed(2)}/${_activeRunSnap!.targetKm} km • ${_activeRunSnap!.paused ? "Dijeda" : "Berjalan di latar"}',
                              style: AppText.label(size: 10.5, color: Colors.white70),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_full_rounded, color: Editorial.mint, size: 17),
                    ],
                  ),
                ),
              ),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingPillNavBar(
              currentIndex: _tab,
              unreadChats: store.totalUnreadChats,
              onSelect: (i) => setState(() => _tab = i),
            ),
          ),
        ],
      ),
    );
  }
}
