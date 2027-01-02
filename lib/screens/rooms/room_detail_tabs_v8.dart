import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/export_service.dart';
import '../../services/scheduler.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import 'shift_reminder_tracker_screen.dart';

/// Shared global border rule across all calendars in v8:
/// - 6th day (Saturday): YELLOW (#EAB308)
/// - 7th day (Sunday): RED (#DC2626)
/// - Special day: PURPLE (#7C3AED)
Color? v8DayBorderColor({
  required int year,
  required int month,
  required int day,
  required bool isSpecial,
}) {
  if (isSpecial) return AppColors.purple;
  final wd = DateTime(year, month, day).weekday;
  if (wd == DateTime.saturday) return const Color(0xFFEAB308);
  if (wd == DateTime.sunday) return const Color(0xFFDC2626);
  return null;
}

Widget _v8MonthSwitcher(
  BuildContext context, {
  required int year,
  required int month,
  required ValueChanged<int> onShiftMonth,
  required String subtitle,
  required Color subtitleColor,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: context.cardBg,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: context.softBorder),
    ),
    child: Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: () => onShiftMonth(-1),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                AzDates.monthYear(year, month),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.primaryText,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right_rounded),
          onPressed: () => onShiftMonth(1),
        ),
      ],
    ),
  );
}

Widget _v8LegendBar(BuildContext context, {bool includeLocked = false}) {
  Widget dot(Color c, String label, {bool filled = false}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: filled ? c : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: c, width: 2),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: context.mutedText),
          ),
        ],
      );
  return Wrap(
    spacing: 12,
    runSpacing: 6,
    children: [
      dot(const Color(0xFFEAB308), 'Şənbə (6-cı gün)'),
      dot(const Color(0xFFDC2626), 'Bazar (7-ci gün)'),
      dot(AppColors.purple, 'Xüsusi gün'),
      if (includeLocked) dot(AppColors.red, 'Başqası seçib (bağlı)', filled: true),
      if (includeLocked) dot(AppColors.green, 'Seçiminiz', filled: true),
    ],
  );
}

// ============================================================================
// TAB 2: "Cədvəl" — Clean 2-tap selection screen (NO maxShifts, NO rest interval)
// ============================================================================
class ScheduleSelectTabV8 extends StatelessWidget {
  final Room room;
  final int year;
  final int month;
  final ValueChanged<int> onShiftMonth;
  final bool isInvisibleAdmin;
  final ValueChanged<String> onToast;

