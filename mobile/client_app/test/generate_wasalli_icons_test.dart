import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Generate Wasalli launcher icons', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Icon(Icons.delivery_dining_rounded)),
    );
    await tester.pumpAndSettle();

    final repository = Directory.current.parent.parent;
    final appRoots = [
      Directory('${repository.path}\\mobile\\client_app'),
      Directory('${repository.path}\\mobile\\driver_app'),
    ];
    var generatedCount = 0;

    for (final appRoot in appRoots) {
      expect(appRoot.existsSync(), isTrue);
      var appGenerated = 0;

      await for (final entity in appRoot.list(recursive: true)) {
        if (entity is! File || !entity.path.toLowerCase().endsWith('.png')) {
          continue;
        }

        final relativePath = entity.path
            .substring(appRoot.path.length + 1)
            .replaceAll('\\', '/');
        final isAndroidIcon =
            relativePath.startsWith('android/app/src/main/res/mipmap-') &&
                relativePath.endsWith('/ic_launcher.png');
        final isAppleIcon =
            relativePath.contains('/Assets.xcassets/AppIcon.appiconset/');
        final isWebIcon = relativePath == 'web/favicon.png' ||
            (relativePath.startsWith('web/icons/') &&
                relativePath.endsWith('.png'));

        if (!isAndroidIcon && !isAppleIcon && !isWebIcon) {
          continue;
        }

        final original = await entity.readAsBytes();
        final header = ByteData.sublistView(original);
        final width = header.getUint32(16);
        final height = header.getUint32(20);
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(
          recorder,
          Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        );
        canvas.drawColor(const Color(0xFF2A55D4), BlendMode.src);

        final icon = Icons.delivery_dining_rounded;
        final textPainter = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
              color: Colors.white,
              fontFamily: icon.fontFamily,
              package: icon.fontPackage,
              fontSize: width * 0.62,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(
          canvas,
          Offset(
            (width - textPainter.width) / 2,
            (height - textPainter.height) / 2,
          ),
        );

        final image = await recorder.endRecording().toImage(width, height);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await entity.writeAsBytes(
          png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
          flush: true,
        );
        image.dispose();
        appGenerated++;
      }

      expect(appGenerated, greaterThan(0), reason: appRoot.path);
      generatedCount += appGenerated;
      // ignore: avoid_print
      print('Generated $appGenerated icons for ${appRoot.path}');
    }

    expect(generatedCount, greaterThan(0));
  });
}
