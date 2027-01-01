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
  /// belonging to [userId], honoring BOTH:
  /// 1) Room owner's multiple `reminderRules` (or legacy single offset), AND
  /// 2) The participant's own personal `personalShiftAlarms` (`'all'` or `roomId`).
  Future<void> syncScheduledShiftReminders({
    required String userId,
    required List<Room> rooms,
    required List<ShiftAssignment> assignments,
    AppUser? currentUser,
  }) async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.cancelAllPendingNotifications();
      final roomMap = {for (final r in rooms) r.id: r};
      final now = DateTime.now();

      for (final a in assignments) {
        if (a.userId != userId || !a.isPublished) continue;
        final room = roomMap[a.roomId];
        if (room == null) continue;

        final parts = a.startTime.split(':');
        final hh = int.tryParse(parts.isNotEmpty ? parts[0] : '9') ?? 9;
        final mm = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
        final shiftStart = DateTime(a.year, a.month, a.day, hh, mm);
        if (shiftStart.isBefore(now)) continue;

        final dateStr = AzDates.fullNumeric(a.date);

        // 1) Room owner reminder rules
        final rules = room.reminderRules.isNotEmpty
            ? room.reminderRules
            : (room.reminderEnabled
                ? [
                    RoomReminderRule(
                      id: 'legacy',
                      daysBefore: 0,
                      hoursBefore: room.reminderHoursBefore,
                      exactAt: room.reminderExactAt,
                    ),
                  ]
                : <RoomReminderRule>[]);

        for (final rule in rules) {
          final trigger = rule.exactAt ??
              shiftStart.subtract(Duration(hours: rule.totalHoursBefore));
          if (!trigger.isAfter(now)) continue;
          final notifId = '${a.id}_r_${rule.id}'.hashCode & 0x3FFFFFFF;
          await _scheduleOne(
            id: notifId,
            title: 'Növbə xatırlatması: ${room.name}',
            body:
                '$dateStr • ${a.shiftKind.label} (${a.startTime}-${a.endTime}) növbəniz yaxınlaşır. Tətbiqdə cavab verin.',
            when: trigger,
          );
        }

        // 2) Participant's MULTIPLE independent personal alarms (for 'all' or specific roomId)
        if (currentUser != null && currentUser.personalAlarmsEnabled) {
          for (final alarm in currentUser.personalAlarms) {
            if (!alarm.enabled) continue;
            if (alarm.scopeKey != 'all' && alarm.scopeKey != room.id) continue;
            final trigger = shiftStart.subtract(
              Duration(hours: alarm.totalHoursBefore),
            );
            if (!trigger.isAfter(now)) continue;
            final notifId = '${a.id}_pa_${alarm.id}'.hashCode & 0x3FFFFFFF;
            final alarmLabel =
                alarm.label.isNotEmpty ? ' (${alarm.label})' : '';
            await _scheduleOne(
              id: notifId,
              title: 'Şəxsi alarm$alarmLabel: ${room.name}',
              body:
                  '$dateStr • ${a.shiftKind.label} (${a.startTime}-${a.endTime}) növbənizə ${alarm.displayOffset}.',
              when: trigger,
            );
          }
        }
      }
    } catch (e) {
      debugPrint('syncScheduledShiftReminders error: $e');
    }
  }

  Future<void> _scheduleOne({
    required int id,
    required String title,
    required String body,
    required DateTime when,
  }) async {
    final scheduledTz = tz.TZDateTime.from(when, tz.local);
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledTz,
        notificationDetails: _details(
          channelId: _reminderChannelId,
          channelName: 'Növbə xatırlatmaları',
          channelDescription: 'Növbədən əvvəl səsli və vizual xatırlatmalar',
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledTz,
        notificationDetails: _details(
          channelId: _reminderChannelId,
          channelName: 'Növbə xatırlatmaları',
          channelDescription: 'Növbədən əvvəl səsli və vizual xatırlatmalar',
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
