import 'package:flutter_test/flutter_test.dart';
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

    test('only exact configured email receives admin flag', () {
      expect(SecurityHelper.isAdminEmail('rufetmensimli196@gmail.com'), isTrue);
      expect(SecurityHelper.isAdminEmail(' RUFETMENSIMLI196@GMAIL.COM '), isTrue);
      expect(SecurityHelper.isAdminEmail('other@gmail.com'), isFalse);
      expect(SecurityHelper.isAdminEmail('admin@example.com'), isFalse);
    });
  });

  group('FairScheduler', () {
    test('balances shifts, tracks weekends/special days, and flags empty days', () {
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
        memberIds: ['u1', 'u2', 'u3'],
        createdAt: DateTime(2026, 12, 1),
      );
      final config = MonthlyScheduleConfig(
        roomId: 'r1',
        year: 2027,
        month: 1,
        noSpecialDays: false,
        specialDays: const [1, 20],
        staffPerShift: 1,
        minRestDays: 1,
      );
      // Nobody can work on day 15 -> must produce an empty slot!
      final avails = [
        const MemberAvailability(
          roomId: 'r1',
          userId: 'u1',
          year: 2027,
          month: 1,
          dayStatuses: {15: false},
          maxShifts: 15,
        ),
        const MemberAvailability(
          roomId: 'r1',
          userId: 'u2',
          year: 2027,
          month: 1,
          dayStatuses: {15: false},
          maxShifts: 15,
        ),
        const MemberAvailability(
          roomId: 'r1',
          userId: 'u3',
          year: 2027,
          month: 1,
          dayStatuses: {15: false},
          maxShifts: 15,
        ),
      ];

      final res = FairScheduler.generate(
        room: room,
        config: config,
        availabilities: avails,
        otherRoomAssignments: const [],
      );

      expect(res.assignments.length, 31);
      expect(res.emptyDays, contains(15));
      // Check fairness spread across 3 members is tight
      final totals = res.stats.map((s) => s.total).toList()..sort();
      expect(totals.last - totals.first, lessThanOrEqualTo(1));
      // Check special days distributed evenly
      final specs = res.stats.map((s) => s.specialDays).toList()..sort();
      expect(specs.last - specs.first, lessThanOrEqualTo(1));
    });
  });
}
