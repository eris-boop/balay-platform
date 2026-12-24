import 'dart:async';
import 'package:flutter/material.dart';
import '../services/app_updater.dart';
import '../theme/app_theme.dart';
import 'balay_animations.dart';
import 'motion_art.dart';

Future<void> showBalayUpdateSheet(
  BuildContext context, {
  required AppVersionInfo latest,
  required String installedVersion,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    isDismissible: !latest.forceUpdate,
    enableDrag: !latest.forceUpdate,
    backgroundColor: Colors.transparent,
    builder: (_) => _UpdateSheetBody(
      latest: latest,
      installedVersion: installedVersion,
    ),
  );
}

class _UpdateSheetBody extends StatefulWidget {
  final AppVersionInfo latest;
  final String installedVersion;

  const _UpdateSheetBody({
    required this.latest,
    required this.installedVersion,
  });

  @override
  State<_UpdateSheetBody> createState() => _UpdateSheetBodyState();
}

class _UpdateSheetBodyState extends State<_UpdateSheetBody> {
  StreamSubscription<UpdateProgress>? _sub;
  UpdateProgress _progress = const UpdateProgress();
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _sub = AppUpdater.watchProgress().listen((p) {
      if (mounted) setState(() => _progress = p);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _startUpdate() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final st = await AppUpdater.downloadAndInstall(widget.latest.apkUrl);
      if (!mounted) return;
      if (st == 'need_permission') {
        setState(() {
          _busy = false;
          _message = 'Aktifkan izin "Instal aplikasi tidak dikenal" lalu tekan Unduh & Pasang lagi.';
        });
      } else if (st == 'installing') {
        setState(() {
          _busy = false;
          _message = 'File APK siap! Ikuti konfirmasi instalasi di layar HP kamu.';
        });
      } else {
        setState(() => _busy = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Gagal unduh langsung ($e). Gunakan tombol Buka di Browser.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.latest;
    final pct = _progress.progress.clamp(0, 100);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
      decoration: BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.circular(32),
        boxShadow: AppShadows.softCard,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.purple, Editorial.orchid],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.system_update_rounded, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('UPDATE TERSEDIA', style: AppText.display(size: 18)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.softGray,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text('v${widget.installedVersion}', style: AppText.label(size: 10.5, color: AppColors.inkMuted)),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 5),
                          child: Icon(Icons.arrow_forward_rounded, size: 13, color: AppColors.purple),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.mintSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'v${l.version} • ${l.apkSizeMb.toStringAsFixed(1)} MB',
                            style: AppText.label(size: 10.5, weight: FontWeight.w800, color: AppColors.mintDeep),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (l.changelog.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.pearl,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Yang baru di versi ini:', style: AppText.label(size: 11.5, weight: FontWeight.w800, color: Editorial.ink)),
                  const SizedBox(height: 8),
                  ...l.changelog.map((c) => Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.check_circle_rounded, size: 15, color: AppColors.purple),
                            const SizedBox(width: 7),
                            Expanded(child: Text(c, style: AppText.body(size: 12.5))),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ],
          if (_busy || _progress.status == 'downloading') ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Mengunduh pembaruan...', style: AppText.label(size: 12, weight: FontWeight.w800, color: AppColors.purple)),
                Text('$pct%', style: AppText.stat(size: 16, color: Editorial.ink)),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: pct > 0 ? pct / 100.0 : null,
                minHeight: 10,
                backgroundColor: AppColors.softGray,
                valueColor: const AlwaysStoppedAnimation(AppColors.purple),
              ),
            ),
            const SizedBox(height: 8),
            const BreathePulseOrb(color: AppColors.purple, size: 32),
          ],
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, textAlign: TextAlign.center, style: AppText.label(size: 12, color: AppColors.inkMuted)),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: SpringTap(
              onTap: _busy ? () {} : _startUpdate,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 15),
                decoration: BoxDecoration(
                  color: Editorial.ink,
                  borderRadius: BorderRadius.circular(999),
                ),
                alignment: Alignment.center,
                child: Text(
                  _busy ? 'Mengunduh...' : 'Unduh & Pasang Sekarang',
                  style: AppText.body(size: 14, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => AppUpdater.openInBrowser(l.apkUrl),
                  icon: const Icon(Icons.open_in_browser_rounded, size: 17),
                  label: const Text('Buka di Browser'),
                ),
              ),
              if (!l.forceUpdate)
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Nanti dulu'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class BreathePulseOrb extends StatefulWidget {
  final Color color;
  final double size;

  const BreathePulseOrb({super.key, this.color = AppColors.purple, this.size = 44});

  @override
  State<BreathePulseOrb> createState() => _BreathePulseOrbState();
}

class _BreathePulseOrbState extends State<BreathePulseOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, _) {
        final s = 0.78 + _ctrl.value * 0.28;
        return Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          child: Transform.scale(
            scale: s,
            child: Container(
              width: widget.size * 0.65,
              height: widget.size * 0.65,
              decoration: BoxDecoration(
                color: widget.color.withValues(alpha: 0.25 + _ctrl.value * 0.35),
                shape: BoxShape.circle,
              ),
            ),
          ),
        );
      },
    );
  }
}
