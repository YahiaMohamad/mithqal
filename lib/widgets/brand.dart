import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// «مثقال» in Reem Kufi, one dot of the ث lit in amber.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 36});

  /// Height in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    Theme.of(context).brightness == Brightness.dark
        ? 'assets/brand/word_light.png'
        : 'assets/brand/word.png',
    height: size,
    semanticLabel: 'مِثقال',
  );
}

/// The verse the name comes from.
class NameVerse extends StatelessWidget {
  const NameVerse({super.key, this.size = 21});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '﴿فَمَن يَعْمَلْ مِثْقَالَ ذَرَّةٍ خَيْرًا يَرَهُ﴾',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: kReadFont,
            letterSpacing: 0,
            fontSize: size,
            height: 1.8,
            color: c.ink,
          ),
        ),
        Text('الزلزلة ٧', style: TextStyle(fontSize: 12, color: c.muted)),
      ],
    );
  }
}

class SoftCard extends StatelessWidget {
  const SoftCard({
    super.key,
    required this.child,
    this.onTap,
    this.radius = 18,
    this.color,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double radius;
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: color ?? c.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: color == null ? BorderSide(color: c.line) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
