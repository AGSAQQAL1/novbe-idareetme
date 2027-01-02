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

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final uid = state.currentUserId ?? '';
    final isOwnerOrAdmin = room.ownerId == uid || state.isCurrentAdmin;
    final ownerEnrolled = room.memberIds.contains(room.ownerId);
    final config = state.scheduleConfigFor(room.id, year, month);
    final assignments = state.assignmentsForRoomMonth(room.id, year, month);
    final histSpec = state.historicalSpecialDaysForRoom(room.id, year, month);
    final stats = FairScheduler.computeStats(
      room.memberIds,
      assignments,
      historicalSpecial: histSpec,
    );

    final confirmedIds = room.memberIds
        .where((mid) => state.hasConfirmedAvailability(room.id, mid, year, month))
        .toList();
    final pendingIds =
        room.memberIds.where((mid) => !confirmedIds.contains(mid)).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: [
        _v8MonthSwitcher(
          context,
          year: year,
          month: month,
          onShiftMonth: onShiftMonth,
          subtitle: config.isPublished
              ? 'Dərc edilib'
              : 'İdarəetmə / Qaralama rejimi',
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
                        textColor:
                            voted ? AppColors.green : AppColors.red,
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

        // 4) Auto Distribute + Təsdiqlə və Dərc Et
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
                'Cədvəl Qurma və Dərc Etmə',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Minimum istirahət intervalı yeni ay elanı yaradılarkən təyin olunur. Dərc edildikdə cədvəl rəsmi olaraq "Məlumat və Növbələr" tabına köçürülür.',
                style: TextStyle(fontSize: 11.5, color: context.mutedText),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: () {
                  final res = state.generateFairSchedule(
                    roomId: room.id,
                    year: year,
                    month: month,
                  );
                  onToast(res.emptyDays.isEmpty
                      ? 'Ədalətli cədvəl hazırlandı! Aşağıda yoxlayıb dərc edin.'
                      : 'Cədvəl hazırlandı (${res.emptyDays.length} boş gün var).');
                },
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: const Text('Avtomatik Ədalətli Bölüşdür'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  minimumSize: const Size(double.infinity, 44),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: assignments.isEmpty
                    ? null
                    : () {
                        state.publishRoomSchedule(room.id, year, month);
                        onToast(
                            'Cədvəl təsdiqləndi və "Məlumat və Növbələr" tabına köçürüldü!');
                        onJumpToInfoShifts();
                      },
                icon: const Icon(Icons.publish_rounded, size: 18),
                label: const Text(
                  'Təsdiqlə və Dərc Et',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
              if (assignments.isNotEmpty) ...[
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
                            assignments: assignments,
                            stats: stats,
                            userById: state.userById,
                          );
                          await ExportService.shareFile(
                            file,
                            '${room.name} — ${AzDates.monthYear(year, month)}',
                          );
                        },
                        icon:
                            const Icon(Icons.picture_as_pdf_outlined, size: 16),
                        label:
                            const Text('PDF', style: TextStyle(fontSize: 12)),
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
                            assignments: assignments,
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
            ],
          ),
        ),
      ],
    );
  }
}
