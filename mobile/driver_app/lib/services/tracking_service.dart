import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:geolocator/geolocator.dart';
import 'package:wasalli_core/wasalli_core.dart';

const _kBaseUrl = 'wasalli.baseUrl';
const _kToken = 'wasalli.token';
const _kOrderId = 'wasalli.orderId';
const _intervalMs = 8000;

/// Point d'entrée du service de premier plan (exécuté dans un isolate séparé).
@pragma('vm:entry-point')
void startTrackingCallback() {
  FlutterForegroundTask.setTaskHandler(_LocationTaskHandler());
}

/// Envoie la position du livreur au backend toutes les ~8 s tant qu'une livraison est en cours.
class _LocationTaskHandler extends TaskHandler {
  WasalliApi? _api;
  int? _orderId;
  int _failures = 0;
  bool _busy = false;

  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    final baseUrl = await FlutterForegroundTask.getData<String>(key: _kBaseUrl);
    final token = await FlutterForegroundTask.getData<String>(key: _kToken);
    _orderId = await FlutterForegroundTask.getData<int>(key: _kOrderId);
    if (baseUrl != null && token != null) {
      _api = WasalliApi(baseUrl: baseUrl, tokenProvider: () => token, onUnauthorized: () {});
    }
  }

  @override
  void onRepeatEvent(DateTime timestamp) {
    _tick();
  }

  Future<void> _tick() async {
    final api = _api;
    final orderId = _orderId;
    if (api == null || orderId == null || _busy) return;
    _busy = true;
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
      );
      await api.postLocation(orderId, p.latitude, p.longitude);
      _failures = 0;
    } catch (_) {
      _failures++;
      // La livraison n'existe plus ou n'est plus active : on arrête de suivre.
      if (_failures >= 5) await FlutterForegroundTask.stopService();
    } finally {
      _busy = false;
    }
  }

  @override
  Future<void> onDestroy(DateTime timestamp) async {}
}

/// Pilotage du partage de position depuis l'interface.
class TrackingService {
  TrackingService._();
  static int? _currentOrder;
  static bool get isSupported => !kIsWeb;

  static void init() {
    if (!isSupported) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'wasalli_tracking',
        channelName: 'Livraison en cours',
        channelDescription: 'Partage de votre position avec le client pendant une livraison.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false, playSound: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(_intervalMs),
        autoRunOnBoot: false,
        allowWakeLock: true,
        allowWifiLock: false,
      ),
    );
  }

  /// Demande les permissions (position, notification) puis démarre le suivi. Renvoie false si refusé.
  static Future<bool> start({required int orderId, required String token}) async {
    if (!isSupported) {
      return false;
    }
    if (_currentOrder == orderId &&
        await FlutterForegroundTask.isRunningService) {
      return true;
    }

    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return false;
    }

    final notif = await FlutterForegroundTask.checkNotificationPermission();
    if (notif != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }

    await FlutterForegroundTask.saveData(key: _kBaseUrl, value: AppConfig.apiBaseUrl);
    await FlutterForegroundTask.saveData(key: _kToken, value: token);
    await FlutterForegroundTask.saveData(key: _kOrderId, value: orderId);

    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.restartService();
    } else {
      await FlutterForegroundTask.startService(
        serviceId: 4101,
        notificationTitle: 'Livraison en cours',
        notificationText: 'Votre position est partagée avec le client.',
        callback: startTrackingCallback,
      );
    }
    _currentOrder = orderId;
    return true;
  }

  static Future<void> stop() async {
    _currentOrder = null;
    if (!isSupported) {
      return;
    }
    try {
      if (await FlutterForegroundTask.isRunningService) {
        await FlutterForegroundTask.stopService();
      }
    } catch (_) {}
  }
}
