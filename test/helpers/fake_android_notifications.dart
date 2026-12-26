import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Android side of flutter_local_notifications and of the app's own
/// alarm plugin, kept in memory: what is waiting, what was cancelled, and
/// what the user allows.
class FakeAndroidNotifications {
  FakeAndroidNotifications() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_notifications, _handle);
    messenger.setMockMethodCallHandler(_alarms, (call) async {
      final arguments = call.arguments;
      if (call.method == 'setFajrWake') {
        final alarm = (arguments as Map)['alarm'];
        if (alarm == null) {
          fajrWakes.remove(arguments['day']);
        } else {
          fajrWakes[arguments['day'] as String] = alarm as Map;
        }
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(_notifications, null);
      messenger.setMockMethodCallHandler(_alarms, null);
    });
  }

  static const _notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  static const _alarms = MethodChannel('sakina/alarms');

  /// Scheduled and not yet shown, by id.
  final Map<int, Map<Object?, Object?>> pending = {};
  final List<int> cancelled = [];

  /// Wake alarms by day.
  final Map<String, Map<Object?, Object?>> fajrWakes = {};
  bool exactAllowed = true;
  bool enabled = true;

  Future<Object?> _handle(MethodCall call) async {
    switch (call.method) {
      case 'zonedSchedule':
        final arguments = call.arguments as Map<Object?, Object?>;
        pending[arguments['id']! as int] = arguments;
      case 'cancel':
        final id = (call.arguments as Map)['id'] as int;
        pending.remove(id);
        cancelled.add(id);
      case 'pendingNotificationRequests':
        return [
          for (final MapEntry(:key, :value) in pending.entries)
            {
              'id': key,
              'title': value['title'],
              'body': value['body'],
              'payload': value['payload'],
            },
        ];
      case 'canScheduleExactNotifications':
        return exactAllowed;
      case 'areNotificationsEnabled':
        return enabled;
      case 'initialize':
        return true;
    }
    return null;
  }
}
