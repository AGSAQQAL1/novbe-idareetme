import 'package:uuid/uuid.dart';
import '../core/az_dates.dart';
import '../models/models.dart';

class ScheduleGenerationResult {
  final List<ShiftAssignment> assignments;
  final List<int> emptyDays;
  final List<MemberFairnessStats> stats;

  const ScheduleGenerationResult({
    required this.assignments,
    required this.emptyDays,
    required this.stats,
  });
}

/// Automatic Fair Shift Distribution Algorithm (v2) matching exact priority rules:
/// - Weekends (Saturday & Sunday) are automatically detected & populated by the program.
/// - 1st priority (special days): minimize special days per person in the CURRENT month.
/// - 2nd priority (historical special balance): on tie, pick person with FEWEST cumulative
///   special days in this room across all previous months.
/// - 3rd priority (total shift balance): on tie/conflict, pick person with FEWEST total shifts.
/// - Strict rest interval (`config.minRestDays`): MUST be respected as a hard rule.
class FairScheduler {
  FairScheduler._();

  static const _uuid = Uuid();

  static ScheduleGenerationResult generate({
    required Room room,
    required MonthlyScheduleConfig config,
    required List<MemberAvailability> availabilities,
    required List<ShiftAssignment> allExistingAssignments,
  }) {
    final days = AzDates.daysInMonth(config.year, config.month);
    final specialSet =
        config.noSpecialDays ? <int>{} : config.specialDays.toSet();
    final members = room.memberIds.toList();

    final availMap = <String, MemberAvailability>{
      for (final a in availabilities)
        if (a.roomId == room.id &&
            a.year == config.year &&
            a.month == config.month)
          a.userId: a,
    };

    // Historical special day count in this room (prior months only)
    final historicalSpecial = <String, int>{for (final m in members) m: 0};
    final otherBusy = <String, Set<int>>{};

    for (final s in allExistingAssignments) {
      if (s.userId == null) continue;
      if (s.roomId == room.id && s.isSpecialDay) {
        final isDifferentMonth =
            s.year != config.year || s.month != config.month;
        if (isDifferentMonth) {
          historicalSpecial[s.userId!] =
              (historicalSpecial[s.userId!] ?? 0) + 1;
        }
      }
      // Track published shifts in OTHER rooms for cross-room conflict avoidance
      if (s.roomId != room.id &&
          s.year == config.year &&
          s.month == config.month &&
          s.isPublished) {
        otherBusy.putIfAbsent(s.userId!, () => <int>{}).add(s.day);
      }
    }

    final totalCount = <String, int>{for (final m in members) m: 0};
    final specialCount = <String, int>{for (final m in members) m: 0};
    final satCount = <String, int>{for (final m in members) m: 0};
    final sunCount = <String, int>{for (final m in members) m: 0};
    final assignedDaysByUser = <String, Set<int>>{
      for (final m in members) m: <int>{},
    };

    // Process special days first, then automatically detected weekends (Sat/Sun), then weekdays
    final dayOrder = List<int>.generate(days, (i) => i + 1);
    dayOrder.sort((a, b) {
      final aRank = specialSet.contains(a)
          ? 3
          : AzDates.isWeekend(config.year, config.month, a)
              ? 2
              : 1;
      final bRank = specialSet.contains(b)
          ? 3
          : AzDates.isWeekend(config.year, config.month, b)
              ? 2
              : 1;
      final diff = bRank - aRank;
      return diff != 0 ? diff : a.compareTo(b);
    });

    final result = <ShiftAssignment>[];
    final emptyDays = <int>[];

    bool respectsRestInterval(String uid, int day) {
      if (config.minRestDays <= 0) return true;
      final assigned = assignedDaysByUser[uid]!;
      for (var delta = 1; delta <= config.minRestDays; delta++) {
        if (assigned.contains(day - delta) || assigned.contains(day + delta)) {
          return false;
        }
      }
      return true;
    }

    for (final day in dayOrder) {
      final date = DateTime(config.year, config.month, day);
      final isSat = date.weekday == DateTime.saturday;
      final isSun = date.weekday == DateTime.sunday;
      final isWk = isSat || isSun;
      final isSpec = specialSet.contains(day);

      // Strict eligibility: available, within maxShifts, AND strictly respects rest interval!
      final eligible = members.where((uid) {
        final av = availMap[uid];
        if (av != null && av.dayStatuses[day] == false) return false;
        final limit = av?.maxShifts ?? days;
        if ((totalCount[uid] ?? 0) >= limit) return false;
        if (!respectsRestInterval(uid, day)) return false;
        return true;
      }).toList();

      if (eligible.isEmpty) {
        emptyDays.add(day);
        result.add(
          ShiftAssignment(
            id: _uuid.v4(),
            roomId: room.id,
            year: config.year,
            month: config.month,
            day: day,
            userId: null,
            shiftKind: room.shiftKind,
            startTime: room.shiftKind.defaultStart,
            endTime: room.shiftKind.defaultEnd,
            isSpecialDay: isSpec,
            isWeekend: isWk,
            isPublished: false,
          ),
        );
        continue;
      }

      // Deterministic lexicographic comparator matching exact priority order
      eligible.sort((u1, u2) {
        // Prefer users without a cross-room shift on this day
        final b1 = (otherBusy[u1]?.contains(day) ?? false) ? 1 : 0;
        final b2 = (otherBusy[u2]?.contains(day) ?? false) ? 1 : 0;
        if (b1 != b2) return b1.compareTo(b2);

        // Prefer explicit "Çıxa bilirəm" voters over non-voters
        final a1 = availMap[u1]?.dayStatuses[day] == true ? 0 : 1;
        final a2 = availMap[u2]?.dayStatuses[day] == true ? 0 : 1;
        if (a1 != a2) return a1.compareTo(a2);

        if (isSpec) {
          // 1st priority: fewest special days in CURRENT month
          final c1 = specialCount[u1] ?? 0;
          final c2 = specialCount[u2] ?? 0;
          if (c1 != c2) return c1.compareTo(c2);

          // 2nd priority: fewest historical special days in this room
          final h1 = historicalSpecial[u1] ?? 0;
          final h2 = historicalSpecial[u2] ?? 0;
          if (h1 != h2) return h1.compareTo(h2);
        } else if (isSat) {
          final s1 = satCount[u1] ?? 0;
          final s2 = satCount[u2] ?? 0;
          if (s1 != s2) return s1.compareTo(s2);
        } else if (isSun) {
          final s1 = sunCount[u1] ?? 0;
          final s2 = sunCount[u2] ?? 0;
          if (s1 != s2) return s1.compareTo(s2);
        }

        // 3rd priority: fewest total shifts in this period
        final t1 = totalCount[u1] ?? 0;
        final t2 = totalCount[u2] ?? 0;
        if (t1 != t2) return t1.compareTo(t2);

        // Smooth rotation tie-breaker
        return ((day + members.indexOf(u1)) % members.length)
            .compareTo((day + members.indexOf(u2)) % members.length);
      });

      final chosen = eligible.first;
      totalCount[chosen] = (totalCount[chosen] ?? 0) + 1;
      if (isSpec) specialCount[chosen] = (specialCount[chosen] ?? 0) + 1;
      if (isSat) satCount[chosen] = (satCount[chosen] ?? 0) + 1;
      if (isSun) sunCount[chosen] = (sunCount[chosen] ?? 0) + 1;
      assignedDaysByUser[chosen]!.add(day);

      result.add(
        ShiftAssignment(
          id: _uuid.v4(),
          roomId: room.id,
          year: config.year,
          month: config.month,
          day: day,
          userId: chosen,
          shiftKind: room.shiftKind,
          startTime: room.shiftKind.defaultStart,
          endTime: room.shiftKind.defaultEnd,
          isSpecialDay: isSpec,
          isWeekend: isWk,
          isPublished: false,
        ),
      );
    }

    result.sort((a, b) => a.day.compareTo(b.day));
    emptyDays.sort();

    final stats = computeStats(
      members,
      result,
      historicalSpecial: historicalSpecial,
    );

    return ScheduleGenerationResult(
      assignments: result,
      emptyDays: emptyDays,
      stats: stats,
    );
  }

  static List<MemberFairnessStats> computeStats(
    List<String> memberIds,
    List<ShiftAssignment> assignments, {
    Map<String, int> historicalSpecial = const {},
  }) {
    final out = <MemberFairnessStats>[];
    for (final uid in memberIds) {
      var total = 0;
      var wd = 0;
      var sat = 0;
      var sun = 0;
      var spec = 0;
      for (final a in assignments) {
        if (a.userId != uid) continue;
        total++;
        if (a.isSpecialDay) spec++;
        if (a.isSaturday) {
          sat++;
        } else if (a.isSunday) {
          sun++;
        } else {
          wd++;
        }
      }
      out.add(
        MemberFairnessStats(
          userId: uid,
          total: total,
          weekday: wd,
          saturday: sat,
          sunday: sun,
          specialDays: spec,
          historicalSpecialDays: historicalSpecial[uid] ?? 0,
        ),
      );
    }
    out.sort((a, b) => b.total.compareTo(a.total));
    return out;
  }
}
