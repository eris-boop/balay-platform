import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/app_models.dart';
import '../services/balay_notify.dart';
import '../services/run_service.dart';
import '../services/rust_core.dart';
import '../state/app_store.dart';
import '../theme/app_theme.dart';
import '../widgets/balay_animations.dart';
import '../widgets/common_ui.dart';
import '../widgets/macro_animations.dart';
import '../widgets/motion_art.dart';

/// Strava-style live OpenStreetMap Run & Walk Tracker backed by native Android
/// GPS Foreground Service (`BalayRunService`) + embedded Leaflet OpenStreetMap!
/// All GPS routes, splits, and history stay 100% on-device (ZERO DB bloat!).
class RunTimerScreen extends StatefulWidget {
  final RunSession run;

  const RunTimerScreen({super.key, required this.run});

  @override
  State<RunTimerScreen> createState() => _RunTimerScreenState();
}

class _RunTimerScreenState extends State<RunTimerScreen> {
  StreamSubscription<RunSnapshot>? _nativeSub;
  Timer? _webFallbackTimer;
  MethodChannel? _mapChannel;

  String _mode = 'run'; // run | walk
  String _layer = 'osm'; // osm | voyager | dark
  bool _mapExpanded = false;
  bool _running = false;
  bool _paused = false;

  int _elapsedSec = 0;
  double _distanceKm = 0.0;
  int _calories = 0;
  int _steps = 0;
  int _paceSecPerKm = 0;
  double _accuracyM = -1.0;
  String _gpsStatus = 'Siap GPS';
  String _trackJson = '[]';
  String _splitsJson = '[]';
  List<RunSplit> _splits = const [];
  bool _rustEngineActive = false;

  @override
  void initState() {
    super.initState();
    if (RunService.isAndroidNative) {
      BalayNotify.requestPermissions();
      RunService.getState().then((s) {
        if (!mounted) return;
        if (s.running && (s.runId.isEmpty || s.runId == widget.run.id)) {
          _applySnapshot(s);
        }
      });
      _nativeSub = RunService.watchTicks().listen((s) {
        if (!mounted) return;
        if (s.runId.isEmpty || s.runId == widget.run.id) {
          _applySnapshot(s);
        }
      });
    } else {
      _gpsStatus = 'Mode Web (GPS di HP)';
    }
  }

  void _applySnapshot(RunSnapshot s) {
    setState(() {
      _mode = s.mode;
      _elapsedSec = s.elapsedSeconds;
      _distanceKm = s.distanceKm;
      _calories = s.calories;
      _steps = s.steps;
      _paceSecPerKm = s.paceSecPerKm;
      _accuracyM = s.accuracyM;
      _gpsStatus = s.gpsStatus;
      _trackJson = s.trackJson;
      _splitsJson = s.splitsJson;
      _splits = s.splits;
      _running = s.running;
      _paused = s.paused;
      _rustEngineActive = s.rustEngine;
    });
    _pushMapRoute();
  }

  void _pushMapRoute() {
    var payloadTrack = _trackJson;
    try {
      final raw = jsonDecode(_trackJson);
      if (raw is List && raw.length > 6) {
        final pts = raw
            .whereType<List>()
            .where((p) => p.length >= 2)
            .map((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()])
            .toList();
        final compact = RustCore.simplifyRoute(pts, epsilonM: 2.5);
        payloadTrack = jsonEncode(compact);
      }
    } catch (_) {}
    _mapChannel?.invokeMethod('updateRoute', {
      'pointsJson': payloadTrack,
      'splitsJson': _splitsJson,
      'accuracyM': _accuracyM,
      'paused': _paused,
      'mode': _mode,
    }).catchError((_) {});
  }

  void _cycleLayer() {
    const order = ['osm', 'voyager', 'dark'];
    final next = order[(order.indexOf(_layer) + 1) % order.length];
    setState(() => _layer = next);
    _mapChannel?.invokeMethod('setLayer', {'layer': next}).catchError((_) {});
  }

  void _setMode(String mode) {
    setState(() => _mode = mode);
    if (RunService.isAndroidNative) {
      RunService.setMode(mode);
    }
    _pushMapRoute();
  }

