import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import 'content.dart';
import 'forsa.dart';

const _pine = Color(0xFF173A35), _sand = Color(0xFFF4EDDD);
const _amber = Color(0xFFE9A55B);

Future<ui.Image> _asset(String path) async {
  final bytes = await rootBundle.load(path);
  final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}

Future<Uint8List> forsaPicture(Forsa forsa) =>
    _picture(forsa.title, forsa.text, forsa.reference);

/// The card of a reminder, with who said it.
Future<Uint8List> passagePicture(Passage p) =>
    _picture(p.title, p.text, p.ref, who: p.who);

/// Words drawn as a picture to send: 1080 wide, as tall as needed, signed with
/// the app's mark and name.
Future<Uint8List> _picture(
  String title,
  String words,
  String reference, {
  String who = '',
}) async {
  const width = 1080.0, side = 90.0;
  TextPainter lay(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.rtl,
    textAlign: TextAlign.center,
  )..layout(minWidth: width - 2 * side, maxWidth: width - 2 * side);
  final parts = [
    (
      lay(
        title,
        const TextStyle(
          fontFamily: kUiFont,
          fontSize: 54,
          fontWeight: FontWeight.w700,
          color: _amber,
        ),
      ),
      50.0,
    ),
    if (who.isNotEmpty)
      (
        lay(
          '$who:',
          const TextStyle(fontFamily: kUiFont, fontSize: 36, color: _sand),
        ),
        10.0,
      ),
    (
      lay(
        '«$words»',
        TextStyle(
          fontFamily: kReadFont,
          // A long narration gets smaller letters, not a very tall picture.
          fontSize: words.length > 250 ? 46 : 62,
          height: 2,
          color: _sand,
        ),
      ),
      40.0,
    ),
    (
      lay(
        reference,
        const TextStyle(fontFamily: kUiFont, fontSize: 34, color: _sand),
      ),
      90.0,
    ),
  ];
  final icon = await _asset('assets/brand/icon.png');
  final name = await _asset('assets/brand/word_light.png');
  const iconSide = 130.0, nameHeight = 84.0, between = 28.0;
  final body = parts.fold(0.0, (h, p) => h + p.$1.height + p.$2) + iconSide;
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
  // The signature: the name, and the app's icon to its right.
  final nameWidth = nameHeight * name.width / name.height;
  final left = (width - nameWidth - between - iconSide) / 2;
  void draw(ui.Image image, Rect to) => canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    to,
    Paint()..filterQuality = FilterQuality.high,
  );
  draw(
    name,
    Rect.fromLTWH(left, y + (iconSide - nameHeight) / 2, nameWidth, nameHeight),
  );
  draw(icon, Rect.fromLTWH(left + nameWidth + between, y, iconSide, iconSide));
  icon.dispose();
  name.dispose();
  final image = await recorder.endRecording().toImage(
    width.toInt(),
    height.toInt(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
