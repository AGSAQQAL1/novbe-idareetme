import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../core/az_dates.dart';
import '../models/models.dart';

/// Handles audible, high-importance OS-level notifications that display even
/// when the app is backgrounded or the screen is locked.
/// Messages and shift/room alerts use separate channels so each stays in its own section.
class LocalNotificationService {
  LocalNotificationService._();
  static final LocalNotificationService instance = LocalNotificationService._();

  static const String _reminderChannelId = 'novbe_reminders_channel';
  static const String _alertChannelId = 'novbe_alerts_channel';
  static const String _messageChannelId = 'novbe_messages_channel';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized || kIsWeb) return;
    try {
      tz.initializeTimeZones();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(settings: initSettings);

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestNotificationsPermission();
        try {
          await androidPlugin.requestExactAlarmsPermission();
        } catch (_) {}
      }
      _initialized = true;
    } catch (e) {
      debugPrint('LocalNotificationService init skipped: $e');
    }
  }

  NotificationDetails _details({
    required String channelId,
    required String channelName,
    required String channelDescription,
  }) {
    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.reminder,
      styleInformation: const BigTextStyleInformation(''),
    );
    return NotificationDetails(android: androidDetails);
  }

  Future<void> showAlert({
    required int id,
    required String title,
    required String body,
    bool isReminder = false,
  }) async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.show(
        id: id & 0x7FFFFFFF,
        title: title,
        body: body,
        notificationDetails: _details(
          channelId: isReminder ? _reminderChannelId : _alertChannelId,
          channelName: isReminder ? 'Növbə xatırlatmaları' : 'Bildirişlər',
          channelDescription: isReminder
              ? 'Növbədən əvvəl səsli və vizual xatırlatmalar'
              : 'Otaq, cədvəl və əvəzetmə bildirişləri',
        ),
      );
    } catch (e) {
      debugPrint('showAlert failed: $e');
    }
  }

  Future<void> showMessage({
    required int id,
    required String senderName,
    required String text,
  }) async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.show(
        id: (id + 100000) & 0x7FFFFFFF,
        title: 'Yeni mesaj: $senderName',
        body: text,
        notificationDetails: _details(
          channelId: _messageChannelId,
          channelName: 'Şəxsi mesajlar',
          channelDescription: 'Birbaşa şəxsi mesaj bildirişləri',
        ),
      );
    } catch (e) {
      debugPrint('showMessage failed: $e');
    }
  }

  /// Schedules exact audible lock-screen notifications for all upcoming shifts
  /// belonging to [userId] in rooms with `reminderEnabled == true`.
  Future<void> syncScheduledShiftReminders({
    required String userId,
    required List<Room> rooms,
    required List<ShiftAssignment> assignments,
  }) async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.cancelAllPendingNotifications();
      final roomMap = {for (final r in rooms) r.id: r};
      final now = DateTime.now();

      for (final a in assignments) {
        if (a.userId != userId || !a.isPublished) continue;
        final room = roomMap[a.roomId];
        if (room == null || !room.reminderEnabled) continue;

        final parts = a.startTime.split(':');
        final hh = int.tryParse(parts.isNotEmpty ? parts[0] : '9') ?? 9;
        final mm = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
        final shiftStart = DateTime(a.year, a.month, a.day, hh, mm);
        if (shiftStart.isBefore(now)) continue;

        final trigger = room.reminderExactAt ??
            shiftStart.subtract(Duration(hours: room.reminderHoursBefore));
        if (!trigger.isAfter(now)) continue;

        final scheduledTz = tz.TZDateTime.from(trigger, tz.local);
        final notifId = a.id.hashCode & 0x3FFFFFFF;
        final dateStr = AzDates.fullNumeric(a.date);

        try {
          await _plugin.zonedSchedule(
            id: notifId,
            title: 'Növbə xatırlatması: ${room.name}',
            body:
                '$dateStr • ${a.shiftKind.label} (${a.startTime}-${a.endTime}) növbəniz yaxınlaşır. Tətbiqdə cavab verin.',
            scheduledDate: scheduledTz,
            notificationDetails: _details(
              channelId: _reminderChannelId,
              channelName: 'Növbə xatırlatmaları',
              channelDescription:
                  'Növbədən əvvəl səsli və vizual xatırlatmalar',
            ),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          );
        } catch (_) {
          // Fallback if exact alarm permission is denied on newer Android
          await _plugin.zonedSchedule(
            id: notifId,
            title: 'Növbə xatırlatması: ${room.name}',
            body:
                '$dateStr • ${a.shiftKind.label} (${a.startTime}-${a.endTime}) növbəniz yaxınlaşır.',
            scheduledDate: scheduledTz,
            notificationDetails: _details(
              channelId: _reminderChannelId,
              channelName: 'Növbə xatırlatmaları',
              channelDescription:
                  'Növbədən əvvəl səsli və vizual xatırlatmalar',
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      }
    } catch (e) {
      debugPrint('syncScheduledShiftReminders error: $e');
    }
  }
}
