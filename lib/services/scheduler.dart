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

class FairScheduler {
  FairScheduler._();

  static const _uuid = Uuid();

  /// Builds an automatic fair schedule respecting:
  /// - Member "Çıxa bilirəm" / "Çıxa bilmirəm" selections
  /// - Each member's maxShifts limit
  /// - Weekend (Şənbə-Bazar) & Special day fairness priority
  /// - Optional minimum rest interval (avoiding consecutive shifts)
  /// - Cross-room conflicts avoidance
  /// - Empty slot detection when nobody is available
  static ScheduleGenerationResult generate({
    required Room room,
    required MonthlyScheduleConfig config,
    required List<MemberAvailability> availabilities,
    required List<ShiftAssignment> otherRoomAssignments,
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

    // Track fairness counts per member
    final totalCount = <String, int>{for (final m in members) m: 0};
    final weekendCount = <String, int>{for (final m in members) m: 0};
    final specialCount = <String, int>{for (final m in members) m: 0};
    final assignedDaysByUser = <String, Set<int>>{
      for (final m in members) m: <int>{},
    };

    // Index existing shifts in OTHER rooms to avoid cross-room collisions
    final otherBusy = <String, Set<int>>{};
    for (final s in otherRoomAssignments) {
      if (s.roomId == room.id ||
          s.userId == null ||
          s.year != config.year ||
          s.month != config.month ||
          !s.isPublished) {
        continue;
      }
      otherBusy.putIfAbsent(s.userId!, () => <int>{}).add(s.day);
    }

    // Prioritize special days & weekends FIRST so fairness is protected where it matters most
    final dayOrder = List<int>.generate(days, (i) => i + 1);
    dayOrder.sort((a, b) {
      final aSpec = specialSet.contains(a) ? 2 : 0;
      final bSpec = specialSet.contains(b) ? 2 : 0;
      final aWk = AzDates.isWeekend(config.year, config.month, a) ? 1 : 0;
      final bWk = AzDates.isWeekend(config.year, config.month, b) ? 1 : 0;
      final diff = (bSpec + bWk) - (aSpec + aWk);
      return diff != 0 ? diff : a.compareTo(b);
    });

    final result = <ShiftAssignment>[];
    final emptyDays = <int>{};

    for (final day in dayOrder) {
      final isWk = AzDates.isWeekend(config.year, config.month, day);
      final isSpec = specialSet.contains(day);
      final pickedToday = <String>{};

      for (var slot = 0; slot < config.staffPerShift; slot++) {
        final candidates = members.where((uid) {
          if (pickedToday.contains(uid)) return false;
          final av = availMap[uid];
          // Explicit "Çıxa bilmirəm" blocks assignment
          if (av != null && av.dayStatuses[day] == false) return false;
          // If member explicitly responded for this month, respect maxShifts
          final limit = av?.maxShifts ?? days;
          if ((totalCount[uid] ?? 0) >= limit) return false;
          return true;
        }).toList();

        if (candidates.isEmpty) {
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

        // Rank candidates by composite fairness score (lower = better)
        candidates.sort((u1, u2) {
          double score(String uid) {
            final av = availMap[uid];
            double s = 0;

            // Strong preference for explicit "Çıxa bilirəm"
            if (av != null && av.dayStatuses[day] == true) {
              s -= 4.0;
            } else if (av == null) {
              // Has not responded yet: slight penalty so respondents get priority
              s += 2.5;
            }

            // Avoid cross-room conflicts
            if (otherBusy[uid]?.contains(day) ?? false) {
              s += 100.0;
            }

            // Avoid consecutive-day overload (minRestDays)
            if (config.minRestDays > 0) {
              final assigned = assignedDaysByUser[uid]!;
              for (var delta = 1; delta <= config.minRestDays; delta++) {
                if (assigned.contains(day - delta) ||
                    assigned.contains(day + delta)) {
                  s += 28.0;
                }
              }
            }

            // Special days fairness weight (very high)
            if (isSpec) {
              s += (specialCount[uid] ?? 0) * 18.0;
            }
            // Weekend fairness weight (high)
            if (isWk) {
              s += (weekendCount[uid] ?? 0) * 12.0;
            }

            // Overall fairness balance
            s += (totalCount[uid] ?? 0) * 5.0;

            // Tie-breaker based on day + member index for smooth rotation
            s += ((day + members.indexOf(uid)) % 5) * 0.05;
            return s;
          }

          return score(u1).compareTo(score(u2));
        });

        final chosen = candidates.first;
        pickedToday.add(chosen);
        totalCount[chosen] = (totalCount[chosen] ?? 0) + 1;
        if (isWk) weekendCount[chosen] = (weekendCount[chosen] ?? 0) + 1;
        if (isSpec) specialCount[chosen] = (specialCount[chosen] ?? 0) + 1;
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
    }

    result.sort((a, b) => a.day.compareTo(b.day));

    final stats = computeStats(members, result);
    final sortedEmpty = emptyDays.toList()..sort();

    return ScheduleGenerationResult(
      assignments: result,
      emptyDays: sortedEmpty,
      stats: stats,
    );
  }

  static List<MemberFairnessStats> computeStats(
    List<String> memberIds,
    List<ShiftAssignment> assignments,
  ) {
    final map = <String, MemberFairnessStats>{};
    for (final uid in memberIds) {
      var total = 0;
      var wk = 0;
      var spec = 0;
      var wd = 0;
      for (final a in assignments) {
        if (a.userId != uid) continue;
        total++;
        if (a.isSpecialDay) spec++;
        if (a.isWeekend) {
          wk++;
        } else {
          wd++;
        }
      }
      map[uid] = MemberFairnessStats(
        userId: uid,
        total: total,
        weekday: wd,
        weekend: wk,
        specialDays: spec,
      );
    }
    return map.values.toList()..sort((a, b) => b.total.compareTo(a.total));
  }
}
