import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../screens/feedback_screen.dart';
import '../services/insider.dart';

/// Around the whole app, so a picture can be taken of what is on screen.
final screenKey = GlobalKey();

/// What is on screen now, small enough to send. Null if it cannot be taken.
Future<Uint8List?> _picture() async {
  try {
    final box = screenKey.currentContext?.findRenderObject();
    if (box is! RenderRepaintBoundary) return null;
    final side = box.size.longestSide;
    final image = await box.toImage(pixelRatio: 1280 / side);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

/// Straight to the form. The picture stays in memory, and is only sent if the
/// person adds it.
Future<void> openFeedback(BuildContext context, {String initial = ''}) async {
  final navigator = Navigator.of(context);
  final picture = await _picture();
  await navigator.push(
    MaterialPageRoute<void>(
      builder: (_) => TrackScreen(
        'feedback',
        child: FeedbackScreen(initial: initial, screen: picture),
      ),
    ),
  );
}

/// The same button, in the same place, on every screen.
class FeedbackButton extends StatelessWidget {
  const FeedbackButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'ابعت رأيك أو مشكلة',
    icon: const Icon(Icons.chat_bubble_outline),
    onPressed: () => openFeedback(context),
  );
}
