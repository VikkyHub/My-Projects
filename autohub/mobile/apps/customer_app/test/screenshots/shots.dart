// Screenshot harness helpers: render the real app offscreen with real fonts and live API data.
// Used for store listings and design review — see customer_screens_test.dart.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const rootKey = ValueKey('screenshot-root');
final apiUrl = Platform.environment['SCREENSHOT_API'];
final outDir = Platform.environment['SCREENSHOT_OUT'] ?? 'build/screenshots';

/// Flutter tests render text with a box font by default; load the real ones so shots look like the device.
Future<void> loadFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '/opt/sdk/flutter';
  final material = '$flutterRoot/bin/cache/artifacts/material_fonts';
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      if (File(f).existsSync()) loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  const deva = [
    '/usr/share/fonts/truetype/noto/NotoSansDevanagari-Regular.ttf',
    '/usr/share/fonts/truetype/noto/NotoSansDevanagari-Bold.ttf',
  ];
  await family('Roboto', [for (final w in ['Regular', 'Medium', 'Bold', 'Light']) '$material/Roboto-$w.ttf']);
  await family('NotoSansDevanagari', deva); // the theme's fontFamilyFallback for Hindi / Marathi
  await family('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
}

void phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340); // 360×780 dp @3x — a typical budget Android phone
  tester.view.devicePixelRatio = 3;
}

/// Lets real network I/O (API + images) complete between frames.
Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> shot(WidgetTester tester, String name) async {
  await settle(tester);
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(rootKey));
    final image = await boundary.toImage(pixelRatio: tester.view.devicePixelRatio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(outDir).createSync(recursive: true);
    File('$outDir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
