import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';

/// Exclusively Room Owner tracking & reminder rules management screen.
/// Supports multiple custom reminder offsets per room (add/edit/delete),
/// "İndi göndər", "Digərləri ilə paylaş", and real-time response tracking.
class ShiftReminderTrackerScreen extends StatefulWidget {
  final String roomId;
  const ShiftReminderTrackerScreen({super.key, required this.roomId});

  @override
  State<ShiftReminderTrackerScreen> createState() =>
      _ShiftReminderTrackerScreenState();
}

class _ShiftReminderTrackerScreenState
    extends State<ShiftReminderTrackerScreen> {
  static const _uuid = Uuid();
  bool _busy = false;

  void _openRuleDialog(AppState state, Room room, {RoomReminderRule? editing}) {
    var useExact = editing?.exactAt != null;
    var daysBefore = editing?.daysBefore ?? 0;
    var hoursBefore = editing?.hoursBefore ?? 5;
    DateTime? exactAt = editing?.exactAt;
    final labelCtrl = TextEditingController(text: editing?.label ?? '');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(editing == null
              ? 'Yeni xatırlatma qaydası'
              : 'Xatırlatma qaydasını redaktə et'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Ad / qeyd (opsional)',
                    hintText: 'Məs: 5 saat öncə alarmı',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(
                          child: Text('Növbədən əvvəl',
                              style: TextStyle(fontSize: 12)),
                        ),
                        selected: !useExact,
                        onSelected: (_) => setDlg(() => useExact = false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(
                          child: Text('Konkret tarix',
                              style: TextStyle(fontSize: 12)),
                        ),
                        selected: useExact,
                        onSelected: (_) => setDlg(() => useExact = true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!useExact) ...[
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: daysBefore,
                          decoration: const InputDecoration(labelText: 'Gün əvvəl'),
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
                  const SizedBox(height: 8),
                  Text(
                    daysBefore == 0 && hoursBefore == 0
                        ? 'Qeyd: 0 gün 0 saat — növbə başlayan anda bildiriş gedəcək.'
                        : 'Növbədən ${daysBefore > 0 ? '$daysBefore gün ' : ''}$hoursBefore saat əvvəl xatırlatma göndəriləcək.',
                    style: TextStyle(fontSize: 11.5, color: context.mutedText),
                  ),
                ] else
                  OutlinedButton.icon(
                    onPressed: () async {
                      final now = DateTime.now();
                      final d = await showDatePicker(
                        context: ctx,
                        initialDate: exactAt ?? now.add(const Duration(days: 1)),
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 365)),
                      );
                      if (d == null || !ctx.mounted) return;
                      final t = await showTimePicker(
                        context: ctx,
                        initialTime: TimeOfDay.fromDateTime(
                          exactAt ?? now.add(const Duration(hours: 2)),
                        ),
                      );
                      if (t == null) return;
                      setDlg(() {
                        exactAt = DateTime(d.year, d.month, d.day, t.hour, t.minute);
                      });
                    },
                    icon: const Icon(Icons.event_rounded),
                    label: Text(
                      exactAt == null
                          ? 'Tarix və saat seçin'
                          : '${AzDates.fullNumeric(exactAt!)} • ${exactAt!.hour.toString().padLeft(2, '0')}:${exactAt!.minute.toString().padLeft(2, '0')}',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 46),
                    ),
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
                if (useExact && exactAt == null) return;
                final newRule = RoomReminderRule(
                  id: editing?.id ?? 'rr_${_uuid.v4().substring(0, 8)}',
                  label: labelCtrl.text.trim(),
                  daysBefore: useExact ? 0 : daysBefore,
                  hoursBefore: useExact ? 0 : hoursBefore,
                  exactAt: useExact ? exactAt : null,
                );
                final next = List<RoomReminderRule>.from(room.reminderRules);
                final idx = next.indexWhere((r) => r.id == newRule.id);
                if (idx >= 0) {
                  next[idx] = newRule;
                } else {
                  next.add(newRule);
                }
                state.updateRoomReminderRules(room.id, next);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(editing == null
                        ? 'Xatırlatma qaydası əlavə edildi!'
                        : 'Xatırlatma qaydası yeniləndi!'),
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

  void _deleteRule(AppState state, Room room, String ruleId) {
    final next = room.reminderRules.where((r) => r.id != ruleId).toList();
    state.updateRoomReminderRules(room.id, next);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Xatırlatma qaydası silindi.')),
    );
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'confirmed':
        return 'Gələ biləcək (təsdiqləndi)';
      case 'cant_come':
        return 'Gələ bilməyəcək';
      case 'shared':
        return 'Digərləri ilə paylaşılıb';
      case 'replaced':
        return 'Avtomatik dəyişdirildi';
      default:
        return 'Cavab gözləyir';
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'confirmed':
      case 'replaced':
        return AppColors.green;
      case 'cant_come':
        return AppColors.red;
      case 'shared':
        return AppColors.primaryBlue;
      default:
        return AppColors.amberCard;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final room = state.roomById(widget.roomId);
    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Növbəni xatırlat')),
        body: const Center(child: Text('Otaq tapılmadı.')),
      );
    }

    // STRICTLY room owner (or Head Admin) only!
    final isOwnerOnly =
        room.ownerId == state.currentUserId || state.isCurrentAdmin;
    if (!isOwnerOnly) {
      return Scaffold(
        appBar: AppBar(title: const Text('Növbəni xatırlat')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Otaq daxili xatırlatma vaxtlarını yalnız otaq sahibi görə, əlavə edə, redaktə edə və ya silə bilər.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final reminders = state.remindersForRoom(room.id);
    final rules = room.reminderRules;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            const Text('Otaq Sahibi — Xatırlatmalar',
                style: TextStyle(fontSize: 16.5)),
            Text(
              room.name,
              style: TextStyle(fontSize: 11.5, color: context.mutedText),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => state.refreshFromServer(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
          children: [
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
                      const Icon(Icons.alarm_rounded,
                          color: AppColors.primaryBlue, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Avtomatik xatırlatma vaxtları',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: context.primaryText,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _openRuleDialog(state, room),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Əlavə et',
                            style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Bu panel yalnız otaq sahibində görünür. Eyni növbə üçün birdən çox vaxt (məsələn, həm 1 gün öncə, həm 5 saat öncə) təyin edə bilərsiniz.',
                    style: TextStyle(fontSize: 12, color: context.mutedText),
                  ),
                  const SizedBox(height: 12),
                  if (rules.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: context.isDark
                            ? const Color(0xFF141D2E)
                            : const Color(0xFFF3F6FB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Hələ xatırlatma qaydası əlavə edilməyib. Yuxarıdakı "Əlavə et" düyməsi ilə vaxt təyin edin.',
                        style:
                            TextStyle(fontSize: 12.5, color: context.mutedText),
                      ),
                    )
                  else
                    ...rules.map((rule) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: context.tintBlueBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primaryBlue.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.notifications_active_outlined,
                                color: AppColors.primaryBlue, size: 19),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rule.displayLabel,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (rule.exactAt == null)
                                    Text(
                                      'Növbədən ${rule.daysBefore > 0 ? '${rule.daysBefore} gün ' : ''}${rule.hoursBefore} saat öncə',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: context.mutedText,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Redaktə et',
                              icon: const Icon(Icons.edit_outlined, size: 19),
                              onPressed: () =>
                                  _openRuleDialog(state, room, editing: rule),
                            ),
                            IconButton(
                              tooltip: 'Sil',
                              icon: const Icon(Icons.delete_outline,
                                  size: 19, color: AppColors.red),
                              onPressed: () => _deleteRule(state, room, rule.id),
                            ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _busy
                          ? null
                          : () async {
                              setState(() => _busy = true);
                              final res =
                                  await state.sendRoomRemindersNow(room.id);
                              if (!mounted) return;
                              setState(() => _busy = false);
                              final msg =
                                  res != null && res.startsWith('Sent:')
                                      ? '${res.substring(5)} iştirakçıya xatırlatma göndərildi!'
                                      : (res ?? 'Göndərildi.');
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(msg)),
                              );
                            },
                      icon: const Icon(Icons.send_rounded, size: 17),
                      label: const Text('Bütün aktiv növbətçilərə indi göndər',
                          style: TextStyle(fontSize: 13)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        minimumSize: const Size(0, 44),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Real vaxtda cavablar və əvəzetmələr (${reminders.length})',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: context.primaryText,
              ),
            ),
            const SizedBox(height: 8),
            if (reminders.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: context.softBorder),
                ),
                child: Text(
                  'Hələ aktiv xatırlatma və ya əvəzetmə sorğusu yoxdur.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.mutedText),
                ),
              )
            else
              ...reminders.map((rec) {
                final orig = state.userById(rec.originalUserId);
                final repl = rec.acceptedByUserId != null
                    ? state.userById(rec.acceptedByUserId!)
                    : null;
                final sColor = _statusColor(rec.status);
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: sColor.withValues(alpha: 0.45)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${AzDates.fullNumeric(rec.shiftDate)} • ${rec.shiftLabel}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          StatusPill(
                            text: _statusLabel(rec.status),
                            bgColor: sColor.withValues(alpha: 0.14),
                            textColor: sColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Əsas növbətçi: ${orig?.fullName ?? rec.originalUserId}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.primaryText,
                        ),
                      ),
                      if (repl != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Əvəz edən (avtomatik keçdi): ${repl.fullName}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.green,
                            ),
                          ),
                        ),
                      if (rec.status == 'cant_come' && !rec.sharedWithOthers) ...[
                        const SizedBox(height: 10),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final err =
                                await state.shareReminderWithOthers(rec.id);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(err ??
                                    'Sorğu otaqdakı digər iştirakçılara göndərildi!'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.share_rounded, size: 17),
                          label: const Text('Digərləri ilə paylaş'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryBlue,
                            minimumSize: const Size(double.infinity, 42),
                          ),
                        ),
                      ],
                      const Divider(height: 18),
                      const Text(
                        'Bütün iştirakçıların cavabları:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...room.memberIds.map((mid) {
                        final u = state.userById(mid);
                        final resp = rec.responses[mid];
                        final respTimeStr = rec.responseTimes[mid];
                        final dt = respTimeStr != null
                            ? DateTime.tryParse(respTimeStr)
                            : null;
                        final pillText = resp == 'coming'
                            ? 'Gələ biləcək'
                            : resp == 'cant_come'
                                ? 'Gələ bilməyəcək'
                                : 'Gözləyir';
                        final pillColor = resp == 'coming'
                            ? AppColors.green
                            : resp == 'cant_come'
                                ? AppColors.red
                                : context.mutedText;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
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
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      u?.fullName ?? mid,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (dt != null)
                                      Text(
                                        AzDates.relativeTime(dt),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: context.mutedText,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              StatusPill(
                                text: pillText,
                                bgColor: pillColor.withValues(alpha: 0.14),
                                textColor: pillColor,
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
