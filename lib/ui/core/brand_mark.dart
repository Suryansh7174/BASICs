import 'package:flutter/material.dart';

import 'theme.dart';

/// Single source of truth for the BASICs mark in Flutter UI.
///
/// Until the owner-supplied final logo image asset is added, [logoAssetPath]
/// remains `null` and a crisp Barlow Condensed text wordmark placeholder renders
/// with consistent clear space and zero synthetic illustration. When the final
/// raster/vector asset is supplied, set [logoAssetPath] and register the file in
/// `pubspec.yaml` so it renders proportionally via [BoxFit.contain].
class BasicsBrandMark extends StatelessWidget {
  const BasicsBrandMark({
    super.key,
    this.height = 28,
    this.showWordmarkAlongsideLogo = true,
  });

  /// Swap to e.g. `'assets/branding/basics_logo.png'` once final asset is supplied.
  static const String? logoAssetPath = null;

  final double height;
  final bool showWordmarkAlongsideLogo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final asset = logoAssetPath;

    if (asset != null) {
      return Semantics(
        label: 'BASICs logo',
        image: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: height,
              child: Image.asset(
                asset,
                height: height,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
              ),
            ),
            if (showWordmarkAlongsideLogo) ...[
              const SizedBox(width: 8),
              _WordmarkText(height: height, color: p.inkPrimary),
            ],
          ],
        ),
      );
    }

    return Semantics(
      label: 'BASICs',
      header: true,
      child: Padding(
        // Clear space proportional to mark height (Brand Design guideline).
        padding: EdgeInsets.symmetric(vertical: (height * 0.1).clamp(2, 6)),
        child: _WordmarkText(height: height, color: p.inkPrimary),
      ),
    );
  }
}

class _WordmarkText extends StatelessWidget {
  const _WordmarkText({required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      'BASICs',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: 'BarlowCondensed',
        fontSize: height,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.0,
        color: color,
      ),
    );
  }
}
