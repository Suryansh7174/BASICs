import 'package:flutter/material.dart';

import 'theme.dart';

/// Compact in-app status capsule inspired by Dynamic Island patterns.
///
/// Positioned strictly inside the app's own safe header chrome (never over the
/// phone's camera cutout/status bar, and never above other apps).
class BasicsStatusCapsule extends StatelessWidget {
  const BasicsStatusCapsule({
    super.key,
    required this.label,
    required this.isWorking,
    this.onTap,
  });

  final String label;
  final bool isWorking;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);

    return Semantics(
      liveRegion: true,
      button: onTap != null,
      label: 'BASICs local status: $label',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          // Keeps >= 48dp touch height without forcing infinite horizontal expansion.
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220, minHeight: 36),
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                padding: EdgeInsets.symmetric(
                  horizontal: isWorking ? 14 : 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: p.capsuleBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.capsuleBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: duration,
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            isWorking ? p.capsuleDotActive : p.capsuleDotIdle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'AtkinsonHyperlegible',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.1,
                          color: p.capsuleInk,
                        ),
                      ),
                    ),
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