  const ScheduleSelectTabV8({
    super.key,
    required this.room,
    required this.year,
    required this.month,
    required this.onShiftMonth,
    required this.isInvisibleAdmin,
    required this.onToast,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final uid = state.currentUserId ?? '';
    final daysCount = AzDates.daysInMonth(year, month);
    final firstWeekday = DateTime(year, month, 1).weekday;
    final config = state.scheduleConfigFor(room.id, year, month);
    final myAvail = state.availabilityFor(room.id, uid, year, month);
    final canEdit =
        !isInvisibleAdmin && !myAvail.isConfirmed && !config.isPublished;
    final isParticipant = room.memberIds.contains(uid);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: [
        _v8MonthSwitcher(
          context,
          year: year,
          month: month,
          onShiftMonth: onShiftMonth,
          subtitle: config.isPublished
              ? 'Dərc edilib — "Məlumat və Növbələr" tabına baxın'
              : myAvail.isConfirmed
                  ? 'Seçiminiz təsdiqlənib'
                  : 'Seçim açıqdır',
          subtitleColor: config.isPublished
              ? AppColors.green
              : myAvail.isConfirmed
                  ? AppColors.teal
                  : AppColors.primaryBlue,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '1-ci toxunuş: "Bu gün növbəyə çıxa bilirəm" (yaşıl) • 2-ci toxunuş: seçimi ləğv et. Başqa iştirakçının təsdiqlədiyi günlər qırmızı ilə bağlanır.',
                style: TextStyle(fontSize: 12, color: context.mutedText),
              ),
              const SizedBox(height: 12),
              Row(
                children: AzDates.weekdaysShort
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.mutedText,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.92,
                ),
                itemCount: (firstWeekday - 1) + daysCount,
                itemBuilder: (_, idx) {
                  if (idx < firstWeekday - 1) return const SizedBox.shrink();
                  final day = idx - (firstWeekday - 1) + 1;
                  final isSpec = config.specialDays.contains(day);
                  final borderColor = v8DayBorderColor(
                    year: year,
                    month: month,
                    day: day,
                    isSpecial: isSpec,
                  );

                  final mySelected = myAvail.dayStatuses[day] == true;
                  final claimerId = state.confirmedClaimerForDay(
                    room.id,
                    year,
                    month,
                    day,
                    excludeUserId: uid,
                  );
                  final claimer =
                      claimerId != null ? state.userById(claimerId) : null;
                  final isLockedByOther = claimerId != null;

                  final meUser = state.userById(uid);
                  final initials = isLockedByOther
                      ? (claimer?.initials ?? 'İ')
                      : mySelected
                          ? (meUser?.initials ?? 'M')
                          : '';

                  final Color bg = isLockedByOther
                      ? AppColors.red.withValues(alpha: 0.16)
                      : mySelected
                          ? AppColors.greenSoft
                          : Colors.transparent;
                  final Color fg = isLockedByOther
                      ? AppColors.red
                      : mySelected
                          ? AppColors.green
                          : context.primaryText;

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      if (isLockedByOther) {
                        onToast(
                          'Bu gün ${claimer?.fullName ?? 'başqa iştirakçı'} tərəfindən seçilib və təsdiqlənib (bağlıdır).',
                        );
                        return;
                      }
                      if (!isParticipant && !isInvisibleAdmin) {
                        onToast(
                            'Seçim etmək üçün əvvəlcə bu otaqda iştirakçı olmalısınız.');
                        return;
                      }
                      if (!canEdit) return;
                      final err = state.toggleAvailableDay(
                        roomId: room.id,
                        userId: uid,
                        year: year,
                        month: month,
                        day: day,
                      );
                      if (err != null) {
                        onToast(err);
                      } else {
                        ScaffoldMessenger.of(context)
                          ..clearSnackBars()
                          ..showSnackBar(
                            SnackBar(
                              duration: const Duration(milliseconds: 950),
                              content: Text(
                                !mySelected
                                    ? '$day ${AzDates.shortMonths[month - 1]}: Bu gün növbəyə çıxa bilirəm'
                                    : '$day ${AzDates.shortMonths[month - 1]}: Seçim ləğv edildi',
                              ),
                            ),
                          );
                      }
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isLockedByOther
                              ? AppColors.red
                              : borderColor ?? context.softBorder,
                          width: (isLockedByOther || borderColor != null)
                              ? 2.0
                              : 0.8,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: (mySelected || isLockedByOther)
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: fg,
                            ),
                          ),
                          if (initials.isNotEmpty)
                            Text(
                              initials,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: isLockedByOther
                                    ? AppColors.red
                                    : AppColors.green,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              _v8LegendBar(context, includeLocked: true),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (!isInvisibleAdmin && isParticipant && !config.isPublished)
          if (myAvail.isConfirmed)
            OutlinedButton.icon(
              onPressed: () {
                final ok = state.withdrawAvailabilityConfirmation(
                  room.id,
                  year,
                  month,
                );
                if (ok) {
                  onToast(
                    'Təsdiq geri götürüldü. Seçiminizi yenidən redaktə edə bilərsiniz.',
                  );
                }
              },
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('Seçimi geri götür / Redaktə et'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.amberCard,
                side: const BorderSide(color: AppColors.amber),
                minimumSize: const Size(double.infinity, 48),
              ),
            )
          else
            ElevatedButton.icon(
              onPressed: () {
                state.confirmAvailability(room.id, year, month);
                onToast(
                    'Seçiminiz təsdiqləndi və göndərildi! Digər iştirakçılar üçün həmin günlər bağlandı.');
              },
              icon: const Icon(Icons.check_circle_rounded, size: 18),
              label: const Text(
                'Təsdiqlə və Göndər',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green,
                minimumSize: const Size(double.infinity, 48),
              ),
            ),
      ],
    );
  }
}

// ============================================================================
// TAB 3: "Məlumat və Növbələr" — Read-only published calendar + hours card
// ============================================================================
class InfoAndShiftsTabV8 extends StatelessWidget {
  final Room room;
  final int year;
  final int month;
  final ValueChanged<int> onShiftMonth;

