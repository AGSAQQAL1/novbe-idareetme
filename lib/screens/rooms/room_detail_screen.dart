import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/export_service.dart';
import '../../services/scheduler.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';

class RoomDetailScreen extends StatefulWidget {
  final String roomId;
  final bool isInvisibleAdmin;

  const RoomDetailScreen({
    super.key,
    required this.roomId,
    this.isInvisibleAdmin = false,
  });

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    final next = DateTime(DateTime.now().year, DateTime.now().month + 1, 1);
    _year = next.year;
    _month = next.month;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _shiftMonth(int delta) {
    final d = DateTime(_year, _month + delta, 1);
    setState(() {
      _year = d.year;
      _month = d.month;
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final room = state.roomById(widget.roomId);
    final user = state.currentUser;
    if (room == null || user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Otaq')),
        body: const Center(child: Text('Otaq tapılmadı.')),
      );
    }

    final isOwnerOrMod = room.isOwnerOrModerator(user.id);
    final isOwner = room.ownerId == user.id;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(room.name, style: const TextStyle(fontSize: 17.5)),
            Text(
              '${room.hospitalName} • ${room.shiftKind.shortLabel}',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: context.mutedText,
              ),
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primaryBlue,
          indicatorColor: AppColors.primaryBlue,
          tabs: const [
            Tab(text: 'Elanlar'),
            Tab(text: 'Cədvəl & Bölgü'),
            Tab(text: 'İştirakçılar'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (widget.isInvisibleAdmin)
            Container(
              width: double.infinity,
              color: AppColors.purple.withValues(alpha: 0.14),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: const Row(
                children: [
                  Icon(Icons.visibility_off_rounded,
                      size: 16, color: AppColors.purple),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Görünməz Admin rejimi aktivdir — heç bir iştirakçıya xəbərdarlıq göndərilmədi.',
                      style: TextStyle(
                        color: AppColors.purple,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _AnnouncementsTab(
                  room: room,
                  canManage: isOwnerOrMod,
                  year: _year,
                  month: _month,
                ),
                _ScheduleTab(
                  room: room,
                  year: _year,
                  month: _month,
                  onShiftMonth: _shiftMonth,
                  canManage: isOwnerOrMod,
                  isInvisibleAdmin: widget.isInvisibleAdmin,
                  onToast: _toast,
                ),
                _MembersTab(
                  room: room,
                  isOwner: isOwner,
                  canManage: isOwnerOrMod,
                  onToast: _toast,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 1: ELANLAR + RƏYLƏR + YENİ AYIN NÖVBƏ ELANI
// ============================================================================

class _AnnouncementsTab extends StatelessWidget {
  final Room room;
  final bool canManage;
  final int year;
  final int month;

  const _AnnouncementsTab({
    required this.room,
    required this.canManage,
    required this.year,
    required this.month,
  });

  void _showNewAnnouncementDialog(
    BuildContext context, {
    bool isMonthly = false,
    Announcement? editing,
  }) {
    final titleCtrl = TextEditingController(
      text: editing?.title ??
          (isMonthly ? '${AzDates.monthYear(year, month)} növbə cədvəli elanı' : ''),
    );
    final bodyCtrl = TextEditingController(
      text: editing?.body ??
          (isMonthly
              ? 'Zəhmət olmasa ${AzDates.monthYear(year, month)} üçün "Çıxa bilirəm" / "Çıxa bilmirəm" seçimlərinizi və maksimal növbə limitinizi qeyd edin.'
              : ''),
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          editing != null
              ? 'Elanı redaktə et'
              : isMonthly
                  ? 'Yeni ayın növbə elanı'
                  : 'Yeni mətn elanı',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Başlıq'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Mətn'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Ləğv et'),
          ),
          ElevatedButton(
            onPressed: () {
              final st = context.read<AppState>();
              if (titleCtrl.text.trim().isEmpty) return;
              if (editing != null) {
                st.updateAnnouncement(
                  editing.id,
                  title: titleCtrl.text,
                  body: bodyCtrl.text,
                );
              } else {
                st.createAnnouncement(
                  roomId: room.id,
                  title: titleCtrl.text,
                  body: bodyCtrl.text,
                  isMonthlySchedule: isMonthly,
                  targetYear: isMonthly ? year : null,
                  targetMonth: isMonthly ? month : null,
                );
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
            child: Text(editing != null ? 'Yadda saxla' : 'Dərc et'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final items = state.announcementsForRoom(room.id);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (canManage) ...[
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showNewAnnouncementDialog(context),
                  icon: const Icon(Icons.campaign_outlined, size: 18),
                  label: const Text('Yeni elan', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () =>
                      _showNewAnnouncementDialog(context, isMonthly: true),
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: const Text('Yeni ay elanı', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 50),
            child: Center(
              child: Text(
                'Bu otaqda hələ elan yoxdur.',
                style: TextStyle(color: context.mutedText),
              ),
            ),
          )
        else
          ...items.map(
            (ann) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _AnnouncementCard(
                announcement: ann,
                canManage: canManage,
                onEdit: () =>
                    _showNewAnnouncementDialog(context, editing: ann),
              ),
            ),
          ),
      ],
    );
  }
}

class _AnnouncementCard extends StatefulWidget {
  final Announcement announcement;
  final bool canManage;
  final VoidCallback onEdit;

  const _AnnouncementCard({
    required this.announcement,
    required this.canManage,
    required this.onEdit,
  });

  @override
  State<_AnnouncementCard> createState() => _AnnouncementCardState();
}

class _AnnouncementCardState extends State<_AnnouncementCard> {
  final _commentCtrl = TextEditingController();
  bool _showComments = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ann = widget.announcement;
    final author = state.userById(ann.authorId);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ann.isPinned
              ? AppColors.amber.withValues(alpha: 0.6)
              : context.softBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AvatarBadge(initials: author?.initials ?? 'İ', size: 32),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author?.fullName ?? 'Otaq sahibi',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: context.primaryText,
                      ),
                    ),
                    Text(
                      AzDates.relativeTime(ann.createdAt),
                      style: TextStyle(fontSize: 11.5, color: context.mutedText),
                    ),
                  ],
                ),
              ),
              if (ann.isPinned)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.push_pin_rounded,
                      size: 18, color: AppColors.amber),
                ),
              if (widget.canManage)
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'pin') {
                      state.togglePinAnnouncement(ann.id);
                    } else if (v == 'edit') {
                      widget.onEdit();
                    } else if (v == 'delete') {
                      state.deleteAnnouncement(ann.id);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'pin',
                      child: Text(ann.isPinned ? 'Bərkitməni aç' : 'Başa bərkid'),
                    ),
                    const PopupMenuItem(value: 'edit', child: Text('Redaktə et')),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Sil', style: TextStyle(color: AppColors.red)),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (ann.isMonthlySchedule) ...[
            StatusPill(
              text: 'Yeni ayın növbə elanı',
              bgColor: AppColors.tealSurface,
              textColor: AppColors.teal,
            ),
            const SizedBox(height: 6),
          ],
          Text(
            ann.title,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: context.primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ann.body,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: context.mutedText,
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => setState(() => _showComments = !_showComments),
            child: Row(
              children: [
                Icon(Icons.chat_bubble_outline_rounded,
                    size: 16, color: context.mutedText),
                const SizedBox(width: 6),
                Text(
                  '${ann.comments.length} rəy',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryBlue,
                  ),
                ),
                const Spacer(),
                Icon(
                  _showComments
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: context.mutedText,
                ),
              ],
            ),
          ),
          if (_showComments) ...[
            const Divider(height: 18),
            ...ann.comments.map((c) {
              final cu = state.userById(c.authorId);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AvatarBadge(initials: cu?.initials ?? 'İ', size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: context.isDark
                              ? const Color(0xFF141D2E)
                              : const Color(0xFFF3F5FA),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cu?.fullName ?? 'İştirakçı',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: context.primaryText,
                              ),
                            ),
                            Text(
                              c.body,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.primaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Rəy yazın...',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () {
                    if (_commentCtrl.text.trim().isEmpty) return;
                    state.addComment(ann.id, _commentCtrl.text);
                    _commentCtrl.clear();
                  },
                  icon: const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 2: UYĞUNLUQ, XÜSUSİ GÜNLƏR, AVTOMATİK BÖLGÜ, MANUAL DÜZƏLİŞ, EKSPORT
// ============================================================================

class _ScheduleTab extends StatelessWidget {
  final Room room;
  final int year;
  final int month;
  final ValueChanged<int> onShiftMonth;
  final bool canManage;
  final bool isInvisibleAdmin;
  final ValueChanged<String> onToast;

  const _ScheduleTab({
    required this.room,
    required this.year,
    required this.month,
    required this.onShiftMonth,
    required this.canManage,
    required this.isInvisibleAdmin,
    required this.onToast,
  });

  Future<void> _export(
    BuildContext context, {
    required bool asPdf,
    required List<ShiftAssignment> assignments,
    required List<MemberFairnessStats> stats,
  }) async {
    final state = context.read<AppState>();
    try {
      final file = asPdf
          ? await ExportService.exportPdf(
              room: room,
              year: year,
              month: month,
              assignments: assignments,
              stats: stats,
              userById: state.userById,
            )
          : await ExportService.exportCsv(
              room: room,
              year: year,
              month: month,
              assignments: assignments,
              stats: stats,
              userById: state.userById,
            );
      await ExportService.shareFile(
        file,
        '${room.name} — ${AzDates.monthYear(year, month)} növbə cədvəli',
      );
    } catch (e) {
      onToast('İxrac zamanı xəta: $e');
    }
  }

  void _manualEditDialog(BuildContext context, ShiftAssignment a) {
    final state = context.read<AppState>();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${AzDates.fullNumeric(a.date)} — İştirakçı seç',
              style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline, color: AppColors.red),
              title: const Text('Boş saxla'),
              onTap: () {
                state.manuallyAssignShift(a.id, null);
                Navigator.pop(ctx);
              },
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: room.memberIds.map((uid) {
                  final u = state.userById(uid);
                  final selected = a.userId == uid;
                  return ListTile(
                    leading: AvatarBadge(initials: u?.initials ?? 'İ', size: 32),
                    title: Text(u?.fullName ?? uid),
                    subtitle: Text(u?.specialty ?? ''),
                    trailing: selected
                        ? const Icon(Icons.check_circle_rounded,
                            color: AppColors.green)
                        : null,
                    onTap: () {
                      state.manuallyAssignShift(a.id, uid);
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _swapDialog(BuildContext context, ShiftAssignment a) {
    final state = context.read<AppState>();
    final others = room.memberIds.where((id) => id != state.currentUserId).toList();
    String? targetId = others.isNotEmpty ? others.first : null;
    final noteCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Növbə dəyişdirmə sorğusu'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${AzDates.fullNumeric(a.date)} tarixli növbə'),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: targetId,
                decoration: const InputDecoration(labelText: 'Əvəzləyəcək əməkdaş'),
                items: others
                    .map((uid) => DropdownMenuItem(
                          value: uid,
                          child: Text(state.userById(uid)?.fullName ?? uid),
                        ))
                    .toList(),
                onChanged: (v) => setDlg(() => targetId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(hintText: 'Səbəb / qeyd'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Ləğv et'),
            ),
            ElevatedButton(
              onPressed: () {
                state.createSwapRequest(
                  assignmentId: a.id,
                  toUserId: targetId,
                  note: noteCtrl.text,
                );
                Navigator.pop(ctx);
                onToast('Dəyişdirmə sorğusu otaq sahibinə göndərildi.');
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
              child: const Text('Göndər'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final uid = state.currentUserId!;
    final daysCount = AzDates.daysInMonth(year, month);
    final myAvail = state.availabilityFor(room.id, uid, year, month);
    final config = state.scheduleConfigFor(room.id, year, month);
    final assignments = state.assignmentsForRoomMonth(room.id, year, month);
    final stats = FairScheduler.computeStats(room.memberIds, assignments);
    final pendingSwaps = state.allSwaps
        .where((s) => s.roomId == room.id && s.status == SwapStatus.pending)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: [
        // Month switcher (supports past months history!)
        Container(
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
                        fontWeight: FontWeight.w700,
                        color: context.primaryText,
                      ),
                    ),
                    Text(
                      config.isPublished ? 'Dərc edilib' : 'Qaralama / Hazırlıq',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: config.isPublished
                            ? AppColors.green
                            : AppColors.amber,
                        fontWeight: FontWeight.w600,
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
        ),
        const SizedBox(height: 14),

        // Member Availability Selection Card (hidden for invisible admin inspection)
        if (!isInvisibleAdmin) ...[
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
                Text(
                  'Mənim uyğunluq seçiminim',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Günə toxunaraq "Çıxa bilirəm" (yaşıl) / "Çıxa bilmirəm" (qırmızı) seçin.',
                  style: TextStyle(fontSize: 12, color: context.mutedText),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Maks. növbə limiti:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.primaryText,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: myAvail.maxShifts > 1
                          ? () => state.setMaxShifts(
                                roomId: room.id,
                                userId: uid,
                                year: year,
                                month: month,
                                maxShifts: myAvail.maxShifts - 1,
                              )
                          : null,
                    ),
                    Text(
                      '$daysCount-dən ${myAvail.maxShifts}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: myAvail.maxShifts < daysCount
                          ? () => state.setMaxShifts(
                                roomId: room.id,
                                userId: uid,
                                year: year,
                                month: month,
                                maxShifts: myAvail.maxShifts + 1,
                              )
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(daysCount, (idx) {
                    final day = idx + 1;
                    final status = myAvail.dayStatuses[day];
                    final isWk = AzDates.isWeekend(year, month, day);
                    Color bg;
                    Color fg;
                    if (status == true) {
                      bg = AppColors.greenSoft;
                      fg = AppColors.green;
                    } else if (status == false) {
                      bg = AppColors.redSoft;
                      fg = AppColors.red;
                    } else {
                      bg = context.isDark
                          ? const Color(0xFF1E2B42)
                          : const Color(0xFFF0F3F8);
                      fg = context.primaryText;
                    }
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        final nextVal = status == true ? false : true;
                        state.setDayAvailability(
                          roomId: room.id,
                          userId: uid,
                          year: year,
                          month: month,
                          day: day,
                          canWork: nextVal,
                        );
                      },
                      child: Container(
                        width: 40,
                        height: 36,
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isWk
                                ? AppColors.amber.withValues(alpha: 0.7)
                                : Colors.transparent,
                            width: 1.2,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$day',
                          style: TextStyle(
                            color: fg,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Owner Scheduler Control Panel
        if (canManage) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.tintBlueBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Avtomatik Ədalətli Bölüşdürmə',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: context.primaryText,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Xüsusi günlər yoxdur',
                      style: TextStyle(fontSize: 13.5)),
                  value: config.noSpecialDays,
                  onChanged: (v) => state.updateScheduleConfig(
                    config.copyWith(noSpecialDays: v),
                  ),
                ),
                if (!config.noSpecialDays) ...[
                  Text(
                    'Bayram / xüsusi günləri seçin:',
                    style: TextStyle(fontSize: 12, color: context.mutedText),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: List.generate(daysCount, (idx) {
                      final d = idx + 1;
                      final active = config.specialDays.contains(d);
                      return InkWell(
                        onTap: () {
                          final list = List<int>.from(config.specialDays);
                          active ? list.remove(d) : list.add(d);
                          state.updateScheduleConfig(
                            config.copyWith(specialDays: list),
                          );
                        },
                        child: Container(
                          width: 34,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.purple
                                : context.cardBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$d',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? Colors.white
                                  : context.primaryText,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: config.staffPerShift,
                        decoration: const InputDecoration(
                          labelText: 'Növbə başına nəfər',
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: [1, 2, 3]
                            .map((v) => DropdownMenuItem(value: v, child: Text('$v nəfər')))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            state.updateScheduleConfig(
                              config.copyWith(staffPerShift: v),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: config.minRestDays,
                        decoration: const InputDecoration(
                          labelText: 'İstirahət intervalı',
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: [0, 1, 2]
                            .map((v) => DropdownMenuItem(
                                  value: v,
                                  child: Text(v == 0 ? 'Yoxdur' : '$v gün'),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) {
                            state.updateScheduleConfig(
                              config.copyWith(minRestDays: v),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    final cnt = state.remindNonRespondingMembers(
                        room.id, year, month);
                    onToast(cnt > 0
                        ? '$cnt cavab verməyən iştirakçıya xatırlatma göndərildi.'
                        : 'Bütün iştirakçılar artıq seçim edib.');
                  },
                  icon: const Icon(Icons.notifications_active_outlined, size: 17),
                  label: const Text('Cavab verməyənlərə xatırlatma göndər'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 42),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final res = state.generateFairSchedule(
                            roomId: room.id,
                            year: year,
                            month: month,
                          );
                          onToast(res.emptyDays.isEmpty
                              ? 'Ədalətli cədvəl hazırlandı! Dərc etməzdən əvvəl yoxlayın.'
                              : 'Cədvəl hazırlandı (${res.emptyDays.length} boş gün qaldı).');
                        },
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 17),
                        label: const Text('Avtomatik Böl',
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
                        onPressed: assignments.isEmpty
                            ? null
                            : () {
                                state.publishRoomSchedule(room.id, year, month);
                                onToast('Cədvəl təsdiqləndi və bütün iştirakçılara dərc edildi!');
                              },
                        icon: const Icon(Icons.check_circle_outline, size: 17),
                        label: const Text('Təsdiqlə & Dərc',
                            style: TextStyle(fontSize: 13)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Pending Swap Approvals for Owner
        if (canManage && pendingSwaps.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.amberSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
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
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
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
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Generated / Published Schedule List
        Row(
          children: [
            Expanded(
              child: Text(
                'Aylıq Növbə Cədvəli',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: context.primaryText,
                ),
              ),
            ),
            if (assignments.isNotEmpty) ...[
              TextButton.icon(
                onPressed: () => _export(context,
                    asPdf: true, assignments: assignments, stats: stats),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                label: const Text('PDF', style: TextStyle(fontSize: 12)),
              ),
              TextButton.icon(
                onPressed: () => _export(context,
                    asPdf: false, assignments: assignments, stats: stats),
                icon: const Icon(Icons.table_chart_outlined, size: 16),
                label: const Text('Excel', style: TextStyle(fontSize: 12)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        if (assignments.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.softBorder),
            ),
            child: Text(
              'Bu ay üçün hələ cədvəl yaradılmayıb.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.mutedText),
            ),
          )
        else
          ...assignments.map((a) {
            final assignedUser =
                a.userId != null ? state.userById(a.userId!) : null;
            final isMine = a.userId == uid;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: a.isEmpty
                    ? AppColors.redSoft.withValues(alpha: context.isDark ? 0.2 : 1)
                    : context.cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: a.isEmpty
                      ? AppColors.red.withValues(alpha: 0.4)
                      : a.markedAbsent
                          ? AppColors.amber
                          : context.softBorder,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 58,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${a.day} ${AzDates.shortMonths[a.month - 1]}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                            color: context.primaryText,
                          ),
                        ),
                        Text(
                          a.startTime,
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
                        Text(
                          assignedUser?.fullName ?? 'Boş növbə',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: a.isEmpty
                                ? AppColors.red
                                : context.primaryText,
                          ),
                        ),
                        Wrap(
                          spacing: 4,
                          children: [
                            if (a.isWeekend)
                              const StatusPill(
                                text: 'Həftəsonu',
                                bgColor: AppColors.amberSoft,
                                textColor: AppColors.amberCard,
                              ),
                            if (a.isSpecialDay)
                              const StatusPill(
                                text: 'Xüsusi gün',
                                bgColor: AppColors.purpleSoft,
                                textColor: AppColors.purple,
                              ),
                            if (a.markedAbsent)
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
                  if (a.isEmpty && !isInvisibleAdmin)
                    TextButton(
                      onPressed: () {
                        state.volunteerForEmptyShift(a.id);
                        onToast('Boş növbəyə könüllü qoşuldunuz!');
                      },
                      child: const Text('Götür'),
                    ),
                  if (isMine && a.isPublished && !a.markedAbsent)
                    PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'absent') {
                          state.reportAbsence(a.id);
                          onToast('Otaq sahibinə və digər üzvlərə bildiriş göndərildi.');
                        } else if (v == 'swap') {
                          _swapDialog(context, a);
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'absent', child: Text('Gələ bilmirəm')),
                        PopupMenuItem(
                            value: 'swap', child: Text('Dəyişdirmə sorğusu')),
                      ],
                    ),
                  if (canManage)
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 19),
                      onPressed: () => _manualEditDialog(context, a),
                    ),
                ],
              ),
            );
          }),

        // Fairness Statistics Card
        if (assignments.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Ədalətlilik Statistikası',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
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
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      AvatarBadge(initials: u?.initials ?? 'İ', size: 30),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          u?.fullName ?? st.userId,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: context.primaryText,
                          ),
                        ),
                      ),
                      Text(
                        '${st.total} cəmi  •  ${st.weekend} h.s.  •  ${st.specialDays} xüs.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.mutedText,
                          fontWeight: FontWeight.w600,
                        ),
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

// ============================================================================
// TAB 3: İŞTİRAKÇILAR & OTAQ SAHİBİNİN İDARƏETMƏ HÜQUQLARI
// ============================================================================

class _MembersTab extends StatelessWidget {
  final Room room;
  final bool isOwner;
  final bool canManage;
  final ValueChanged<String> onToast;

  const _MembersTab({
    required this.room,
    required this.isOwner,
    required this.canManage,
    required this.onToast,
  });

  void _inviteSheet(BuildContext context) {
    final state = context.read<AppState>();
    final candidates = state.allUsers
        .where((u) => !room.memberIds.contains(u.id))
        .toList();

    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Otağa dəvət et (şifrəsiz birbaşa giriş)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (candidates.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Dəvət ediləcək başqa istifadəçi yoxdur.'),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: candidates.map((u) {
                    return ListTile(
                      leading: AvatarBadge(initials: u.initials, size: 34),
                      title: Text(u.fullName),
                      subtitle: Text(u.specialty),
                      trailing: TextButton(
                        onPressed: () {
                          final err = state.sendInvite(
                            roomId: room.id,
                            toUserId: u.id,
                          );
                          Navigator.pop(ctx);
                          onToast(err ?? '${u.fullName} dəvət edildi.');
                        },
                        child: const Text('Dəvət et'),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _privacyDialog(BuildContext context) {
    final state = context.read<AppState>();
    var type = room.roomType;
    final passCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Otaq növü və şifrə'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<RoomType>(
                initialValue: type,
                items: RoomType.values
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDlg(() => type = v);
                },
              ),
              if (type == RoomType.passwordRoom) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Yeni otaq şifrəsi (boş qalsa dəyişmir)',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Ləğv et'),
            ),
            ElevatedButton(
              onPressed: () {
                state.updateRoomPrivacyAndPassword(
                  roomId: room.id,
                  roomType: type,
                  newPassword: passCtrl.text,
                );
                Navigator.pop(ctx);
                onToast('Otaq tənzimləmələri yeniləndi.');
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
              child: const Text('Yadda saxla'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (canManage) ...[
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _inviteSheet(context),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('Dəvət göndər', style: TextStyle(fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
              if (isOwner) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _privacyDialog(context),
                    icon: const Icon(Icons.lock_reset_rounded, size: 18),
                    label: const Text('Şifrə & Növ',
                        style: TextStyle(fontSize: 13)),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
        ],
        Text(
          'İştirakçılar (${room.memberIds.length})',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: context.primaryText,
          ),
        ),
        const SizedBox(height: 8),
        ...room.memberIds.map((uid) {
          final u = state.userById(uid);
          final memberIsOwner = uid == room.ownerId;
          final isMod = room.moderatorIds.contains(uid);
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.softBorder),
            ),
            child: ListTile(
              leading: AvatarBadge(
                initials: u?.initials ?? 'İ',
                size: 40,
                bgColor: memberIsOwner ? AppColors.navy : const Color(0xFF475569),
              ),
              title: Text(
                u?.fullName ?? uid,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${u?.specialty ?? ''} • ${memberIsOwner ? 'Otaq sahibi' : isMod ? 'Moderator' : 'İştirakçı'}',
                style: TextStyle(fontSize: 12, color: context.mutedText),
              ),
              trailing: (isOwner && !memberIsOwner)
                  ? PopupMenuButton<String>(
                      onSelected: (v) {
                        if (v == 'mod') {
                          state.toggleModeratorInRoom(room.id, uid);
                        } else if (v == 'kick') {
                          state.removeMemberFromRoom(room.id, uid);
                        } else if (v == 'block') {
                          state.removeMemberFromRoom(room.id, uid, block: true);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'mod',
                          child: Text(isMod
                              ? 'Moderatorluğu al'
                              : 'Moderator təyin et'),
                        ),
                        const PopupMenuItem(
                          value: 'kick',
                          child: Text('Otaqdan çıxar'),
                        ),
                        const PopupMenuItem(
                          value: 'block',
                          child: Text('Çıxar və blokla',
                              style: TextStyle(color: AppColors.red)),
                        ),
                      ],
                    )
                  : null,
            ),
          );
        }),
        if (isOwner && room.blockedUserIds.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Bloklanmış istifadəçilər (${room.blockedUserIds.length})',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.red,
            ),
          ),
          const SizedBox(height: 8),
          ...room.blockedUserIds.map((uid) {
            final u = state.userById(uid);
            return ListTile(
              leading: AvatarBadge(
                initials: u?.initials ?? 'İ',
                size: 34,
                bgColor: AppColors.red,
              ),
              title: Text(u?.fullName ?? uid),
              trailing: TextButton(
                onPressed: () => state.toggleBlockUserInRoom(room.id, uid),
                child: const Text('Blokdan çıxar'),
              ),
            );
          }),
        ],
      ],
    );
  }
}
