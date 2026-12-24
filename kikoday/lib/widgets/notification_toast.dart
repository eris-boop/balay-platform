import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'balay_animations.dart';
import 'motion_art.dart';

/// Animated floating heads-up notification toast banner (works on Android & Web!).
class BalayToastOverlay {
  static OverlayEntry? _current;
  static Timer? _timer;

  static void show(
    BuildContext context, {
    required String title,
    required String body,
    IconData icon = Icons.notifications_active_rounded,
    Color accent = AppColors.purple,
    VoidCallback? onTap,
  }) {
    _current?.remove();
    _timer?.cancel();

    final overlay = Overlay.of(context, rootOverlay: true);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _FloatingBanner(
        title: title,
        body: body,
        icon: icon,
        accent: accent,
        onTap: () {
          entry.remove();
          _current = null;
          onTap?.call();
        },
        onDismiss: () {
          entry.remove();
          _current = null;
        },
      ),
    );
    _current = entry;
    overlay.insert(entry);
    _timer = Timer(const Duration(seconds: 4), () {
      try {
        entry.remove();
      } catch (_) {}
      if (_current == entry) _current = null;
    });
  }
}

class _FloatingBanner extends StatefulWidget {
  final String title;
  final String body;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  const _FloatingBanner({
    required this.title,
    required this.body,
    required this.icon,
    required this.accent,
    required this.onTap,
    required this.onDismiss,
  });

  @override
  State<_FloatingBanner> createState() => _FloatingBannerState();
}

class _FloatingBannerState extends State<_FloatingBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 380))
      ..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top + 10;
    final slide = Tween<Offset>(begin: const Offset(0, -1.2), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut));
    return Positioned(
      left: 14,
      right: 14,
      top: top,
      child: SlideTransition(
        position: slide,
        child: Material(
          color: Colors.transparent,
          child: Dismissible(
            key: UniqueKey(),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onDismiss(),
            child: SpringTap(
              onTap: widget.onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Editorial.ink,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: AppShadows.softCard,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: widget.accent.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(widget.icon, color: widget.accent, size: 21),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.h2(size: 13.5, color: Colors.white),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            widget.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.label(size: 11.5, color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 20),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