  const InfoAndShiftsTabV8({
    super.key,
    required this.room,
    required this.year,
    required this.month,
    required this.onShiftMonth,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final daysCount = AzDates.daysInMonth(year, month);
    final firstWeekday = DateTime(year, month, 1).weekday;
    final config = state.scheduleConfigFor(room.id, year, month);
    final publishedAssignments = config.isPublished
        ? state.assignmentsForRoomMonth(room.id, year, month)
        : <ShiftAssignment>[];
    final byDay = <int, ShiftAssignment>{
      for (final a in publishedAssignments) a.day: a,
    };

    final hrs = room.shiftHoursConfig ??
        RoomShiftHoursConfig(
          panelTitle: '${AzDates.monthYear(year, month)} üzrə növbə saatları',
          weekdayStart: room.shiftKind.defaultStart,
          weekdayEnd: room.shiftKind.defaultEnd,
          saturdayStart: room.shiftKind.defaultStart,
          saturdayEnd: room.shiftKind.defaultEnd,
          sundayStart: room.shiftKind.defaultStart,
          sundayEnd: room.shiftKind.defaultEnd,
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: [
        _v8MonthSwitcher(
          context,
          year: year,
          month: month,
          onShiftMonth: onShiftMonth,
          subtitle: config.isPublished
              ? 'Təsdiqlənmiş və dərc olunmuş cədvəl (yalnız izləmə)'
              : 'Hələ dərc olunmayıb',
          subtitleColor:
              config.isPublished ? AppColors.green : AppColors.amberCard,
        ),
        const SizedBox(height: 12),

        // Public Read-Only Calendar Grid (same format as Cədvəl, initials below day numbers)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: AzDates.weekdaysShort
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.mutedText,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              if (!config.isPublished)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Text(
                      'Bu ay üçün təsdiqlənmiş və dərc edilmiş cədvəl hələ yoxdur.\nOtaq sahibi "Xüsusi bölmə"dən dərc etdikdə burada görünəcək.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: context.mutedText,
                      ),
                    ),
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 0.92,
                  ),
                  itemCount: (firstWeekday - 1) + daysCount,
                  itemBuilder: (_, idx) {
                    if (idx < firstWeekday - 1) return const SizedBox.shrink();
                    final day = idx - (firstWeekday - 1) + 1;
                    final a = byDay[day];
                    final isSpec =
                        (a?.isSpecialDay ?? false) ||
                        config.specialDays.contains(day);
                    final borderColor = v8DayBorderColor(
                      year: year,
                      month: month,
                      day: day,
                      isSpecial: isSpec,
                    );
                    final u =
                        a?.userId != null ? state.userById(a!.userId!) : null;
                    final pColor = a?.userId != null
                        ? participantColor(a!.userId!)
                        : AppColors.red;

                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: a == null
                          ? null
                          : () {
                              showDialog(
                                context: context,
                                builder: (dCtx) => AlertDialog(
                                  title: Text(AzDates.fullNumeric(a.date)),
                                  content: Text(
                                    a.isEmpty
                                        ? 'Bu gün boş qalıb.'
                                        : 'Növbətçi: ${u?.fullName ?? a.userId!}\nSaat: ${a.startTime} – ${a.endTime}\nNöv: ${a.shiftKind.label}',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(dCtx),
                                      child: const Text('Bağla'),
                                    ),
                                  ],
                                ),
                              );
                            },
                      child: Container(
                        decoration: BoxDecoration(
                          color: a == null
                              ? Colors.transparent
                              : a.isEmpty
                                  ? AppColors.redSoft
                                  : pColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: borderColor ??
                                (a != null
                                    ? pColor.withValues(alpha: 0.45)
                                    : context.softBorder),
                            width: borderColor != null ? 2.0 : 1.0,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: a?.isEmpty == true
                                    ? AppColors.red
                                    : context.primaryText,
                              ),
                            ),
                            if (u != null)
                              Text(
                                u.initials,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: pColor,
                                ),
                              )
                            else if (a?.isEmpty == true)
                              const Text(
                                '—',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.red,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 12),
              _v8LegendBar(context),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Public Read-Only Shift Hours Panel
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.schedule_rounded,
                      color: AppColors.primaryBlue, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hrs.panelTitle,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _readOnlyHourRow('Adi günlər',
                  '${hrs.weekdayStart} – ${hrs.weekdayEnd}', AppColors.primaryBlue),
              _readOnlyHourRow('Şənbə',
                  '${hrs.saturdayStart} – ${hrs.saturdayEnd}', const Color(0xFFEAB308)),
              _readOnlyHourRow('Bazar',
                  '${hrs.sundayStart} – ${hrs.sundayEnd}', const Color(0xFFDC2626)),
              if (hrs.specialEntries.isNotEmpty) ...[
                const Divider(height: 12),
                ...hrs.specialEntries.map((sp) => _readOnlyHourRow(
                      '${sp.dateIso}${sp.label.isNotEmpty ? ' (${sp.label})' : ''}',
                      '${sp.startTime} – ${sp.endTime}',
                      AppColors.purple,
                    )),
              ],
            ],
          ),
        ),
        if (publishedAssignments.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text(
            'Dərc edilmiş siyahı',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ...publishedAssignments.map((a) {
            final u = a.userId != null ? state.userById(a.userId!) : null;
            final pColor =
                a.userId != null ? participantColor(a.userId!) : AppColors.red;
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: v8DayBorderColor(
                        year: year,
                        month: month,
                        day: a.day,
                        isSpecial: a.isSpecialDay,
                      ) ??
                      context.softBorder,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      '${a.day} ${AzDates.shortMonths[a.month - 1]}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      a.isEmpty
                          ? 'Boş gün'
                          : (u?.fullName ?? a.userId ?? ''),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: a.isEmpty ? AppColors.red : pColor,
                      ),
                    ),
                  ),
                  Text(
                    '${a.startTime}–${a.endTime}',
                    style: TextStyle(fontSize: 12, color: context.mutedText),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _readOnlyHourRow(String label, String time, Color accent) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accent, width: 2),
            ),
          ),
          Expanded(
            child: Text(label,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          Text(time,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 5: "Xüsusi bölmə" — Management panel (Owner / Moderator / Admin ONLY)
// ============================================================================
class SpecialManagementTabV8 extends StatelessWidget {
  final Room room;
  final int year;
  final int month;
  final ValueChanged<int> onShiftMonth;
  final ValueChanged<String> onToast;
  final VoidCallback onOpenShiftHoursEditor;
  final VoidCallback onJumpToInfoShifts;

  const SpecialManagementTabV8({
    super.key,
    required this.room,
    required this.year,
    required this.month,
    required this.onShiftMonth,
    required this.onToast,
    required this.onOpenShiftHoursEditor,
    required this.onJumpToInfoShifts,
  });

  /// Builds the display list of 1..daysInMonth for Xüsusi bölmə.
  /// If no assignment docs exist yet for an unpublished month, overlays confirmed availabilities
  /// so previously confirmed votes appear immediately without needing a manual generate step.
  List<_SpecialDaySlot> _buildSlots(
    AppState state,
    MonthlyScheduleConfig config,
    List<ShiftAssignment> rawAssignments,
  ) {
    final daysCount = AzDates.daysInMonth(year, month);
    final byDay = <int, ShiftAssignment>{
      for (final a in rawAssignments) a.day: a,
    };
    final overlayConfirmed = byDay.isEmpty && !config.isPublished;
    final hrs = room.shiftHoursConfig;
    final slots = <_SpecialDaySlot>[];
    for (var day = 1; day <= daysCount; day++) {
      final ex = byDay[day];
      final isSpecial =
          (ex?.isSpecialDay ?? false) || config.specialDays.contains(day);
      final wd = DateTime(year, month, day).weekday;
      final dateIso =
          '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
      String startTime = ex?.startTime ?? room.shiftKind.defaultStart;
      String endTime = ex?.endTime ?? room.shiftKind.defaultEnd;
      if (ex == null && hrs != null) {
        if (isSpecial) {
          final sp = hrs.specialEntries.where((e) => e.dateIso == dateIso);
          if (sp.isNotEmpty) {
            startTime = sp.first.startTime;
            endTime = sp.first.endTime;
          } else {
            startTime = hrs.weekdayStart;
            endTime = hrs.weekdayEnd;
          }
        } else if (wd == DateTime.saturday) {
          startTime = hrs.saturdayStart;
          endTime = hrs.saturdayEnd;
        } else if (wd == DateTime.sunday) {
          startTime = hrs.sundayStart;
          endTime = hrs.sundayEnd;
        } else {
          startTime = hrs.weekdayStart;
          endTime = hrs.weekdayEnd;
        }
      }
      final effectiveUserId = ex != null
          ? ex.userId
          : (overlayConfirmed
              ? state.confirmedClaimerForDay(room.id, year, month, day)
              : null);
      slots.add(
        _SpecialDaySlot(
          day: day,
          userId: effectiveUserId,
          startTime: startTime,
          endTime: endTime,
          isSpecialDay: isSpecial,
          isSaturday: wd == DateTime.saturday,
          isSunday: wd == DateTime.sunday,
          markedAbsent: ex?.markedAbsent ?? false,
          existingAssignment: ex,
        ),
      );
    }
    return slots;
  }

  void _openDayEditSheet(
    BuildContext context,
    _SpecialDaySlot slot,
    List<_SpecialDaySlot> allSlots,
  ) {
    final state = context.read<AppState>();
    final date = DateTime(year, month, slot.day);
    final currentUser =
        slot.userId != null ? state.userById(slot.userId!) : null;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AzDates.fullNumeric(date)} — Növbəni idarə et',
                style:
                    const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                currentUser != null
                    ? 'Hazırda: ${currentUser.fullName} (${slot.startTime}–${slot.endTime})'
                    : 'Hazırda: Boş gün (${slot.startTime}–${slot.endTime})',
                style: TextStyle(fontSize: 12.5, color: context.mutedText),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        state.toggleSpecialDayForDate(
                          roomId: room.id,
                          year: year,
                          month: month,
                          day: slot.day,
                        );
                        Navigator.pop(ctx);
                        onToast(slot.isSpecialDay
                            ? 'Xüsusi gün işarəsi silindi.'
                            : 'Bu gün xüsusi gün kimi işarələndi.');
                      },
                      icon: const Icon(Icons.star_outline_rounded, size: 17),
                      label: Text(
                        slot.isSpecialDay ? 'Xüsusi günü sil' : 'Xüsusi gün et',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openSwapDaySheet(context, slot, allSlots);
                      },
                      icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                      label: const Text('Günlə dəyiş',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              if (slot.userId != null) ...[
                const SizedBox(height: 6),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.remove_circle_outline,
                      color: AppColors.red),
                  title: const Text(
                    'Növbədən çıxar / boş saxla',
                    style: TextStyle(
                      color: AppColors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    state.manuallyAssignDay(
                      roomId: room.id,
                      year: year,
                      month: month,
                      day: slot.day,
                      newUserId: null,
                    );
                    Navigator.pop(ctx);
                    onToast(
                        'Növbədən çıxarıldı və əməkdaşa bildiriş göndərildi.');
                  },
                ),
              ],
              const Divider(height: 12),
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text(
                  'Bu günə iştirakçı yaz / başqa istifadəçiyə ver:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: room.memberIds.map((uid) {
                    final u = state.userById(uid);
                    final selected = slot.userId == uid;
                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 4),
                      leading: AvatarBadge(
                        initials: u?.initials ?? 'İ',
                        size: 32,
                        avatar: state.avatarById(u?.avatarId),
                        imageBase64: u?.profileImageBase64,
                      ),
                      title: Text(u?.fullName ?? uid),
                      subtitle: Text(u?.specialty ?? ''),
                      trailing: selected
                          ? const Icon(Icons.check_circle_rounded,
                              color: AppColors.green)
                          : null,
                      onTap: () {
                        state.manuallyAssignDay(
                          roomId: room.id,
                          year: year,
                          month: month,
                          day: slot.day,
                          newUserId: uid,
                        );
                        Navigator.pop(ctx);
                        onToast(
                            'Növbə yeniləndi və aidiyyəti iştirakçılara bildiriş getdi.');
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSwapDaySheet(
    BuildContext context,
    _SpecialDaySlot source,
    List<_SpecialDaySlot> allSlots,
  ) {
    final state = context.read<AppState>();
    final others = allSlots.where((s) => s.day != source.day).toList();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${source.day} ${AzDates.shortMonths[month - 1]} növbəsini hansı günlə dəyişək?',
                style:
                    const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: others.map((target) {
                    final u = target.userId != null
                        ? state.userById(target.userId!)?.fullName ??
                            target.userId!
                        : 'Boş gün';
                    return ListTile(
                      leading: const Icon(Icons.swap_horiz_rounded),
                      title: Text(
                        '${target.day} ${AzDates.shortMonths[month - 1]}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(u),
                      onTap: () {
                        state.swapRoomDays(
                          roomId: room.id,
                          year: year,
                          month: month,
                          dayA: source.day,
                          dayB: target.day,
                        );
                        Navigator.pop(ctx);
                        onToast(
                            'Növbələrin yeri dəyişdirildi və bildirişlər göndərildi!');
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final uid = state.currentUserId ?? '';
    final isOwnerOrAdmin = room.ownerId == uid || state.isCurrentAdmin;
    final ownerEnrolled = room.memberIds.contains(room.ownerId);
    final config = state.scheduleConfigFor(room.id, year, month);
    final rawAssignments = state.assignmentsForRoomMonth(room.id, year, month);
    final slots = _buildSlots(state, config, rawAssignments);
    final effectiveAssignments = rawAssignments.isNotEmpty
        ? rawAssignments
        : slots
            .map(
              (s) => ShiftAssignment(
                id: 'preview_${room.id}_${year}_${month}_${s.day}',
                roomId: room.id,
                year: year,
                month: month,
                day: s.day,
                userId: s.userId,
                shiftKind: room.shiftKind,
                startTime: s.startTime,
                endTime: s.endTime,
                isSpecialDay: s.isSpecialDay,
                isWeekend: s.isSaturday || s.isSunday,
                isPublished: config.isPublished,
              ),
            )
            .toList();
    final histSpec = state.historicalSpecialDaysForRoom(room.id, year, month);
    final stats = FairScheduler.computeStats(
      room.memberIds,
      effectiveAssignments,
      historicalSpecial: histSpec,
    );

    final confirmedIds = room.memberIds
        .where((mid) => state.hasConfirmedAvailability(room.id, mid, year, month))
        .toList();
    final pendingIds =
        room.memberIds.where((mid) => !confirmedIds.contains(mid)).toList();
    final pendingSwaps = state.allSwaps
        .where((s) => s.roomId == room.id && s.status == SwapStatus.pending)
        .toList();
    final daysCount = AzDates.daysInMonth(year, month);
    final firstWeekday = DateTime(year, month, 1).weekday;
    final filledCount = slots.where((s) => s.userId != null).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: [
        _v8MonthSwitcher(
          context,
          year: year,
          month: month,
          onShiftMonth: onShiftMonth,
          subtitle: config.isPublished
              ? 'Dərc edilib — istədiyiniz vaxt redaktə edə bilərsiniz'
              : 'Qaralama — təsdiq edənlər avtomatik bura düşür',
          subtitleColor:
              config.isPublished ? AppColors.green : AppColors.purple,
        ),
        const SizedBox(height: 12),

        // 1) "Özüm də növbəyə çıxacağam"
        if (isOwnerOrAdmin)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: AppColors.teal,
              value: ownerEnrolled,
              title: const Text(
                'Özüm də növbəyə çıxacağam',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                ownerEnrolled
                    ? 'Siz iştirakçı siyahısındasınız — "Cədvəl" tabından gün seçə bilərsiniz.'
                    : 'Aktiv etsəniz, otaq sahibi kimi özünüz də növbə cədvəlinə düşə bilərsiniz.',
                style: TextStyle(fontSize: 12, color: context.mutedText),
              ),
              onChanged: (_) {
                state.toggleOwnerParticipatingInRoom(room.id);
                onToast(
                  ownerEnrolled
                      ? 'Növbə iştirakçıları siyahısından çıxarıldınız.'
                      : 'Özünüz də növbə iştirakçısı kimi əlavə olundunuz!',
                );
              },
            ),
          ),

        // 2) Quick Owner Actions: Növbə saatları + Xatırlatmalar
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onOpenShiftHoursEditor,
                icon: const Icon(Icons.schedule_rounded, size: 17),
                label: const Text('Növbə saatları',
                    style: TextStyle(fontSize: 12.5)),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
            if (isOwnerOrAdmin) ...[
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ShiftReminderTrackerScreen(roomId: room.id),
                    ),
                  ),
                  icon: const Icon(Icons.alarm_rounded, size: 17),
                  label: const Text('Xatırlatmalar',
                      style: TextStyle(fontSize: 12.5)),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // 3) Ümumi seçimlərin statistikası
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Ümumi seçimlərin statistikası',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: pendingIds.isEmpty
                      ? AppColors.greenSoft
                      : context.tintBlueBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${room.memberIds.length} iştirakçıdan ${confirmedIds.length}-ü təsdiqləyib',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: pendingIds.isEmpty
                        ? AppColors.green
                        : AppColors.primaryBlue,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ...room.memberIds.map((mid) {
                final u = state.userById(mid);
                final voted = confirmedIds.contains(mid);
                final av = state.availabilityFor(room.id, mid, year, month);
                final yesCount =
                    av.dayStatuses.values.where((v) => v == true).length;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      AvatarBadge(
                        initials: u?.initials ?? 'İ',
                        size: 28,
                        avatar: state.avatarById(u?.avatarId),
                        imageBase64: u?.profileImageBase64,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          u?.fullName ?? mid,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      StatusPill(
                        text: voted
                            ? 'Təsdiqləyib ($yesCount gün)'
                            : 'Gözləyir',
                        bgColor: voted
                            ? AppColors.greenSoft
                            : AppColors.redSoft,
                        textColor: voted ? AppColors.green : AppColors.red,
                      ),
                    ],
                  ),
                );
              }),
              if (pendingIds.isNotEmpty) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    final cnt = state.remindNonRespondingMembers(
                      room.id,
                      year,
                      month,
                    );
                    onToast('$cnt iştirakçıya xatırlatma göndərildi.');
                  },
                  icon:
                      const Icon(Icons.notifications_active_outlined, size: 17),
                  label: const Text('Cavab verməyənlərə xatırlatma göndər'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 40),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4) Interactive Calendar Grid (same format as Cədvəl, live votes + manual edit)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'İdarəetmə Cədvəli',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ),
                  StatusPill(
                    text: '$filledCount / $daysCount gün dolu',
                    bgColor: filledCount == daysCount
                        ? AppColors.greenSoft
                        : context.tintBlueBg,
                    textColor: filledCount == daysCount
                        ? AppColors.green
                        : AppColors.primaryBlue,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'İştirakçı təsdiqləyən kimi növbəsi avtomatik bura düşür. İstənilən günə toxunaraq çıxara, boş günə yaza və ya başqa gün/şəxslə dəyişə bilərsiniz.',
                style: TextStyle(fontSize: 11.5, color: context.mutedText),
              ),
              const SizedBox(height: 10),
              Row(
                children: AzDates.weekdaysShort
                    .map(
                      (d) => Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: context.mutedText,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.92,
                ),
                itemCount: (firstWeekday - 1) + daysCount,
                itemBuilder: (_, idx) {
                  if (idx < firstWeekday - 1) return const SizedBox.shrink();
                  final day = idx - (firstWeekday - 1) + 1;
                  final slot = slots[day - 1];
                  final borderColor = v8DayBorderColor(
                    year: year,
                    month: month,
                    day: day,
                    isSpecial: slot.isSpecialDay,
                  );
                  final u = slot.userId != null
                      ? state.userById(slot.userId!)
                      : null;
                  final pColor = slot.userId != null
                      ? participantColor(slot.userId!)
                      : AppColors.red;

                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _openDayEditSheet(context, slot, slots),
                    child: Container(
                      decoration: BoxDecoration(
                        color: slot.userId == null
                            ? Colors.transparent
                            : pColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: borderColor ??
                              (slot.userId != null
                                  ? pColor.withValues(alpha: 0.6)
                                  : context.softBorder),
                          width: (borderColor != null || slot.userId != null)
                              ? 2.0
                              : 0.9,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: slot.userId != null
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: slot.userId != null
                                  ? pColor
                                  : context.primaryText,
                            ),
                          ),
                          if (u != null)
                            Text(
                              u.initials,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: pColor,
                              ),
                            )
                          else if (config.isPublished)
                            const Text(
                              '—',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppColors.red,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
              _v8LegendBar(context),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 5) Publish / Update & Export (NO Auto Fair Distribute button)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.tintBlueBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Təsdiq və Dərc',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                config.isPublished
                    ? 'Cədvəl artıq dərc olunub. Etdiyiniz hər dəyişiklik dərhal "Məlumat və Növbələr" tabına yazılır və istənilən vaxt yeniləyə bilərsiniz.'
                    : 'Dərc etdikdə cədvəl rəsmi olaraq "Məlumat və Növbələr" tabına köçürülür. Dərcdən sonra da istənilən vaxt redaktə edə bilərsiniz.',
                style: TextStyle(fontSize: 11.5, color: context.mutedText),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () {
                  state.publishRoomSchedule(room.id, year, month);
                  onToast(config.isPublished
                      ? 'Dəyişikliklər yeniləndi və dərc edildi!'
                      : 'Cədvəl təsdiqləndi və "Məlumat və Növbələr" tabına köçürüldü!');
                  onJumpToInfoShifts();
                },
                icon: const Icon(Icons.publish_rounded, size: 18),
                label: Text(
                  config.isPublished
                      ? 'Yenilə və Dərc Et'
                      : 'Təsdiqlə və Dərc Et',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final file = await ExportService.exportPdf(
                          room: room,
                          year: year,
                          month: month,
                          assignments: effectiveAssignments,
                          stats: stats,
                          userById: state.userById,
                        );
                        await ExportService.shareFile(
                          file,
                          '${room.name} — ${AzDates.monthYear(year, month)}',
                        );
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                      label: const Text('PDF', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final file = await ExportService.exportCsv(
                          room: room,
                          year: year,
                          month: month,
                          assignments: effectiveAssignments,
                          stats: stats,
                          userById: state.userById,
                        );
                        await ExportService.shareFile(
                          file,
                          '${room.name} — ${AzDates.monthYear(year, month)}',
                        );
                      },
                      icon: const Icon(Icons.table_chart_outlined, size: 16),
                      label:
                          const Text('Excel', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // 6) Pending Swap Requests (if any)
        if (pendingSwaps.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.amberSoft,
              borderRadius: BorderRadius.circular(16),
              border:
                  Border.all(color: AppColors.amber.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Gözləyən dəyişdirmə sorğuları',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.amberCard,
                  ),
                ),
                const SizedBox(height: 8),
                ...pendingSwaps.map((sw) {
                  final from = state.userById(sw.fromUserId)?.fullName ?? '';
                  final to = sw.toUserId != null
                      ? state.userById(sw.toUserId!)?.fullName ?? ''
                      : 'Hamı';
                  return Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$from → $to (${sw.note.isEmpty ? 'qeydsiz' : sw.note})',
                          style: const TextStyle(
                              fontSize: 12.5, color: Colors.black87),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.check_circle,
                            color: AppColors.green),
                        onPressed: () =>
                            state.resolveSwapRequest(sw.id, approve: true),
                      ),
                      IconButton(
                        icon: const Icon(Icons.cancel, color: AppColors.red),
                        onPressed: () =>
                            state.resolveSwapRequest(sw.id, approve: false),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],

        // 7) Restored Interactive Below-Calendar Shift List (tap to take / assign / remove / swap)
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Aylıq Növbə Siyahısı',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.primaryText,
                ),
              ),
            ),
            if (rawAssignments.isNotEmpty)
              IconButton(
                tooltip: 'Cədvəli sıfırla',
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 20, color: AppColors.red),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Cədvəli sil'),
                      content: Text(
                        '${AzDates.monthYear(year, month)} ayı üçün cədvəli sıfırlamaq istədiyinizə əminsiniz?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const Text('Ləğv et'),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(dCtx, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.red,
                            minimumSize: const Size(84, 40),
                          ),
                          child: const Text('Sil'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    state.deleteScheduleForMonth(room.id, year, month);
                    onToast('Bu ayın cədvəli sıfırlandı.');
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        ...slots.map((s) {
          final assignedUser =
              s.userId != null ? state.userById(s.userId!) : null;
          final isEmpty = s.userId == null;
          final pColor =
              s.userId != null ? participantColor(s.userId!) : AppColors.red;
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _openDayEditSheet(context, s, slots),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isEmpty
                    ? AppColors.redSoft
                        .withValues(alpha: context.isDark ? 0.2 : 0.7)
                    : pColor.withValues(alpha: context.isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: v8DayBorderColor(
                        year: year,
                        month: month,
                        day: s.day,
                        isSpecial: s.isSpecialDay,
                      ) ??
                      (isEmpty
                          ? AppColors.red.withValues(alpha: 0.45)
                          : pColor.withValues(alpha: 0.4)),
                  width: (s.isSpecialDay || s.isSaturday || s.isSunday)
                      ? 1.8
                      : 1.1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 4.5,
                    height: 36,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: isEmpty ? AppColors.red : pColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  SizedBox(
                    width: 58,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.day} ${AzDates.shortMonths[month - 1]}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: context.primaryText,
                          ),
                        ),
                        Text(
                          s.startTime,
                          style: TextStyle(
                              fontSize: 11, color: context.mutedText),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (isEmpty)
                          const StatusPill(
                            text: 'Boş Gün',
                            bgColor: AppColors.red,
                            textColor: Colors.white,
                          )
                        else
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 6),
                                decoration: BoxDecoration(
                                  color: pColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  assignedUser?.fullName ?? s.userId!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: pColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: [
                            if (s.isSaturday)
                              const StatusPill(
                                text: 'Şənbə',
                                bgColor: Color(0xFFFEF9C3),
                                textColor: Color(0xFFA16207),
                              ),
                            if (s.isSunday)
                              const StatusPill(
                                text: 'Bazar',
                                bgColor: AppColors.redSoft,
                                textColor: Color(0xFFDC2626),
                              ),
                            if (s.isSpecialDay)
                              const StatusPill(
                                text: 'Xüsusi gün',
                                bgColor: AppColors.purpleSoft,
                                textColor: AppColors.purple,
                              ),
                            if (s.markedAbsent)
                              const StatusPill(
                                text: 'Gələ bilmir',
                                bgColor: AppColors.redSoft,
                                textColor: AppColors.red,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (isEmpty && ownerEnrolled && isOwnerOrAdmin)
                    TextButton(
                      onPressed: () {
                        state.manuallyAssignDay(
                          roomId: room.id,
                          year: year,
                          month: month,
                          day: s.day,
                          newUserId: uid,
                        );
                        onToast('${s.day} ${AzDates.shortMonths[month - 1]} növbəsini götürdünüz!');
                      },
                      child: const Text('Götür'),
                    ),
                  IconButton(
                    tooltip: 'Dəyiş / Redaktə et',
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    onPressed: () => _openDayEditSheet(context, s, slots),
                  ),
                ],
              ),
            ),
          );
        }),

        // 8) 5-Metric Member Shift Statistics
        if (stats.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            state.tr('fairness_stats'),
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: context.primaryText,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              children: stats.map((st) {
                final u = state.userById(st.userId);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.tintBlueBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u?.fullName ?? st.userId,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          Text('Ümumi: ${st.total}',
                              style: const TextStyle(
                                  fontSize: 11.5, fontWeight: FontWeight.w700)),
                          Text('Adi: ${st.weekday}',
                              style: const TextStyle(fontSize: 11.5)),
                          Text('Şənbə: ${st.saturday}',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xFFA16207))),
                          Text('Bazar: ${st.sunday}',
                              style: const TextStyle(
                                  fontSize: 11.5, color: Color(0xFFDC2626))),
                          Text('Xüsusi: ${st.specialDays}',
                              style: const TextStyle(
                                  fontSize: 11.5, color: AppColors.purple)),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }
}

class _SpecialDaySlot {
  final int day;
  final String? userId;
  final String startTime;
  final String endTime;
  final bool isSpecialDay;
  final bool isSaturday;
  final bool isSunday;
  final bool markedAbsent;
  final ShiftAssignment? existingAssignment;

  const _SpecialDaySlot({
    required this.day,
    required this.userId,
    required this.startTime,
    required this.endTime,
    required this.isSpecialDay,
    required this.isSaturday,
    required this.isSunday,
    required this.markedAbsent,
    required this.existingAssignment,
  });
}
