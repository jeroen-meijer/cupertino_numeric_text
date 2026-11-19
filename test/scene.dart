import 'dart:io';

import 'package:cupertino_numeric_text/cupertino_numeric_text.dart';
import 'package:cupertino_numeric_text/src/render_numeric_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Black text in the test font, where every glyph is a box of one em.
const plainStyle = TextStyle(fontSize: 20, color: Color(0xFF000000));

/// Black text in `test/fixtures/fonts/context_test.ttf`: 12 px per glyph, each digit a box of its
/// own height, and a colon that sits higher between two digits.
const contextStyle = TextStyle(
  fontFamily: 'ContextTest',
  fontSize: 20,
  color: Color(0xFF000000),
);

/// Loads the font of [contextStyle].
Future<void> loadContextFont() async {
  final bytes = File('test/fixtures/fonts/context_test.ttf').readAsBytesSync();
  await (FontLoader('ContextTest')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

final GlobalKey _boundary = GlobalKey();

/// [text] centered on white, in a scene that [capture] can take pictures of.
Widget scene(
  Widget text, {
  bool disableAnimations = false,
  TextDirection textDirection = .ltr,
  TextScaler textScaler = .noScaling,
}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations, textScaler: textScaler),
    child: Directionality(
      textDirection: textDirection,
      child: RepaintBoundary(
        key: _boundary,
        child: ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Center(child: text),
        ),
      ),
    ),
  );
}

/// The picture of the current [scene].
Future<Frame> capture(WidgetTester tester) async {
  final boundary = _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    final frame = Frame(bytes!.buffer.asUint8List(), image.width);
    image.dispose();
    return frame;
  }))!;
}

/// The RGBA pixels of one picture, one logical pixel each. Frames with the same pixels are equal.
@immutable
final class Frame {
  const new(this.pixels, this.width);

  final Uint8List pixels;
  final int width;

  @override
  bool operator ==(Object other) => other is Frame && listEquals(other.pixels, pixels);

  @override
  int get hashCode => Object.hashAll(pixels);

  /// The pixels inside [rect], row by row.
  List<int> region(Rect rect) {
    final left = rect.left.floor();
    final right = rect.right.ceil();
    return [
      for (var y = rect.top.floor(); y < rect.bottom.ceil(); y++)
        ...pixels.sublist((y * width + left) * 4, (y * width + right) * 4),
    ];
  }
}

/// The render object of the only [CupertinoNumericText].
RenderNumericText renderOf(WidgetTester tester) =>
    tester.renderObject(find.byType(CupertinoNumericText));

/// Where the only [CupertinoNumericText] is in the scene.
Rect textRect(WidgetTester tester) => tester.getRect(find.byType(CupertinoNumericText));
