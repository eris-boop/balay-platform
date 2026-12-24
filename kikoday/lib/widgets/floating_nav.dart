import 'package:flutter/material.dart';
import '../widgets/motion_art.dart';

/// Crisp Ink-Black floating pill bottom nav bar straight from Image 2 ("Move / Sync")!
/// 5 clean tabs: Home • Kalender • Belajar • Chat • Achives
class FloatingPillNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  final int unreadChats;

  const FloatingPillNavBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    this.unreadChats = 0,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.home_outlined, Icons.home_rounded, 0),
      (Icons.calendar_today_outlined, Icons.calendar_today_rounded, 0),
      (Icons.school_outlined, Icons.school_rounded, 0),
      (Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, unreadChats),
      (Icons.bar_chart_outlined, Icons.bar_chart_rounded, 0),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: Editorial.ink,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: Editorial.ink.withValues(alpha: 0.28),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(items.length, (i) {
              final item = items[i];
              final active = i == currentIndex;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelect(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    height: 50,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: active ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Icon(
                            active ? item.$2 : item.$1,
                            size: 23,
                            color: active ? Editorial.ink : Colors.white.withValues(alpha: 0.72),
                          ),
                          if (item.$3 > 0)
                            Positioned(
                              right: -7,
                              top: -5,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                                decoration: BoxDecoration(
                                  color: Editorial.pink,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: Editorial.ink, width: 1.4),
                                ),
                                child: Center(
                                  child: Text(
                                    item.$3 > 9 ? '9+' : '${item.$3}',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
