import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';

/// Real-time Room Owner tracking screen for "Növbəni xatırlat" settings,
/// participant confirmations, "Digərləri ilə paylaş", and replacement responses.
class ShiftReminderTrackerScreen extends StatefulWidget {
  final String roomId;
  const ShiftReminderTrackerScreen({super.key, required this.roomId});

  @override
  State<ShiftReminderTrackerScreen> createState() =>
      _ShiftReminderTrackerScreenState();
}

class _ShiftReminderTrackerScreenState
    extends State<ShiftReminderTrackerScreen> {
  bool _enabled = false;
  int _hoursBefore = 2;
  bool _useExactTime = false;
  DateTime? _exactAt;
  bool _initializedFromRoom = false;
  bool _busy = false;

  Future<void> _pickExactDateTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _exactAt ?? now.add(const Duration(hours: 2)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _exactAt ?? now.add(const Duration(hours: 2)),
      ),
    );
    if (pickedTime == null || !mounted) return;
    setState(() {
      _exactAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
      _useExactTime = true;
    });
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

    if (!_initializedFromRoom) {
      _enabled = room.reminderEnabled;
      _hoursBefore = room.reminderHoursBefore;
      _exactAt = room.reminderExactAt;
      _useExactTime = room.reminderExactAt != null;
      _initializedFromRoom = true;
    }

    final reminders = state.remindersForRoom(room.id);
    final isOwnerOrMod =
        room.isOwnerOrModerator(state.currentUserId ?? '') ||
            state.isCurrentAdmin;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            const Text('Növbəni xatırlat və İzləmə',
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
            if (isOwnerOrMod) ...[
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
                            'Xatırlatma vaxtını təyin et',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: context.primaryText,
                            ),
                          ),
                        ),
                        Switch(
                          value: _enabled,
                          activeTrackColor: AppColors.teal,
                          onChanged: (v) => setState(() => _enabled = v),
                        ),
                      ],
                    ),
                    Text(
                      'Təyin edilmiş vaxtda tətbiq kilidli / bağlı olsa belə səsli və vizual bildiriş göndərilir.',
                      style: TextStyle(fontSize: 12, color: context.mutedText),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(
                                child: Text('Növbədən əvvəl',
                                    style: TextStyle(fontSize: 12))),
                            selected: !_useExactTime,
                            onSelected: (_) =>
                                setState(() => _useExactTime = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(
                                child: Text('Konkret gün/saat',
                                    style: TextStyle(fontSize: 12))),
                            selected: _useExactTime,
                            onSelected: (_) =>
                                setState(() => _useExactTime = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (!_useExactTime)
                      DropdownButtonFormField<int>(
                        initialValue: [1, 2, 3, 6, 12, 24, 48]
                                .contains(_hoursBefore)
                            ? _hoursBefore
                            : 2,
                        decoration: const InputDecoration(
                          labelText: 'Növbədən neçə saat/gün əvvəl?',
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 1, child: Text('1 saat əvvəl')),
                          DropdownMenuItem(
                              value: 2, child: Text('2 saat əvvəl')),
                          DropdownMenuItem(
                              value: 3, child: Text('3 saat əvvəl')),
                          DropdownMenuItem(
                              value: 6, child: Text('6 saat əvvəl')),
                          DropdownMenuItem(
                              value: 12, child: Text('12 saat əvvəl')),
                          DropdownMenuItem(
                              value: 24, child: Text('1 gün (24 saat) əvvəl')),
                          DropdownMenuItem(
                              value: 48, child: Text('2 gün (48 saat) əvvəl')),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _hoursBefore = v);
                        },
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: _pickExactDateTime,
                        icon: const Icon(Icons.event_rounded),
                        label: Text(
                          _exactAt == null
                              ? 'Gün və saat seçin'
                              : '${AzDates.fullNumeric(_exactAt!)} • ${_exactAt!.hour.toString().padLeft(2, '0')}:${_exactAt!.minute.toString().padLeft(2, '0')}',
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 46),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _busy
                                ? null
                                : () async {
                                    setState(() => _busy = true);
                                    final err = await state
                                        .updateRoomReminderSettings(
                                      roomId: room.id,
                                      enabled: _enabled,
                                      hoursBefore: _hoursBefore,
                                      exactAt: _useExactTime ? _exactAt : null,
                                    );
                                    if (!mounted) return;
                                    setState(() => _busy = false);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(err ??
                                            'Xatırlatma ayarları yadda saxlanıldı!'),
                                      ),
                                    );
                                  },
                            icon: const Icon(Icons.save_rounded, size: 17),
                            label: const Text('Yadda saxla',
                                style: TextStyle(fontSize: 13)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              minimumSize: const Size(0, 44),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _busy
                                ? null
                                : () async {
                                    setState(() => _busy = true);
                                    final res = await state
                                        .sendRoomRemindersNow(room.id);
                                    if (!mounted) return;
                                    setState(() => _busy = false);
                                    final msg = res != null &&
                                            res.startsWith('Sent:')
                                        ? '${res.substring(5)} iştirakçıya xatırlatma göndərildi!'
                                        : (res ?? 'Göndərildi.');
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(msg)),
                                    );
                                  },
                            icon: const Icon(Icons.send_rounded, size: 17),
                            label: const Text('İndi göndər',
                                style: TextStyle(fontSize: 13)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.teal,
                              minimumSize: const Size(0, 44),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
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
                      if (isOwnerOrMod &&
                          rec.status == 'cant_come' &&
                          !rec.sharedWithOthers) ...[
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
