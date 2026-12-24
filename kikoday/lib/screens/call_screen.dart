import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/balay_notify.dart';
import '../services/call_service.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/motion_art.dart';

/// Full-screen animated voice call screen (incoming ring, outgoing dial, live waveform!).
class CallScreen extends StatefulWidget {
  final int callId;
  final String peerName;
  final String peerHandle;
  final Color peerColor;
  final String? peerPhone;
  final bool isIncoming;
  final bool autoAccept;

  const CallScreen({
    super.key,
    required this.callId,
    required this.peerName,
    this.peerHandle = '',
    this.peerColor = const Color(0xFF98DCF5),
    this.peerPhone,
    this.isIncoming = false,
    this.autoAccept = false,
  });

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> with TickerProviderStateMixin {
  late final AnimationController _rippleCtrl;
  late final AnimationController _waveCtrl;
  StreamSubscription<Map<String, dynamic>>? _evtSub;
  Timer? _pollTimer;
  Timer? _durationTimer;

  String _phase = 'ringing'; // ringing | connecting | connected | failed | ended
  String _statusText = 'Berdering...';
  bool _muted = false;
  bool _speaker = false;
  double _voiceLevel = 0.2;
  int _elapsedSec = 0;
  bool _engineStarted = false;
  bool _closing = false;
  AppStore? _storeRef;

  @override
  void initState() {
    super.initState();
    _rippleCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))
      ..repeat();
    _waveCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
    _statusText = widget.isIncoming ? 'Panggilan masuk...' : 'Memanggil teman...';

    _evtSub = CallService.watchEvents().listen((ev) {
      if (!mounted) return;
      final st = ev['state']?.toString() ?? '';
      if (st == 'level') {
        final lv = (ev['level'] as num?)?.toDouble() ?? 0.2;
        setState(() => _voiceLevel = lv.clamp(0.12, 1.0));
      } else if (st == 'mute') {
        setState(() => _muted = ev['muted'] == true);
      } else if (st == 'connecting') {
        setState(() {
          _phase = 'connecting';
          _statusText = ev['text']?.toString() ?? 'Menghubungkan suara...';
        });
      } else if (st == 'connected') {
        _startDurationTicker();
        setState(() {
          _phase = 'connected';
          _statusText = 'Tersambung • Suara HD';
        });
      } else if (st == 'failed') {
        setState(() {
          _phase = 'failed';
          _statusText = ev['text']?.toString() ?? 'Koneksi suara terputus.';
        });
      } else if (st == 'ended') {
        _closeCall(notifyServer: false);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _storeRef = AppStoreScope.of(context);
      BalayNotify.cancel(7700 + (widget.callId % 100));
      if (!widget.isIncoming || widget.autoAccept) {
        _acceptAndStart();
      }
      _startStatusPoll();
    });
  }

