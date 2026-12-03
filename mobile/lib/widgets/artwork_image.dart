import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../theme/whis_theme.dart';

class ArtworkImage extends StatelessWidget {
  final String? url;
  final double size;
  final double radius;
  final WhisPalette palette;

  const ArtworkImage({
    super.key,
    required this.url,
    required this.size,
    required this.palette,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: palette.muted,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: palette.border, width: 0.6),
      ),
      clipBehavior: Clip.antiAlias,
      child: url != null && url!.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              placeholder: (_, _) => _fallback(),
              errorWidget: (_, _, _) => _fallback(),
            )
          : _fallback(),
    );
  }

  Widget _fallback() {
    return Container(
      color: palette.muted,
      alignment: Alignment.center,
      child: Image.asset(
        'assets/images/logo.png',
        width: size * 0.55,
        height: size * 0.55,
        fit: BoxFit.contain,
      ),
    );
  }
}
