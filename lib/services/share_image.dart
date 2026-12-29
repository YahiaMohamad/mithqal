import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../theme/app_theme.dart';
import 'forsa.dart';

const _pine = Color(0xFF173A35), _sand = Color(0xFFF4EDDD);
const _amber = Color(0xFFE9A55B);

/// One opportunity drawn as a picture to send: 1080 wide, as tall as needed.
Future<Uint8List> forsaPicture(Forsa forsa) async {
  const width = 1080.0, side = 90.0;
  TextPainter lay(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
  )..layout(minWidth: width - 2 * side, maxWidth: width - 2 * side);
  final parts = [
    (
      lay(
        forsa.title,
        const TextStyle(
          fontFamily: kUiFont,
          fontSize: 54,
          fontWeight: FontWeight.w700,
          color: _amber,
        ),
      ),
      50.0,
    ),
    (
      lay(
        '«${forsa.text}»',
        TextStyle(
          fontFamily: kReadFont,
          // A long narration gets smaller letters, not a very tall picture.
          fontSize: forsa.text.length > 250 ? 46 : 62,
          height: 2,
          color: _sand,
        ),
      ),
      40.0,
    ),
    (
      lay(
        forsa.reference,
        const TextStyle(fontFamily: kUiFont, fontSize: 34, color: _sand),
      ),
      90.0,
    ),
    (
      lay(
        'مِثقال',
        const TextStyle(
          fontFamily: kUiFont,
          fontSize: 40,
          fontWeight: FontWeight.w700,
          color: _amber,
        ),
      ),
      0.0,
    ),
  ];
  final body = parts.fold(0.0, (h, p) => h + p.$1.height + p.$2);
  final height = body + 2 * side < width ? width : body + 2 * side;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Rect.fromLTWH(0, 0, width, height), Paint()..color = _pine);
  var y = (height - body) / 2;
  for (final (painter, gap) in parts) {
    painter.paint(canvas, Offset(side, y));
    y += painter.height + gap;
    painter.dispose();
  }
  final image = await recorder.endRecording().toImage(
    width.toInt(),
    height.toInt(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
