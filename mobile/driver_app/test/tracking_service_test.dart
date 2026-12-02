import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wasalli_driver/services/tracking_service.dart';

void main() {
  test(
    'web skips native foreground tracking APIs',
    () async {
      TrackingService.init();
      expect(await TrackingService.start(orderId: 1, token: 'test-token'),
          isFalse);
      await TrackingService.stop();
    },
    skip: !kIsWeb,
  );
}
