import 'package:flutter_test/flutter_test.dart';
import 'package:novbe_idareetme/core/i18n.dart';
import 'package:novbe_idareetme/core/security.dart';
import 'package:novbe_idareetme/models/models.dart';
import 'package:novbe_idareetme/services/scheduler.dart';

void main() {
  group('Security & Admin gating', () {
    test('salted SHA-256 hash verifies correctly and rejects wrong password', () {
      final hash = SecurityHelper.hashPassword('Sifre123!', rounds: 500);
      expect(hash, isNot(contains('Sifre123!')));
      expect(SecurityHelper.verifyPassword('Sifre123!', hash), isTrue);
      expect(SecurityHelper.verifyPassword('WrongPass', hash), isFalse);
    });

    test('only exact configured email receives Head Admin flag', () {
      expect(SecurityHelper.isAdminEmail('rufetmensimli196@gmail.com'), isTrue);
      expect(SecurityHelper.isAdminEmail(' RUFETMENSIMLI196@GMAIL.COM '), isTrue);
      expect(SecurityHelper.isAdminEmail('other@gmail.com'), isFalse);
    });
  });

  group('i18n & SubAdminPermissions', () {
    test('returns localized titles for az, en, and ru', () {
      expect(AppStrings.tr('az', 'nav_home'), 'Əsas Səhifə');
      expect(AppStrings.tr('en', 'nav_home'), 'Home');
      expect(AppStrings.tr('ru', 'nav_home'), 'Главная');
    });

    test('SubAdminPermissions tracks customizable flags accurately', () {
      const empty = SubAdminPermissions();
      expect(empty.hasAny, isFalse);
      final custom = empty.copyWith(manageDepartments: true, manageAvatars: true);
      expect(custom.hasAny, isTrue);
      expect(custom.manageRooms, isFalse);
      final roundtrip = SubAdminPermissions.fromJson(custom.toJson());
      expect(roundtrip.manageDepartments, isTrue);
      expect(roundtrip.manageAvatars, isTrue);
      expect(roundtrip.blockUsers, isFalse);
    });
  });

  group('FairScheduler v2 Priority Rules', () {
    test('uses historical special day balance as 2nd priority and enforces strict rest interval', () {
      final room = Room(
        id: 'r1',
        name: 'Təcili Yardım',
        shiftKind: ShiftKind.day,
        cityDistrict: 'Bakı',
        hospitalName: 'Mərkəzi Klinika',
        category: 'Təcili Yardım',
        rolePosition: 'Həkim',
        note: '',
        roomType: RoomType.publicRoom,
        ownerId: 'u1',
        memberIds: ['u1', 'u2'],
        createdAt: DateTime(2026, 12, 1),
      );
      final config = MonthlyScheduleConfig(
        roomId: 'r1',
        year: 2027,
        month: 1,
        noSpecialDays: false,
        specialDays: const [1], // single special day: u1 has 2 historical, u2 has 0 -> u2 MUST get it!
        minRestDays: 1,
      );
      final historical = [
        ShiftAssignment(
          id: 'h1',
          roomId: 'r1',
          year: 2026,
          month: 11,
          day: 9,
          userId: 'u1',
          shiftKind: ShiftKind.day,
          startTime: '09:00',
          endTime: '18:00',
          isSpecialDay: true,
          isPublished: true,
        ),
        ShiftAssignment(
          id: 'h2',
          roomId: 'r1',
          year: 2026,
          month: 12,
          day: 31,
          userId: 'u1',
          shiftKind: ShiftKind.day,
          startTime: '09:00',
          endTime: '18:00',
          isSpecialDay: true,
          isPublished: true,
        ),
      ];

      final res = FairScheduler.generate(
        room: room,
        config: config,
        availabilities: const [],
        allExistingAssignments: historical,
      );

      final jan1 = res.assignments.firstWhere((a) => a.day == 1);
      expect(jan1.userId, 'u2');

      // Check strict rest interval: NO consecutive assigned days for the same user!
      final sorted = res.assignments.where((a) => a.userId != null).toList()
        ..sort((a, b) => a.day.compareTo(b.day));
      for (var i = 1; i < sorted.length; i++) {
        if (sorted[i].day == sorted[i - 1].day + 1) {
          expect(sorted[i].userId, isNot(equals(sorted[i - 1].userId)));
        }
      }

      // Check separate Saturday & Sunday statistics exist and sum to total
      for (final st in res.stats) {
        expect(st.weekday + st.saturday + st.sunday, st.total);
      }
    });

    test('flags empty days when all members unavailable', () {
      final room = Room(
        id: 'r2',
        name: 'Terapiya',
        shiftKind: ShiftKind.night,
        cityDistrict: 'Bakı',
        hospitalName: 'Klinika',
        category: 'Terapiya',
        rolePosition: 'Həkim',
        note: '',
        roomType: RoomType.publicRoom,
        ownerId: 'u1',
        memberIds: ['u1', 'u2'],
        createdAt: DateTime(2026, 12, 1),
      );
      final res = FairScheduler.generate(
        room: room,
        config: const MonthlyScheduleConfig(
          roomId: 'r2',
          year: 2027,
          month: 1,
          minRestDays: 1,
        ),
        availabilities: const [
          MemberAvailability(
            roomId: 'r2',
            userId: 'u1',
            year: 2027,
            month: 1,
            dayStatuses: {10: false},
            maxShifts: 20,
          ),
          MemberAvailability(
            roomId: 'r2',
            userId: 'u2',
            year: 2027,
            month: 1,
            dayStatuses: {10: false},
            maxShifts: 20,
          ),
        ],
        allExistingAssignments: const [],
      );
      expect(res.emptyDays, contains(10));
    });
  });

  group('v4 Models & Serialization', () {
    test('MemberAvailability persists isConfirmed and confirmedAt', () {
      final now = DateTime(2026, 12, 31, 18, 0);
      final av = MemberAvailability(
        roomId: 'r1',
        userId: 'u1',
        year: 2027,
        month: 1,
        dayStatuses: const {1: true, 2: false},
        maxShifts: 8,
        isConfirmed: true,
        confirmedAt: now,
      );
      final rt = MemberAvailability.fromJson(av.toJson());
      expect(rt.isConfirmed, isTrue);
      expect(rt.confirmedAt?.toIso8601String(), now.toIso8601String());
      final withdrawn = rt.copyWith(isConfirmed: false, clearConfirmedAt: true);
      expect(withdrawn.isConfirmed, isFalse);
      expect(withdrawn.confirmedAt, isNull);
    });

    test('Announcement serializes staff-search fields accurately', () {
      final ann = Announcement(
        id: 'ann_s1',
        roomId: 'r1',
        authorId: 'u1',
        title: 'İşçi axtarışı: Həkim (Gecə)',
        body: 'Təcili növbətçi lazımdır',
        isStaffSearch: true,
        staffRole: 'Həkim',
        staffShiftKind: ShiftKind.night,
        staffNeededGenerally: false,
        staffDays: const [5, 12, 19],
        targetYear: 2027,
        targetMonth: 1,
        createdAt: DateTime(2026, 12, 31),
      );
      final rt = Announcement.fromJson(ann.toJson());
      expect(rt.isStaffSearch, isTrue);
      expect(rt.staffRole, 'Həkim');
      expect(rt.staffShiftKind, ShiftKind.night);
      expect(rt.staffNeededGenerally, isFalse);
      expect(rt.staffDays, [5, 12, 19]);
    });

    test('Room colorValue and gallery Base64 fields round-trip', () {
      final av = const MedicalAvatar(
        id: 'av_custom',
        label: 'Xüsusi',
        iconKey: 'doctor',
        colorValue: 0xFF0D9488,
        bgValue: 0xFFE6F7F5,
        imageBase64: 'YWJjZA==',
      );
      expect(MedicalAvatar.fromJson(av.toJson()).imageBase64, 'YWJjZA==');

      final room = Room(
        id: 'r_col',
        name: 'Kardiologiya',
        shiftKind: ShiftKind.day,
        cityDistrict: 'Bakı',
        hospitalName: 'Klinika',
        category: 'Kardiologiya',
        rolePosition: 'Həkim',
        note: '',
        roomType: RoomType.publicRoom,
        ownerId: 'u1',
        memberIds: ['u1'],
        roomImageBase64: 'cm9vbQ==',
        colorValue: 0xFF7C3AED,
        createdAt: DateTime(2026, 12, 31),
      );
      final roomRt = Room.fromJson(room.toJson());
      expect(roomRt.colorValue, 0xFF7C3AED);
      expect(roomRt.roomImageBase64, 'cm9vbQ==');
    });
  });

  group('v5 Models & Features', () {
    test('DirectMessage deliveryStatus transitions sent -> delivered -> read', () {
      final now = DateTime(2026, 12, 31, 20, 0);
      final sent = DirectMessage(
        id: 'm1',
        fromUserId: 'u1',
        toUserId: 'u2',
        body: 'Salam',
        createdAt: now,
      );
      expect(sent.deliveryStatus, 'sent');

      final delivered = sent.copyWith(deliveredAt: now);
      expect(delivered.deliveryStatus, 'delivered');
      expect(DirectMessage.fromJson(delivered.toJson()).deliveryStatus, 'delivered');

      final read = delivered.copyWith(isRead: true, readAt: now);
      expect(read.deliveryStatus, 'read');
      expect(DirectMessage.fromJson(read.toJson()).deliveryStatus, 'read');
    });

    test('Room persists reminder settings and ShiftReminderRecord round-trips', () {
      final exact = DateTime(2027, 1, 5, 16, 0);
      final room = Room(
        id: 'r_rem',
        name: 'Təcili Yardım',
        shiftKind: ShiftKind.night,
        cityDistrict: 'Bakı',
        hospitalName: '',
        category: 'Təcili Yardım',
        rolePosition: '',
        note: '',
        roomType: RoomType.publicRoom,
        ownerId: 'u1',
        memberIds: ['u1', 'u2'],
        reminderEnabled: true,
        reminderHoursBefore: 6,
        reminderExactAt: exact,
        createdAt: DateTime(2026, 12, 31),
      );
      final roomRt = Room.fromJson(room.toJson());
      expect(roomRt.reminderEnabled, isTrue);
      expect(roomRt.reminderHoursBefore, 6);
      expect(roomRt.reminderExactAt?.toIso8601String(), exact.toIso8601String());

      final rec = ShiftReminderRecord(
        id: 'sr_1',
        roomId: 'r_rem',
        assignmentId: 'a1',
        year: 2027,
        month: 1,
        day: 5,
        shiftLabel: 'Gecə (18:00 - 09:00)',
        originalUserId: 'u1',
        kind: 'replacement',
        status: 'replaced',
        sharedWithOthers: true,
        acceptedByUserId: 'u2',
        responses: const {'u1': 'cant_come', 'u2': 'coming'},
        responseTimes: const {'u2': '2027-01-04T12:00:00.000Z'},
        createdAt: DateTime(2027, 1, 4),
      );
      final recRt = ShiftReminderRecord.fromJson(rec.toJson());
      expect(recRt.status, 'replaced');
      expect(recRt.acceptedByUserId, 'u2');
      expect(recRt.responses['u1'], 'cant_come');
      expect(recRt.responses['u2'], 'coming');
      expect(recRt.sharedWithOthers, isTrue);
    });
  });

  group('v6 Models & Features', () {
    test('AppUser persists personal roomColorOverrides and personalShiftAlarms', () {
      final u = AppUser(
        id: 'u_v6',
        firstName: 'Rüfət',
        lastName: 'Mənsimli',
        username: 'rufet',
        email: 'rufet@example.com',
        emailVerified: true,
        phone: '',
        specialty: 'Həkim',
        facility: '',
        passwordHash: 'h',
        roomColorOverrides: const {'r1': 0xFF7C3AED, 'r2': 0xFFE53935},
        personalShiftAlarms: const {'all': 5, 'r1': 24},
        personalAlarmsEnabled: true,
        createdAt: DateTime(2027, 1, 1),
      );
      final rt = AppUser.fromJson(u.toJson());
      expect(rt.roomColorOverrides['r1'], 0xFF7C3AED);
      expect(rt.personalShiftAlarms['all'], 5);
      expect(rt.personalShiftAlarms['r1'], 24);
      expect(rt.personalAlarmsEnabled, isTrue);
    });

    test('RoomReminderRule and RoomShiftHoursConfig round-trip cleanly', () {
      const rule = RoomReminderRule(
        id: 'rr_1',
        label: '1 gün 5 saat öncə',
        daysBefore: 1,
        hoursBefore: 5,
      );
      final ruleRt = RoomReminderRule.fromJson(rule.toJson());
      expect(ruleRt.totalHoursBefore, 29);
      expect(ruleRt.displayLabel, '1 gün 5 saat öncə');

      const cfg = RoomShiftHoursConfig(
        panelTitle: 'Fevral ayı üzrə növbə saatları',
        weekdayStart: '08:30',
        weekdayEnd: '17:30',
        saturdayStart: '09:00',
        saturdayEnd: '15:00',
        sundayStart: '10:00',
        sundayEnd: '14:00',
        specialEntries: [
          SpecialShiftHourEntry(
            id: 'sh_1',
            dateIso: '2027-02-14',
            startTime: '09:00',
            endTime: '18:00',
            label: 'Xüsusi növbə',
          ),
        ],
      );
      final cfgRt = RoomShiftHoursConfig.fromJson(cfg.toJson());
      expect(cfgRt.panelTitle, 'Fevral ayı üzrə növbə saatları');
      expect(cfgRt.specialEntries.first.dateIso, '2027-02-14');
      expect(cfgRt.sundayEnd, '14:00');
    });

    test('Announcement handles durationDays, isPermanent, audienceMode, and isExpired', () {
      final expired = Announcement(
        id: 'a_exp',
        roomId: 'r1',
        authorId: 'u1',
        title: 'Köhnə elan',
        body: 'Bitmiş',
        durationDays: 3,
        isPermanent: false,
        expiresAt: DateTime.now().subtract(const Duration(hours: 2)),
        audienceMode: 'public',
        targetRoomIds: const [],
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
      );
      expect(expired.isExpired, isTrue);

      final perm = Announcement(
        id: 'a_perm',
        roomId: 'r1',
        authorId: 'u1',
        title: 'Daimi qeyd',
        body: 'Həmişə aktiv',
        isPermanent: true,
        expiresAt: DateTime.now().subtract(const Duration(days: 1)),
        audienceMode: 'singleRoom',
        targetRoomIds: const ['r1'],
        createdAt: DateTime.now(),
      );
      expect(perm.isExpired, isFalse);
      final permRt = Announcement.fromJson(perm.toJson());
      expect(permRt.isPermanent, isTrue);
      expect(permRt.audienceMode, 'singleRoom');
    });
  });

  group('v7 Models & Features', () {
    test('PersonalShiftAlarm supports multiple independent alarms for the same room', () {
      const a1 = PersonalShiftAlarm(
        id: 'pa_1',
        scopeKey: 'r1',
        daysBefore: 1,
        hoursBefore: 0,
        label: 'Hazırlıq',
        enabled: true,
      );
      const a2 = PersonalShiftAlarm(
        id: 'pa_2',
        scopeKey: 'r1',
        daysBefore: 0,
        hoursBefore: 5,
        label: 'Çıxış vaxtı',
        enabled: false,
      );
      final u = AppUser(
        id: 'u_v7',
        firstName: 'Əli',
        lastName: 'Vəliyev',
        username: 'ali',
        email: 'ali@example.com',
        emailVerified: true,
        phone: '',
        specialty: 'Həkim',
        facility: '',
        passwordHash: 'h',
        personalAlarms: const [a1, a2],
        createdAt: DateTime(2027, 1, 1),
      );
      final rt = AppUser.fromJson(u.toJson());
      expect(rt.personalAlarms.length, 2);
      expect(rt.personalAlarms[0].scopeKey, 'r1');
      expect(rt.personalAlarms[0].totalHoursBefore, 24);
      expect(rt.personalAlarms[0].enabled, isTrue);
      expect(rt.personalAlarms[1].scopeKey, 'r1');
      expect(rt.personalAlarms[1].totalHoursBefore, 5);
      expect(rt.personalAlarms[1].enabled, isFalse);
      expect(rt.personalAlarms[1].displayOffset, '5 saat əvvəl');
    });

    test('AppUser migrates legacy personalShiftAlarms map to personalAlarms list', () {
      final legacy = {
        'id': 'u_leg',
        'firstName': 'Aysel',
        'lastName': 'Həsənova',
        'username': 'aysel',
        'email': 'aysel@example.com',
        'emailVerified': true,
        'phone': '',
        'specialty': 'Tibb bacısı',
        'facility': '',
        'passwordHash': 'h',
        'personalShiftAlarms': {'all': 29},
        'createdAt': '2027-01-01T00:00:00.000Z',
      };
      final parsed = AppUser.fromJson(legacy);
      expect(parsed.personalAlarms.length, 1);
      expect(parsed.personalAlarms.first.scopeKey, 'all');
      expect(parsed.personalAlarms.first.daysBefore, 1);
      expect(parsed.personalAlarms.first.hoursBefore, 5);
      expect(parsed.personalAlarms.first.displayOffset, '1 gün 5 saat əvvəl');
    });
  });

  group('v8 Models & Features', () {
    test('AppUser.hideEmail defaults false and round-trips accurately', () {
      final u = AppUser(
        id: 'u_v8',
        firstName: 'Nigar',
        lastName: 'Əliyeva',
        username: 'nigar',
        email: 'nigar@gmail.com',
        emailVerified: true,
        hideEmail: true,
        phone: '',
        specialty: 'Həkim',
        facility: '',
        passwordHash: 'h',
        createdAt: DateTime(2027, 1, 2),
      );
      final rt = AppUser.fromJson(u.toJson());
      expect(rt.hideEmail, isTrue);
      expect(rt.copyWith(hideEmail: false).hideEmail, isFalse);
      final legacy = u.toJson()..remove('hideEmail');
      expect(AppUser.fromJson(legacy).hideEmail, isFalse);
    });

    test('Announcement.acknowledgedUserIds and comment quote/reply round-trip', () {
      final ann = Announcement(
        id: 'ann_v8',
        roomId: 'r1',
        authorId: 'u1',
        title: 'Vacib məlumat',
        body: 'Saat 08:30-da iclas var.',
        acknowledgedUserIds: const ['u2', 'u3'],
        comments: [
          AnnouncementComment(
            id: 'c1',
            authorId: 'u2',
            body: 'Oldu, iştirak edəcəyəm',
            replyToId: 'c0',
            replyToAuthorName: 'Dr. Rəşad',
            replyToPreview: 'Kimlər gələ bilir?',
            createdAt: DateTime(2027, 1, 2),
          ),
        ],
        createdAt: DateTime(2027, 1, 2),
      );
      final rt = Announcement.fromJson(ann.toJson());
      expect(rt.acknowledgedUserIds, ['u2', 'u3']);
      expect(rt.comments.first.replyToId, 'c0');
      expect(rt.comments.first.replyToAuthorName, 'Dr. Rəşad');
      expect(rt.comments.first.replyToPreview, 'Kimlər gələ bilir?');
    });

    test('DirectMessage quote/reply fields round-trip', () {
      final dm = DirectMessage(
        id: 'm_v8',
        fromUserId: 'u1',
        toUserId: 'u2',
        body: 'Razıyam!',
        replyToId: 'm_prev',
        replyToAuthorName: 'Aysel',
        replyToPreview: 'Sabah növbəni dəyişək?',
        createdAt: DateTime(2027, 1, 2),
      );
      final rt = DirectMessage.fromJson(dm.toJson());
      expect(rt.replyToId, 'm_prev');
      expect(rt.replyToAuthorName, 'Aysel');
      expect(rt.replyToPreview, 'Sabah növbəni dəyişək?');
    });

    test('RoomTabConfig defaults and AuditLogEntry round-trip', () {
      expect(RoomTabConfig.defaults.length, 5);
      expect(RoomTabConfig.defaults.map((e) => e.key).toList(), [
        'announcements',
        'schedule',
        'info_shifts',
        'members',
        'special',
      ]);
      final renamed = RoomTabConfig.defaults.first.copyWith(title: 'Elanlar');
      final rtTab = RoomTabConfig.fromJson(renamed.toJson());
      expect(rtTab.key, 'announcements');
      expect(rtTab.title, 'Elanlar');

      final log = AuditLogEntry(
        id: 'log_1',
        actorId: 'u_admin',
        actorName: 'Baş Admin',
        action: 'admin_update_meta',
        targetType: 'config',
        targetId: 'roomTabsConfig',
        details: 'Tab adları yeniləndi',
        createdAt: DateTime(2027, 1, 2, 12, 0),
      );
      final rtLog = AuditLogEntry.fromJson(log.toJson());
      expect(rtLog.id, 'log_1');
      expect(rtLog.actorName, 'Baş Admin');
      expect(rtLog.action, 'admin_update_meta');
      expect(rtLog.targetType, 'config');
      expect(rtLog.details, 'Tab adları yeniləndi');
    });
  });
}
