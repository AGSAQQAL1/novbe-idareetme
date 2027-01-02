import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../rooms/room_detail_screen.dart';

class MyShiftsScreen extends StatefulWidget {
  const MyShiftsScreen({super.key});

  @override
  State<MyShiftsScreen> createState() => _MyShiftsScreenState();
}

class _MyShiftsScreenState extends State<MyShiftsScreen> {
  late int _year;
  late int _month;
  int? _selectedDay;

  @override
  void initState() {
    super.initState();
    final next = DateTime(DateTime.now().year, DateTime.now().month + 1, 1);
    _year = next.year;
    _month = next.month;
  }

  void _shiftMonth(int delta) {
    final d = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = d.year;
      _month = d.month;
      _selectedDay = null;
    });
  }

  void _showDaySheet(
    BuildContext context,
    int day,
    List<ShiftAssignment> shifts,
    bool isConflict,
  ) {
    final state = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  AzDates.fullNumeric(DateTime(_year, _month, day)),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                if (isConflict)
                  const StatusPill(
                    text: 'Toqquşma!',
                    bgColor: AppColors.redSoft,
                    textColor: AppColors.red,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            if (isConflict)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'Fərqli otaqlarda eyni günə / üst-üstə düşən növbələr təyin edilib:',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (shifts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'Bu günə təsdiqlənmiş növbəniz yoxdur.',
                  style: TextStyle(color: context.mutedText),
                ),
              )
            else
              ...shifts.map((s) {
                final room = state.roomById(s.roomId);
                final roomColor = room != null
                    ? Color(state.roomColorForCurrentUser(room))
                    : AppColors.primaryBlue;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isConflict
                        ? AppColors.redSoft.withValues(alpha: 0.55)
                        : roomColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isConflict
                          ? AppColors.red.withValues(alpha: 0.5)
                          : roomColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      RoomIconTile(
                        iconKey: room?.iconKey ?? 'medical',
                        size: 42,
                        imageBase64: room?.roomImageBase64,
                        avatar: state.avatarById(room?.avatarId),
                        borderColorValue: room != null
                            ? state.roomColorForCurrentUser(room)
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  margin: const EdgeInsets.only(right: 6),
                                  decoration: BoxDecoration(
                                    color: roomColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    room?.name ?? 'Otaq',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: roomColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              '${s.shiftKind.label} • ${s.startTime} - ${s.endTime}',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            if (room != null)
                              Text(
                                room.hospitalName,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.mutedText,
                                ),
                              ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          Navigator.pop(ctx);
                          if (v == 'open' && room != null) {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    RoomDetailScreen(roomId: room.id),
                              ),
                            );
                          } else if (v == 'absent') {
                            state.reportAbsence(s.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'Gələ bilməmə barədə otaq sahibinə və iştirakçılara xəbər verildi.'),
                              ),
                            );
                          } else if (v == 'replace') {
                            state.requestShiftReplacement(s.id).then((err) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(err ??
                                      'Əvəzetmə sorğusu otaq sahibinə və bütün iştirakçılara göndərildi! İlk qəbul edən növbəni avtomatik alacaq.'),
                                ),
                              );
                            });
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'open', child: Text('Otağa keç')),
                          PopupMenuItem(
                            value: 'replace',
                            child: Text(
                              'Əvəz edən axtarıram',
                              style: TextStyle(
                                color: AppColors.amberCard,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'absent',
                            child: Text('Gələ bilmirəm',
                                style: TextStyle(color: AppColors.red)),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  void _showPersonalColorPickerSheet(BuildContext context) {
    final state = context.read<AppState>();
    final joinedRooms = state.myRooms();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer<AppState>(
        builder: (ctx, st, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Şəxsi Otaq Rəngləri (Mənim növbələrim)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Seçdiyiniz rəng yalnız sizin "Növbələrim" təqviminizdə tətbiq olunur.',
                  style: TextStyle(fontSize: 12.5, color: context.mutedText),
                ),
                const SizedBox(height: 14),
                if (joinedRooms.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Hələ qoşulduğunuz otaq yoxdur.'),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: joinedRooms.map((r) {
                        final currentVal = st.roomColorForCurrentUser(r);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Color(currentVal).withValues(alpha: 0.5),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: Color(currentVal),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      r.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: kRoomColorPalette.map((cv) {
                                  final selected = cv == currentVal;
                                  return GestureDetector(
                                    onTap: () => st.setUserRoomColor(r.id, cv),
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: Color(cv),
                                        shape: BoxShape.circle,
                                        border: selected
                                            ? Border.all(
                                                color: context.primaryText,
                                                width: 2.5,
                                              )
                                            : null,
                                      ),
                                      child: selected
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 15,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openAlarmEditorDialog(
    BuildContext context,
    AppState state, {
    PersonalShiftAlarm? editing,
  }) {
    final joinedRooms = state.myRooms();
    String scopeKey = editing?.scopeKey ?? 'all';
    if (scopeKey != 'all' && !joinedRooms.any((r) => r.id == scopeKey)) {
      scopeKey = 'all';
    }
    int daysBefore = editing?.daysBefore ?? 0;
    int hoursBefore = editing?.hoursBefore ?? 5;
    final labelCtrl = TextEditingController(text: editing?.label ?? '');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(editing == null
              ? 'Yeni şəxsi alarm əlavə et'
              : 'Alarmı redaktə et'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Alarm adı (opsional)',
                    hintText: 'Məs: Hazırlıq, Çıxış vaxtı...',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: scopeKey,
                  decoration: const InputDecoration(labelText: 'Otaq seçimi'),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Bütün otaqlar'),
                    ),
                    ...joinedRooms.map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(r.name),
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDlg(() => scopeKey = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: daysBefore,
                        decoration: const InputDecoration(
                            labelText: 'Gün əvvəl (0 daxil)'),
                        items: List.generate(
                          31,
                          (i) => DropdownMenuItem(
                            value: i,
                            child: Text('$i gün'),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) setDlg(() => daysBefore = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: hoursBefore,
                        decoration:
                            const InputDecoration(labelText: 'Saat əvvəl'),
                        items: List.generate(
                          24,
                          (i) => DropdownMenuItem(
                            value: i,
                            child: Text('$i saat'),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) setDlg(() => hoursBefore = v);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Ləğv et'),
            ),
            ElevatedButton(
              onPressed: () {
                final alarm = PersonalShiftAlarm(
                  id: editing?.id ??
                      'pa_${DateTime.now().millisecondsSinceEpoch}_${scopeKey.hashCode & 0xFFF}',
                  scopeKey: scopeKey,
                  daysBefore: daysBefore,
                  hoursBefore: hoursBefore,
                  label: labelCtrl.text.trim(),
                  enabled: editing?.enabled ?? true,
                );
                state.upsertPersonalAlarm(alarm);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      editing == null
                          ? 'Alarm əlavə edildi: ${alarm.displayOffset}'
                          : 'Alarm yeniləndi: ${alarm.displayOffset}',
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
              child: const Text('Yadda saxla'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPersonalAlarmSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer<AppState>(
        builder: (ctx, st, _) {
          final user = st.currentUser;
          if (user == null) return const SizedBox.shrink();
          final alarms = user.personalAlarms;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                18,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.alarm_rounded,
                            color: AppColors.primaryBlue),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Şəxsi Növbə Alarmları',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Switch(
                          value: user.personalAlarmsEnabled,
                          activeTrackColor: AppColors.teal,
                          onChanged: (v) =>
                              st.togglePersonalAlarmsEnabled(v),
                        ),
                      ],
                    ),
                    Text(
                      'Hər otaq üçün fərqli və ya eyni otaq üçün birdən çox müstəqil alarm (məs., həm 1 gün əvvəl, həm 5 saat əvvəl) əlavə edib idarə edə bilərsiniz.',
                      style: TextStyle(fontSize: 12, color: context.mutedText),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            _openAlarmEditorDialog(context, st),
                        icon: const Icon(Icons.add_alarm_rounded, size: 18),
                        label: const Text('Yeni alarm əlavə et'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (alarms.isEmpty)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.softBorder),
                        ),
                        child: Text(
                          'Hələ şəxsi alarm qurulmayıb. İstədiyiniz qədər alarm əlavə edə bilərsiniz.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.mutedText,
                          ),
                        ),
                      )
                    else ...[
                      Text(
                        'Qurulmuş şəxsi alarmlar (${alarms.length}):',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...alarms.map((alarm) {
                        final scopeLabel = alarm.scopeKey == 'all'
                            ? 'Bütün otaqlar'
                            : (st.roomById(alarm.scopeKey)?.name ??
                                alarm.scopeKey);
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: context.cardBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: alarm.enabled
                                  ? AppColors.teal.withValues(alpha: 0.45)
                                  : context.softBorder,
                            ),
                          ),
                          child: Row(
                            children: [
                              Switch(
                                value: alarm.enabled,
                                activeTrackColor: AppColors.teal,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onChanged: (v) =>
                                    st.togglePersonalAlarm(alarm.id, v),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      alarm.label.isNotEmpty
                                          ? '${alarm.label} • $scopeLabel'
                                          : scopeLabel,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                        color: alarm.enabled
                                            ? context.primaryText
                                            : context.mutedText,
                                      ),
                                    ),
                                    Text(
                                      alarm.displayOffset,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: context.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Redaktə et',
                                icon: const Icon(Icons.edit_outlined, size: 19),
                                onPressed: () => _openAlarmEditorDialog(
                                  context,
                                  st,
                                  editing: alarm,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Sil',
                                icon: const Icon(Icons.delete_outline,
                                    size: 19, color: AppColors.red),
                                onPressed: () =>
                                    st.deletePersonalAlarm(alarm.id),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final joinedRooms = state.myRooms();
    final shifts = state.myShiftsForMonth(_year, _month);
    final conflicts = state.conflictsForMonth(_year, _month);
    final daysCount = AzDates.daysInMonth(_year, _month);
    final firstWeekday = DateTime(_year, _month, 1).weekday; // 1=Mon..7=Sun

    final byDay = <int, List<ShiftAssignment>>{};
    for (final s in shifts) {
      byDay.putIfAbsent(s.day, () => []).add(s);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Növbələrim'),
        actions: [
          IconButton(
            tooltip: 'Şəxsi otaq rəngləri',
            icon: const Icon(Icons.palette_outlined),
            onPressed: () => _showPersonalColorPickerSheet(context),
          ),
          IconButton(
            tooltip: 'Şəxsi növbə alarmları',
            icon: const Icon(Icons.alarm_rounded),
            onPressed: () => _showPersonalAlarmSheet(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          // Month navigator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => _shiftMonth(-1),
                ),
                Expanded(
                  child: Text(
                    AzDates.monthYear(_year, _month),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: context.primaryText,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => _shiftMonth(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (conflicts.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.redSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.red.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: AppColors.red),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${conflicts.length} gündə növbə toqquşması var! Qırmızı dairəli günə toxunaraq ətraflı baxın.',
                      style: const TextStyle(
                        color: AppColors.red,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Unified Calendar Grid
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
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
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 1,
                  ),
                  itemCount: (firstWeekday - 1) + daysCount,
                  itemBuilder: (_, idx) {
                    if (idx < firstWeekday - 1) return const SizedBox.shrink();
                    final day = idx - (firstWeekday - 1) + 1;
                    final wd = DateTime(_year, _month, day).weekday;
                    final isSat = wd == DateTime.saturday;
                    final isSun = wd == DateTime.sunday;
                    final dayShifts = byDay[day] ?? [];
                    final isConflict = conflicts.containsKey(day);
                    final isSelected = _selectedDay == day;
                    final hasShift = dayShifts.isNotEmpty;
                    final primaryRoom = hasShift
                        ? state.roomById(dayShifts.first.roomId)
                        : null;
                    final primaryColor = primaryRoom != null
                        ? Color(state.roomColorForCurrentUser(primaryRoom))
                        : AppColors.primaryBlue;

                    Border? cellBorder;
                    if (isConflict) {
                      cellBorder = Border.all(color: AppColors.red, width: 2.8);
                    } else if (isSat) {
                      // 6th day (Saturday): YELLOW border
                      cellBorder = Border.all(
                          color: const Color(0xFFEAB308), width: 2.0);
                    } else if (isSun) {
                      // 7th day (Sunday): RED border
                      cellBorder = Border.all(
                          color: const Color(0xFFDC2626), width: 2.0);
                    } else if (hasShift && !isSelected) {
                      cellBorder = Border.all(
                        color: primaryColor.withValues(alpha: 0.5),
                        width: 1.2,
                      );
                    }

                    return InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        setState(() => _selectedDay = day);
                        _showDaySheet(context, day, dayShifts, isConflict);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isConflict
                              ? AppColors.redSoft
                              : isSelected
                                  ? primaryColor
                                  : hasShift
                                      ? primaryColor.withValues(alpha: 0.16)
                                      : Colors.transparent,
                          border: cellBorder,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$day',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: (hasShift || isConflict)
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: isConflict
                                    ? AppColors.red
                                    : isSelected
                                        ? Colors.white
                                        : hasShift
                                            ? primaryColor
                                            : context.primaryText,
                              ),
                            ),
                            if (hasShift)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: dayShifts.take(3).map((ds) {
                                    final r = state.roomById(ds.roomId);
                                    final dotColor = isSelected
                                        ? Colors.white
                                        : (r != null
                                            ? Color(
                                                state.roomColorForCurrentUser(r))
                                            : AppColors.primaryBlue);
                                    return Container(
                                      margin: const EdgeInsets.symmetric(
                                          horizontal: 1),
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: isConflict
                                            ? AppColors.red
                                            : dotColor,
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      'Otaq rəngləri (dəyişmək üçün toxunun)',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: context.mutedText,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: () => _showPersonalColorPickerSheet(context),
                      child: const Text(
                        'Fərdiləşdir',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    ...joinedRooms.map(
                      (r) => GestureDetector(
                        onTap: () => _showPersonalColorPickerSheet(context),
                        child: _LegendDot(
                          color: Color(state.roomColorForCurrentUser(r)),
                          label: r.name,
                        ),
                      ),
                    ),
                    const _LegendDot(
                      color: Color(0xFFEAB308),
                      label: 'Şənbə',
                    ),
                    const _LegendDot(
                      color: Color(0xFFDC2626),
                      label: 'Bazar',
                    ),
                    const _LegendDot(
                      color: AppColors.purple,
                      label: 'Xüsusi gün',
                    ),
                    const _LegendDot(
                      color: AppColors.red,
                      label: 'Toqquşma (qırmızı dairə)',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Summary & Shift list
          Row(
            children: [
              Expanded(
                child: Text(
                  'Təsdiqlənmiş növbələr (${shifts.length})',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: context.primaryText,
                  ),
                ),
              ),
              Text(
                '${shifts.where((s) => s.isWeekend).length} h.s. • ${shifts.where((s) => s.isSpecialDay).length} xüs.',
                style: TextStyle(
                  fontSize: 12,
                  color: context.mutedText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (shifts.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.softBorder),
              ),
              child: Text(
                'Bu ay üçün təsdiqlənmiş növbə yoxdur.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.mutedText),
              ),
            )
          else
            ...shifts.map((s) {
              final room = state.roomById(s.roomId);
              final roomColor = room != null
                  ? Color(state.roomColorForCurrentUser(room))
                  : AppColors.primaryBlue;
              final isConflict = conflicts.containsKey(s.day);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isConflict
                        ? AppColors.red
                        : roomColor.withValues(alpha: 0.45),
                    width: isConflict ? 1.6 : 1.2,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 5,
                      height: 40,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: isConflict ? AppColors.red : roomColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    RoomIconTile(
                      iconKey: room?.iconKey ?? 'medical',
                      size: 40,
                      imageBase64: room?.roomImageBase64,
                      avatar: state.avatarById(room?.avatarId),
                      borderColorValue: room != null
                          ? state.roomColorForCurrentUser(room)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${AzDates.dayMonth(s.month, s.day)} • ${room?.name ?? 'Otaq'}',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: isConflict ? AppColors.red : roomColor,
                            ),
                          ),
                          Text(
                            '${s.startTime} - ${s.endTime} • ${s.shiftKind.label}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isConflict)
                      const Icon(Icons.error_rounded, color: AppColors.red),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: context.mutedText),
        ),
      ],
    );
  }
}
