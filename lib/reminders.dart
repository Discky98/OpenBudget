import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

DateTime nextMonth(DateTime first, int offset) {
  final last = DateTime(first.year, first.month + offset + 1, 0);
  return DateTime(last.year, last.month, first.day.clamp(1, last.day));
}

String dueLabel(DateTime due) {
  final now = DateTime.now();
  final days = DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  if (days < 0) return 'Overdue';
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  return 'Due in $days days';
}

class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<bool?>? _setup;
  static Future<bool> schedule(int id, DateTime? due, {int lead = 2}) async {
    try {
      _setup ??= _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      await _setup;
      await _plugin.cancel(id);
      if (due == null) return true;
      final now = DateTime.now();
      var when = DateTime(due.year, due.month, due.day - lead, 9);
      if (!when.isAfter(now)) when = now.add(const Duration(minutes: 1));
      if (!when.isBefore(DateTime(due.year, due.month, due.day + 1))) {
        return true;
      }
      final allowed =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true);
      if (allowed != true) return false;
      await _plugin.zonedSchedule(
        id,
        'OpenBudget reminder',
        'Check your upcoming payments in OpenBudget.',
        tz.TZDateTime.from(when, tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'payments',
            'Payment reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