  void _startStatusPoll() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted || _closing || _phase == 'ended') return;
      try {
        final store = _storeRef ?? AppStoreScope.of(context);
        final res = await store.api.get('calls/poll?callId=${widget.callId}&afterId=999999');
        final st = (res['status'] ?? '').toString();
        if (st == 'rejected' || st == 'ended' || st == 'missed') {
          await _finishRemoteEnded(st == 'rejected' ? 'Panggilan ditolak' : 'Panggilan berakhir');
        }
      } catch (_) {}
    });
  }

  Future<void> _finishRemoteEnded(String label) async {
    if (_closing || _phase == 'ended') return;
    _closing = true;
    _phase = 'ended';
    _pollTimer?.cancel();
    _durationTimer?.cancel();
    BalayNotify.cancel(7700 + (widget.callId % 100));
    await CallService.stopEngine();
    if (!mounted) return;
    setState(() => _statusText = label);
    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted) Navigator.of(context).pop();
  }

  void _startDurationTicker() {
    if (_durationTimer != null) return;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSec += 1);
    });
  }

  Future<void> _acceptAndStart() async {
    if (_engineStarted) return;
    _engineStarted = true;
    final store = AppStoreScope.of(context);
    BalayNotify.cancel(7700 + (widget.callId % 100));

    setState(() {
      _phase = widget.isIncoming ? 'connecting' : 'ringing';
      _statusText = widget.isIncoming ? 'Menghubungkan suara...' : 'Berdering di HP teman...';
    });

    final token = store.api.token ?? '';
    final url = CallService.buildCallUrl(
      token: token,
      callId: widget.callId,
      role: widget.isIncoming ? 'callee' : 'caller',
      peerName: widget.peerName,
    );
    await CallService.startEngine(url);
    if (!CallService.isAndroidNative && mounted) {
      setState(() {
        _phase = 'connected';
        _statusText = 'Suara terbuka di tab panggilan!';
      });
      _startDurationTicker();
    }
  }

  Future<void> _rejectCall() async {
    if (_closing) return;
    _closing = true;
    _phase = 'ended';
    _pollTimer?.cancel();
    _durationTimer?.cancel();
    final store = _storeRef ?? AppStoreScope.of(context);
    BalayNotify.cancel(7700 + (widget.callId % 100));
    try {
      await store.api.post('calls/reject', {'callId': widget.callId}).timeout(const Duration(seconds: 4));
    } catch (_) {}
    await CallService.stopEngine();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _closeCall({bool notifyServer = true}) async {
    if (_closing) return;
    _closing = true;
    _phase = 'ended';
    _pollTimer?.cancel();
    _durationTimer?.cancel();
    BalayNotify.cancel(7700 + (widget.callId % 100));
    final store = _storeRef;
    if (notifyServer && store != null) {
      try {
        await store.api.post('calls/end', {'callId': widget.callId}).timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    await CallService.stopEngine();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _evtSub?.cancel();
    _pollTimer?.cancel();
    _durationTimer?.cancel();
    _rippleCtrl.dispose();
    _waveCtrl.dispose();
    BalayNotify.cancel(7700 + (widget.callId % 100));
    if (!_closing && _storeRef != null) {
      _closing = true;
      _storeRef!.api.post('calls/end', {'callId': widget.callId}).catchError((_) => <String, dynamic>{});
    }
    CallService.stopEngine();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mm = (_elapsedSec ~/ 60).toString().padLeft(2, '0');
    final ss = (_elapsedSec % 60).toString().padLeft(2, '0');
    final initials = widget.peerName.trim().isNotEmpty
        ? widget.peerName.trim().split(RegExp(r'\s+')).take(2).map((p) => p[0]).join().toUpperCase()
        : 'B';
    final awaitingAnswer = widget.isIncoming && !_engineStarted && _phase == 'ringing';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          if (awaitingAnswer) {
            _rejectCall();
          } else {
            _closeCall(notifyServer: true);
          }
        }
      },
      child: Scaffold(
      backgroundColor: Editorial.ink,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _phase == 'connected' ? Editorial.mint : Editorial.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _phase == 'connected' ? 'SUARA HD • $mm:$ss' : 'BALAY CALL',
                          style: AppText.label(size: 11, weight: FontWeight.w800, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => _closeCall(notifyServer: true),
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  ),
                ],
              ),
            ),
            const Spacer(),
            // Triple concentric pulsing ripple avatar
            SizedBox(
              width: 250,
              height: 250,
              child: AnimatedBuilder(
                animation: _rippleCtrl,
                builder: (_, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Builder(builder: (_) {
                        final t = (_rippleCtrl.value + i / 3) % 1.0;
                        final size = 112 + t * 130;
                        return Container(
                          width: size,
                          height: size,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (_phase == 'connected' ? Editorial.mint : AppColors.purple)
                                  .withValues(alpha: (1.0 - t) * 0.55),
                              width: 2.2,
                            ),
                          ),
                        );
                      }),
                    FriendAvatar(
                      initials: initials,
                      color: widget.peerColor,
                      size: 112,
                      online: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(widget.peerName, style: AppText.display(size: 24, color: Colors.white)),
            if (widget.peerHandle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('@${widget.peerHandle}', style: AppText.label(size: 13, color: Colors.white54)),
            ],
            const SizedBox(height: 10),
            Text(
              _statusText,
              textAlign: TextAlign.center,
              style: AppText.body(
                size: 14,
                weight: FontWeight.w700,
                color: _phase == 'connected' ? Editorial.mint : Editorial.amber,
              ),
            ),
            const SizedBox(height: 22),
            // Live animated audio equalizer bars
            SizedBox(
              height: 46,
              child: AnimatedBuilder(
                animation: _waveCtrl,
                builder: (_, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: List.generate(9, (i) {
                    final wave = math.sin(_waveCtrl.value * math.pi * 2 + i * 0.7).abs();
                    final base = _phase == 'connected' ? (_muted ? 0.14 : (0.25 + _voiceLevel * 0.75)) : 0.25;
                    final h = (8 + wave * 34 * base).clamp(6.0, 44.0);
                    return Container(
                      width: 5,
                      height: h,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: _phase == 'connected' ? Editorial.mint : Editorial.orchid,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
              ),
            ),
            if (_phase == 'failed' && (widget.peerPhone ?? '').isNotEmpty) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () {
                  AppStoreScope.of(context).openWhatsApp(
                    phone: widget.peerPhone,
                    message: 'Halo ${widget.peerName}, aku lagi nelpon lewat Balay!',
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.waGreen,
                  side: const BorderSide(color: AppColors.waGreen),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.call_rounded, size: 18),
                label: const Text('Alihkan ke WhatsApp'),
              ),
            ],
            const Spacer(),
            // Bottom call actions
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 36),
              child: awaitingAnswer
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _CallCircleBtn(
                          icon: Icons.call_end_rounded,
                          label: 'Tolak',
                          bg: AppColors.danger,
                          fg: Colors.white,
                          size: 72,
                          onTap: _rejectCall,
                        ),
                        _CallCircleBtn(
                          icon: Icons.call_rounded,
                          label: 'Terima',
                          bg: Editorial.mint,
                          fg: Editorial.ink,
                          size: 72,
                          onTap: _acceptAndStart,
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _CallCircleBtn(
                          icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                          label: _muted ? 'Mati' : 'Mic',
                          bg: _muted ? Colors.white : Colors.white.withValues(alpha: 0.14),
                          fg: _muted ? Editorial.ink : Colors.white,
                          onTap: () {
                            setState(() => _muted = !_muted);
                            CallService.toggleMute();
                          },
                        ),
                        _CallCircleBtn(
                          icon: Icons.call_end_rounded,
                          label: 'Akhiri',
                          bg: AppColors.danger,
                          fg: Colors.white,
                          size: 72,
                          onTap: () => _closeCall(notifyServer: true),
                        ),
                        _CallCircleBtn(
                          icon: _speaker ? Icons.volume_up_rounded : Icons.volume_down_rounded,
                          label: _speaker ? 'Speaker' : 'Normal',
                          bg: _speaker ? Editorial.amber : Colors.white.withValues(alpha: 0.14),
                          fg: _speaker ? Editorial.ink : Colors.white,
                          onTap: () {
                            setState(() => _speaker = !_speaker);
                            CallService.setSpeaker(_speaker);
                          },
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

class _CallCircleBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final double size;
  final VoidCallback onTap;

  const _CallCircleBtn({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    this.size = 58,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SpringTap(
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(icon, color: fg, size: size * 0.44),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: AppText.label(size: 11.5, color: Colors.white70)),
      ],
    );
  }
}