  void _startWebTicker() {
    _webFallbackTimer?.cancel();
    _webFallbackTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_running || _paused) return;
      setState(() => _elapsedSec += 1);
    });
  }

  @override
  void dispose() {
    _nativeSub?.cancel();
    _webFallbackTimer?.cancel();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (!_running) {
      setState(() {
        _running = true;
        _paused = false;
      });
      if (RunService.isAndroidNative) {
        await BalayNotify.requestPermissions();
        await RunService.startRun(
          runId: widget.run.id,
          title: widget.run.title,
          mode: _mode,
          targetKm: widget.run.targetKm,
          targetMinutes: widget.run.targetMinutes,
          initialSeconds: _elapsedSec,
        );
      } else {
        _startWebTicker();
      }
      return;
    }

    if (!_paused) {
      setState(() => _paused = true);
      if (RunService.isAndroidNative) {
        await RunService.pauseRun();
      } else {
        _webFallbackTimer?.cancel();
      }
    } else {
      setState(() => _paused = false);
      if (RunService.isAndroidNative) {
        await RunService.resumeRun();
      } else {
        _startWebTicker();
      }
    }
    _pushMapRoute();
  }

  Future<void> _reset() async {
    _webFallbackTimer?.cancel();
    if (RunService.isAndroidNative) {
      await RunService.stopRun();
    }
    if (!mounted) return;
    setState(() {
      _running = false;
      _paused = false;
      _elapsedSec = 0;
      _distanceKm = 0.0;
      _calories = 0;
      _steps = 0;
      _paceSecPerKm = 0;
      _trackJson = '[]';
      _splitsJson = '[]';
      _splits = const [];
    });
    _pushMapRoute();
  }

  Future<void> _finish() async {
    _webFallbackTimer?.cancel();
    var finalSec = _elapsedSec;
    var finalDist = _distanceKm;
    if (RunService.isAndroidNative) {
      final snap = await RunService.stopRun();
      if (snap.elapsedSeconds > finalSec) finalSec = snap.elapsedSeconds;
      if (snap.distanceKm > finalDist) finalDist = snap.distanceKm;
    }
    if (!mounted) return;
    final store = AppStoreScope.of(context);
    store.completeRun(
      widget.run.id,
      finalSec > 0 ? finalSec : widget.run.targetMinutes * 60,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Mantap! "${widget.run.title}" selesai (${finalDist.toStringAsFixed(2)} km • ${formatTimer(finalSec)})! Tersimpan lokal + (+35 XP)',
        ),
      ),
    );
  }

  Future<void> _showLocalHistorySheet() async {
    final items = await RunService.getLocalHistory();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('RIWAYAT RUTE LOKAL', style: AppText.display(size: 16)),
                Text('Hemat DB', style: AppText.label(size: 11, color: AppColors.mintDeep)),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Belum ada riwayat rute GPS lokal.\nSelesaikan 1 sesi lari/jalan untuk melihat replay rute!',
                    textAlign: TextAlign.center,
                    style: AppText.body(size: 12.5, color: AppColors.inkMuted),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final it = items[i];
                    return ListTile(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      tileColor: AppColors.pearl,
                      leading: CircleAvatar(
                        backgroundColor: it.mode == 'walk' ? AppColors.skySoft : AppColors.mintSoft,
                        child: Icon(
                          it.mode == 'walk' ? Icons.directions_walk_rounded : Icons.directions_run_rounded,
                          color: it.mode == 'walk' ? AppColors.skyDeep : AppColors.mintDeep,
                        ),
                      ),
                      title: Text(it.title, style: AppText.body(size: 13.5, weight: FontWeight.w800)),
                      subtitle: Text(
                        '${it.distanceKm.toStringAsFixed(2)} km • ${formatTimer(it.elapsedSeconds)} • ${it.calories} kkal',
                        style: AppText.label(size: 11, color: AppColors.inkMuted),
                      ),
                      trailing: const Icon(Icons.map_rounded, color: AppColors.purple),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        setState(() {
                          _trackJson = it.trackJson;
                          _splitsJson = it.splitsJson;
                          _mode = it.mode;
                          _mapExpanded = true;
                        });
                        _pushMapRoute();
                        _mapChannel?.invokeMethod('fitFull').catchError((_) {});
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_distanceKm / widget.run.targetKm.clamp(0.5, 100)).clamp(
      0.0,
      1.0,
    );
    final isMoving = _running && !_paused;
    final paceStr = _paceSecPerKm > 0
        ? '${_paceSecPerKm ~/ 60}:${(_paceSecPerKm % 60).toString().padLeft(2, '0')}'
        : '--:--';
    final gpsGood =
        _gpsStatus.contains('Akurat') || _gpsStatus.contains('Stabil');
    final layerLabel = _layer == 'osm' ? 'OSM' : (_layer == 'voyager' ? 'Clean' : 'Dark');

    return Scaffold(
      backgroundColor: Editorial.ink,
      body: Stack(
        children: [
          // 1. LIVE INTERACTIVE OPENSTREETMAP (Strava Full Background!)
          Positioned.fill(
            bottom: _mapExpanded ? 180 : 300,
            child: RunService.isAndroidNative
                ? AndroidView(
                    viewType: 'balay/osm_map',
                    creationParams: {'layer': _layer},
                    creationParamsCodec: const StandardMessageCodec(),
                    gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                      Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
                    },
                    onPlatformViewCreated: (id) {
                      _mapChannel = MethodChannel('balay/osm_map_$id');
                      Future.delayed(const Duration(milliseconds: 600), _pushMapRoute);
                    },
                  )
                : Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF1A1829), Color(0xFF28224A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.map_rounded, size: 52, color: Editorial.mint),
                          const SizedBox(height: 10),
                          Text('Peta Rute OpenStreetMap', style: AppText.h2(size: 16, color: Colors.white)),
                          const SizedBox(height: 4),
                          Text(
                            'Tracking GPS langsung tersedia di APK Android.\nBuka di browser untuk melihat peta OSM:',
                            textAlign: TextAlign.center,
                            style: AppText.label(size: 11.5, color: Colors.white70),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => launchUrl(
                              Uri.parse('https://humble-lavenderblush-eagle-95.hostingersite.com/run-map/index.html'),
                              mode: LaunchMode.externalApplication,
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Editorial.mint,
                              side: const BorderSide(color: Editorial.mint),
                              shape: const StadiumBorder(),
                            ),
                            icon: const Icon(Icons.open_in_new_rounded, size: 16),
                            label: const Text('Buka OpenStreetMap'),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),

          // 2. Top Floating Bar: Mode LARI/JALAN + GPS Signal + Minimize
          Positioned(
            left: 14,
            right: 14,
            top: MediaQuery.of(context).padding.top + 8,
            child: Row(
              children: [
                SpringTap(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Editorial.ink.withValues(alpha: 0.88),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 24),
                  ),
                ),
                const SizedBox(width: 8),
                // LARI / JALAN segmented switch
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Editorial.ink.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ModePill('Lari', _mode == 'run', Editorial.mint, () => _setMode('run')),
                      _ModePill('Jalan', _mode == 'walk', AppColors.sky, () => _setMode('walk')),
                    ],
                  ),
                ),
                const Spacer(),
                if (_rustEngineActive || RustCore.isNativeLoaded)
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: Editorial.ink.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Editorial.mint.withValues(alpha: 0.55)),
                    ),
                    child: Text(
                      'RUST',
                      style: AppText.label(size: 9.5, weight: FontWeight.w900, color: Editorial.mint),
                    ),
                  ),
                PulseBadge(
                  text: _paused ? 'Dijeda' : (gpsGood ? 'GPS ±${_accuracyM.round()}m' : _gpsStatus),
                  bg: _paused
                      ? Editorial.amber
                      : (gpsGood ? Editorial.mint : AppColors.purpleSoft),
                  fg: Editorial.ink,
                ),
              ],
            ),
          ),

          // 3. Map Right-Side Controls (Layer OSM/Clean/Dark + Recenter + Expand + History)
          Positioned(
            right: 14,
            bottom: (_mapExpanded ? 196 : 316),
            child: Column(
              children: [
                _MapMiniFab(
                  icon: Icons.layers_rounded,
                  label: layerLabel,
                  onTap: _cycleLayer,
                ),
                const SizedBox(height: 8),
                _MapMiniFab(
                  icon: Icons.my_location_rounded,
                  onTap: () => _mapChannel?.invokeMethod('recenter').catchError((_) {}),
                ),
                const SizedBox(height: 8),
                _MapMiniFab(
                  icon: _mapExpanded ? Icons.close_fullscreen_rounded : Icons.open_in_full_rounded,
                  onTap: () => setState(() => _mapExpanded = !_mapExpanded),
                ),
                if (RunService.isAndroidNative) ...[
                  const SizedBox(height: 8),
                  _MapMiniFab(
                    icon: Icons.history_rounded,
                    onTap: _showLocalHistorySheet,
                  ),
                ],
              ],
            ),
          ),

          // 4. Bottom Strava Telemetry Sheet
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              decoration: BoxDecoration(
                color: Editorial.ink,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
                boxShadow: AppShadows.softCard,
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Big live timer + distance hero
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.run.title.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.label(size: 10.5, weight: FontWeight.w800, color: Editorial.amber),
                              ),
                              Text(
                                formatTimer(_elapsedSec),
                                style: AppText.stat(size: 38, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${_distanceKm.toStringAsFixed(2)} km',
                              style: AppText.stat(
                                size: 24,
                                color: _mode == 'walk' ? AppColors.sky : Editorial.mint,
                              ),
                            ),
                            Text(
                              'Target ${widget.run.targetKm} km (${(progress * 100).round()}%)',
                              style: AppText.label(size: 10.5, color: Colors.white60),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress.clamp(0.02, 1.0),
                        minHeight: 7,
                        backgroundColor: Colors.white12,
                        valueColor: AlwaysStoppedAnimation(
                          _mode == 'walk' ? AppColors.sky : Editorial.mint,
                        ),
                      ),
                    ),
                    if (!_mapExpanded) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _DarkStat('PACE', '$paceStr /km', Editorial.amber),
                          _DarkStat(
                            _mode == 'walk' ? 'LANGKAH' : 'KALORI',
                            _mode == 'walk' ? '$_steps' : '~$_calories kkal',
                            Editorial.mint,
                          ),
                          _DarkStat(
                            _mode == 'walk' ? 'KALORI' : 'LANGKAH',
                            _mode == 'walk' ? '~$_calories kkal' : '$_steps',
                            AppColors.sky,
                          ),
                        ],
                      ),
                      if (_splits.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 28,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _splits.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 6),
                            itemBuilder: (_, i) {
                              final sp = _splits[i];
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'KM ${sp.km} • ${sp.formatted}',
                                  style: AppText.label(size: 10.5, weight: FontWeight.w800, color: Editorial.amber),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 14),
                    // Action buttons
                    Row(
                      children: [
                        SpringTap(
                          onTap: _reset,
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.replay_rounded, color: Colors.white, size: 21),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SpringTap(
                            onTap: _toggle,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              height: 52,
                              decoration: BoxDecoration(
                                color: isMoving ? Editorial.amber : Colors.white,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isMoving ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: Editorial.ink,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    !_running
                                        ? (_mode == 'walk' ? 'Mulai Jalan' : 'Mulai Lari')
                                        : (_paused ? 'Lanjut' : 'Jeda'),
                                    style: AppText.h2(size: 15, color: Editorial.ink),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SpringTap(
                          onTap: _finish,
                          child: Container(
                            width: 50,
                            height: 50,
                            decoration: const BoxDecoration(
                              color: Editorial.mint,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check_rounded, color: AppColors.mintDeep, size: 26),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  const _ModePill(this.label, this.active, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppText.label(
            size: 11.5,
            weight: FontWeight.w800,
            color: active ? Editorial.ink : Colors.white70,
          ),
        ),
      ),
    );
  }
}

class _MapMiniFab extends StatelessWidget {
  final IconData icon;
  final String? label;
  final VoidCallback onTap;

  const _MapMiniFab({required this.icon, this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SpringTap(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: label != null ? 10 : 0, vertical: 0),
        height: 40,
        constraints: const BoxConstraints(minWidth: 40),
        decoration: BoxDecoration(
          color: Editorial.ink.withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 18),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(label!, style: AppText.label(size: 10.5, weight: FontWeight.w800, color: Colors.white)),
            ],
          ],
        ),
      ),
    );
  }
}

class _DarkStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _DarkStat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: AppText.label(size: 9.5, color: Colors.white54)),
          const SizedBox(height: 2),
          Text(value, style: AppText.h2(size: 14, color: color)),
        ],
      ),
    );
  }
}
