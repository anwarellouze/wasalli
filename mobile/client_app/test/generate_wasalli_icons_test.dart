import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String _joinPath(String root, List<String> segments) =>
    [root, ...segments].join(Platform.pathSeparator);

void _drawWasalliLogo(Canvas canvas, double width, double height) {
  const logoWidth = 40.0;
  const logoHeight = 46.0;
  final scale = width / logoWidth < height / logoHeight
      ? width / logoWidth
      : height / logoHeight;
  canvas
    ..save()
    ..translate(
      (width - logoWidth * scale) / 2,
      (height - logoHeight * scale) / 2,
    )
    ..scale(scale);

  final marker = Path()
    ..moveTo(4, 44)
    ..lineTo(4, 19)
    ..cubicTo(4, 9.6, 11.2, 2, 20, 2)
    ..cubicTo(28.8, 2, 36, 9.6, 36, 19)
    ..lineTo(36, 44)
    ..close();
  canvas.drawPath(
    marker,
    Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF1B45B8),
  );

  final opening = Path()
    ..moveTo(10, 44)
    ..lineTo(10, 20)
    ..cubicTo(10, 13.6, 14.5, 8.6, 20, 8.6)
    ..cubicTo(25.5, 8.6, 30, 13.6, 30, 20)
    ..lineTo(30, 44)
    ..close();
  canvas.drawPath(
    opening,
    Paint()
      ..isAntiAlias = true
      ..color = Colors.white,
  );

  canvas.drawCircle(
    const Offset(25.5, 30),
    1.6,
    Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF1B45B8),
  );

  final motif = Path()
    ..moveTo(13, 24)
    ..lineTo(22, 24)
    ..moveTo(22, 24)
    ..lineTo(22, 30.5)
    ..cubicTo(22, 32.5, 20.6, 34, 18.6, 34)
    ..lineTo(16, 34);
  canvas.drawPath(
    motif,
    Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF1B45B8)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke,
  );
  canvas.restore();
}

void main() {
  testWidgets('Generate Wasalli launcher icons', (tester) async {
    await tester.runAsync(() async {
      final repository = Directory.current.parent.parent;
      final appRoots = [
        Directory(
          _joinPath(repository.path, ['mobile', 'client_app']),
        ),
        Directory(
          _joinPath(repository.path, ['mobile', 'driver_app']),
        ),
      ];
      var generatedCount = 0;

      for (final appRoot in appRoots) {
        expect(appRoot.existsSync(), isTrue);
        var appGenerated = 0;
        final androidResources = Directory(
          _joinPath(appRoot.path, ['android', 'app', 'src', 'main', 'res']),
        );
        expect(androidResources.existsSync(), isTrue);

        for (final density in androidResources.listSync(followLinks: false)) {
          if (density is! Directory ||
              !density.path.split(Platform.pathSeparator).last.startsWith(
                    'mipmap-',
                  )) {
            continue;
          }
          final icon = File(_joinPath(density.path, ['ic_launcher.png']));
          if (!icon.existsSync()) {
            continue;
          }

          final original = await icon.readAsBytes();
          final header = ByteData.sublistView(original);
          final width = header.getUint32(16);
          final height = header.getUint32(20);
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(
            recorder,
            Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          );
          canvas.drawColor(Colors.white, BlendMode.src);
          _drawWasalliLogo(canvas, width.toDouble(), height.toDouble());

          final image = await recorder.endRecording().toImage(width, height);
          try {
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            expect(png, isNotNull, reason: icon.path);
            await icon.writeAsBytes(
              png!.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
              flush: true,
            );
          } finally {
            image.dispose();
          }
          appGenerated++;
        }

        expect(appGenerated, greaterThan(0), reason: appRoot.path);
        generatedCount += appGenerated;
      }

      expect(generatedCount, greaterThan(0));
    });
  });
}
