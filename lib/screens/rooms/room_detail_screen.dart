import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/export_service.dart';
import '../../services/scheduler.dart';
import '../../state/app_state.dart';
import '../../widgets/avatar_picker.dart';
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

  void _editRoomDialog(BuildContext context, Room room) {
    final state = context.read<AppState>();
    final nameCtrl = TextEditingController(text: room.name);
    final hospCtrl = TextEditingController(text: room.hospitalName);
    final noteCtrl = TextEditingController(text: room.note);
    var cat = state.departments.contains(room.category)
        ? room.category
        : state.departments.first;
    var kind = room.shiftKind;
    var avatarId = room.avatarId;
    var roomImageBase64 = room.roomImageBase64;
    var clearRoomImage = false;
    var colorValue = room.colorValue;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Otağı redaktə et'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Otaq adı'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: hospCtrl,
                  decoration: const InputDecoration(labelText: 'Xəstəxana'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: cat,
                  decoration: const InputDecoration(labelText: 'Şöbə'),
                  items: state.departments
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => cat = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ShiftKind>(
                  initialValue: kind,
                  decoration: const InputDecoration(labelText: 'Növbə növü'),
                  items: ShiftKind.values
                      .map((k) =>
                          DropdownMenuItem(value: k, child: Text(k.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDlg(() => kind = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Qeyd'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Təqvim rəngi (Növbələrim)',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: kRoomColorPalette.map((cv) {
                    final active = cv == colorValue;
                    return GestureDetector(
                      onTap: () => setDlg(() => colorValue = cv),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Color(cv),
                          shape: BoxShape.circle,
                          border: active
                              ? Border.all(
                                  color: context.primaryText, width: 2.5)
                              : null,
                        ),
                        child: active
                            ? const Icon(Icons.check_rounded,
                                size: 14, color: Colors.white)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    RoomIconTile(
                      iconKey: room.iconKey,
                      size: 40,
                      avatar: state.avatarById(avatarId),
                      imageBase64: clearRoomImage ? null : roomImageBase64,
                      borderColorValue: colorValue,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showMedicalAvatarOrGalleryPicker(
                            context,
                            selectedAvatarId:
                                (clearRoomImage || roomImageBase64 == null)
                                    ? avatarId
                                    : null,
                            forProfile: false,
                          );
                          if (picked == null) return;
                          setDlg(() {
                            if (picked.hasGalleryImage) {
                              roomImageBase64 = picked.galleryImageBase64;
                              clearRoomImage = false;
                            } else if (picked.avatar != null) {
                              avatarId = picked.avatar!.id;
                              roomImageBase64 = null;
                              clearRoomImage = true;
                            }
                          });
                        },
                        icon: const Icon(Icons.photo_library_outlined, size: 18),
                        label: const Text('Şəkil / Avatar dəyiş',
                            style: TextStyle(fontSize: 12.5)),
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
              child: Text(state.tr('cancel')),
            ),
            ElevatedButton(
              onPressed: () {
                state.updateRoomDetails(
                  roomId: room.id,
                  name: nameCtrl.text,
                  hospitalName: hospCtrl.text,
                  category: cat,
                  note: noteCtrl.text,
                  shiftKind: kind,
                  avatarId: avatarId,
                  roomImageBase64: roomImageBase64,
                  clearRoomImage: clearRoomImage,
                  colorValue: colorValue,
                );
                Navigator.pop(ctx);
                _toast('Otaq məlumatları yeniləndi.');
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
              child: Text(state.tr('save')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLeaveRoom(BuildContext context, Room room) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Otaqdan çıx'),
        content: Text(
          '"${room.name}" otağından çıxmaq istədiyinizə əminsiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              minimumSize: const Size(100, 42),
            ),
            child: const Text('Çıx'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final err = await context.read<AppState>().leaveRoomAsync(room.id);
      if (!context.mounted) return;
      if (err != null) {
        _toast(err);
      } else {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _confirmDeleteRoom(BuildContext context, Room room) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Otağı sil'),
        content: Text(
          '"${room.name}" otağını və bütün elan/cədvəl məlumatlarını silmək istəyirsiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              minimumSize: const Size(90, 42),
            ),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      context.read<AppState>().deleteRoom(room.id);
      Navigator.of(context).pop();
    }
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

    final isOwner = room.ownerId == user.id || state.isCurrentAdmin;
    final isMember = room.memberIds.contains(user.id);
    final canLeave = isMember && room.ownerId != user.id;
    final canEditRoom = isOwner || state.canManageRooms;
    final canManageAnn =
        room.isOwnerOrModerator(user.id) || state.canManageAnnouncements;
    final canManageSched =
        room.isOwnerOrModerator(user.id) || state.canManageSchedules;
    final canManageMem =
        room.isOwnerOrModerator(user.id) || state.canManageMembers;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: Color(room.colorValue),
                    shape: BoxShape.circle,
                  ),
                ),
                Flexible(
                  child: Text(
                    room.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17.5),
                  ),
                ),
              ],
            ),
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
        actions: [
          if (canEditRoom || canLeave)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'edit') _editRoomDialog(context, room);
                if (v == 'delete') _confirmDeleteRoom(context, room);
                if (v == 'leave') _confirmLeaveRoom(context, room);
              },
              itemBuilder: (_) => [
                if (canEditRoom)
                  const PopupMenuItem(
                      value: 'edit', child: Text('Otağı redaktə et')),
                if (canLeave)
                  const PopupMenuItem(
                    value: 'leave',
                    child: Text('Otaqdan çıx',
                        style: TextStyle(color: AppColors.red)),
                  ),
                if (canEditRoom)
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Otağı sil',
                        style: TextStyle(color: AppColors.red)),
                  ),
              ],
            ),
        ],
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primaryBlue,
          indicatorColor: AppColors.primaryBlue,
          tabs: [
            Tab(text: state.tr('announcements')),
            Tab(text: state.tr('schedule_tab')),
            Tab(text: state.tr('members_tab')),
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
                  canManage: canManageAnn,
                  year: _year,
                  month: _month,
                  onJumpToSchedule: () => _tabs.animateTo(1),
                  onToast: _toast,
                ),
                _ScheduleTab(
                  room: room,
                  year: _year,
                  month: _month,
                  onShiftMonth: _shiftMonth,
                  canManage: canManageSched,
                  isInvisibleAdmin: widget.isInvisibleAdmin,
                  onToast: _toast,
                ),
                _MembersTab(
                  room: room,
                  isOwner: isOwner,
                  canManage: canManageMem,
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
// TAB 1: ELANLAR + YENİ AY NÖVBƏ ELANI FORMASI ("Elanı yerləşdir")
// ============================================================================

class _AnnouncementsTab extends StatelessWidget {
  final Room room;
  final bool canManage;
  final int year;
  final int month;
  final VoidCallback onJumpToSchedule;
  final ValueChanged<String> onToast;

  const _AnnouncementsTab({
    required this.room,
    required this.canManage,
    required this.year,
    required this.month,
    required this.onJumpToSchedule,
    required this.onToast,
  });

  void _showTextAnnouncementDialog(
    BuildContext context, {
    Announcement? editing,
  }) {
    final titleCtrl = TextEditingController(text: editing?.title ?? '');
    final bodyCtrl = TextEditingController(text: editing?.body ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(editing != null ? 'Elanı redaktə et' : 'Yeni mətn elanı'),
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
                );
              }
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
            child: Text(editing != null ? 'Yadda saxla' : 'Elanı yerləşdir'),
          ),
        ],
      ),
    );
  }

  /// Section 3 Exact Form:
  /// - Weekends (Sat/Sun) automatically detected by app
  /// - Special days marked manually by owner
  /// - Rest interval selected
  /// - NO "Növbə başına nəfər" field!
  /// - Submit button labeled "Elanı yerləşdir"
  void _showNewShiftAnnouncementSheet(BuildContext context) {
    final state = context.read<AppState>();
    final cfg = state.scheduleConfigFor(room.id, year, month);
    final daysCount = AzDates.daysInMonth(year, month);
    final selectedSpecial = Set<int>.from(cfg.specialDays);
    var restDays = cfg.minRestDays;
    final noteCtrl = TextEditingController(
      text:
          'Zəhmət olmasa ${AzDates.monthYear(year, month)} ayı üçün uyğun olduğunuz günləri və ümumi növbə sayınızı qeyd edin.',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Yeni ay elanı — ${AzDates.monthYear(year, month)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.amberSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded,
                            color: AppColors.amberCard, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Şənbə və bazar günləri proqram tərəfindən avtomatik qeyd edilib doldurulur (sarı çərçivə).',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.amberCard,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Xüsusi günlər (bayram / qeyri-adi günlər varsa işarələyin):',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(daysCount, (idx) {
                      final d = idx + 1;
                      final isWk = AzDates.isWeekend(year, month, d);
                      final isSpec = selectedSpecial.contains(d);
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setSheet(() {
                          isSpec
                              ? selectedSpecial.remove(d)
                              : selectedSpecial.add(d);
                        }),
                        child: Container(
                          width: 38,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSpec
                                ? AppColors.purple
                                : context.cardBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isWk
                                  ? AppColors.amber
                                  : context.softBorder,
                              width: isWk ? 1.8 : 1,
                            ),
                          ),
                          child: Text(
                            '$d',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isSpec ? Colors.white : context.primaryText,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: restDays,
                    decoration: const InputDecoration(
                      labelText: 'Minimum istirahət intervalı',
                    ),
                    items: const [
                      DropdownMenuItem(value: 0, child: Text('İstirahət məhdudiyyəti yoxdur')),
                      DropdownMenuItem(value: 1, child: Text('Minimum 1 gün istirahət')),
                      DropdownMenuItem(value: 2, child: Text('Minimum 2 gün istirahət')),
                      DropdownMenuItem(value: 3, child: Text('Minimum 3 gün istirahət')),
                    ],
                    onChanged: (v) {
                      if (v != null) setSheet(() => restDays = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Elan qeydi'),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      final sortedSpec = selectedSpecial.toList()..sort();
                      state.updateScheduleConfig(
                        cfg.copyWith(
                          noSpecialDays: sortedSpec.isEmpty,
                          specialDays: sortedSpec,
                          minRestDays: restDays,
                        ),
                      );
                      state.createAnnouncement(
                        roomId: room.id,
                        title: '${AzDates.monthYear(year, month)} növbə cədvəli elanı',
                        body: noteCtrl.text,
                        isMonthlySchedule: true,
                        targetYear: year,
                        targetMonth: month,
                      );
                      Navigator.pop(ctx);
                      onToast('Növbə elanı yerləşdirildi və iştirakçılara göndərildi!');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.teal,
                      minimumSize: const Size(double.infinity, 50),
                    ),
                    child: const Text(
                      'Elanı yerləşdir',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showStaffSearchSheet(BuildContext context) {
    final state = context.read<AppState>();
    const roles = ['Həkim', 'Tibb bacısı', 'Porter', 'Sanitar', 'Fərdi qeyd'];
    var selectedRole = roles.first;
    final customRoleCtrl = TextEditingController();
    var shiftKind = room.shiftKind;
    var neededGenerally = false;
    final daysCount = AzDates.daysInMonth(year, month);
    final selectedDays = <int>{};
    final noteCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Yeni Elan — İşçi axtarışı',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '1. Vəzifə seçimi:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: roles.map((r) {
                      final active = r == selectedRole;
                      return ChoiceChip(
                        label: Text(r),
                        selected: active,
                        selectedColor: AppColors.amberSoft,
                        onSelected: (_) => setSheet(() => selectedRole = r),
                      );
                    }).toList(),
                  ),
                  if (selectedRole == 'Fərdi qeyd') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: customRoleCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Vəzifəni daxil edin...',
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    '2. Növbə rejimi:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: ShiftKind.values.map((k) {
                      final active = k == shiftKind;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: k == ShiftKind.day ? 6 : 0,
                            left: k == ShiftKind.night ? 6 : 0,
                          ),
                          child: ChoiceChip(
                            label: Center(child: Text(k.label)),
                            selected: active,
                            selectedColor: k == ShiftKind.night
                                ? AppColors.purpleSoft
                                : const Color(0xFFDCEAFE),
                            onSelected: (_) => setSheet(() => shiftKind = k),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '3. Müddət / Qrafik:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: neededGenerally,
                    onChanged: (v) =>
                        setSheet(() => neededGenerally = v ?? false),
                    title: const Text(
                      'Ümumiyyətlə növbətçi lazımdır',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (!neededGenerally) ...[
                    Text(
                      '${AzDates.monthYear(year, month)} üzrə günləri seçin:',
                      style: TextStyle(fontSize: 12, color: context.mutedText),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: List.generate(daysCount, (idx) {
                        final d = idx + 1;
                        final active = selectedDays.contains(d);
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setSheet(() {
                            active
                                ? selectedDays.remove(d)
                                : selectedDays.add(d);
                          }),
                          child: Container(
                            width: 38,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.amberCard
                                  : context.cardBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: active
                                    ? AppColors.amberCard
                                    : context.softBorder,
                              ),
                            ),
                            child: Text(
                              '$d',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color:
                                    active ? Colors.white : context.primaryText,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: '4. Qeyd hissəsi',
                      hintText: 'Əlavə şərtlər və ya əlaqə qeydi...',
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      final roleText = selectedRole == 'Fərdi qeyd'
                          ? (customRoleCtrl.text.trim().isEmpty
                              ? 'Növbətçi'
                              : customRoleCtrl.text.trim())
                          : selectedRole;
                      if (!neededGenerally && selectedDays.isEmpty) {
                        onToast(
                            'Tarix seçin və ya "Ümumiyyətlə növbətçi lazımdır" işarələyin.');
                        return;
                      }
                      state.createStaffSearchAnnouncement(
                        roomId: room.id,
                        role: roleText,
                        shiftKind: shiftKind,
                        neededGenerally: neededGenerally,
                        selectedDays: selectedDays.toList(),
                        targetYear: year,
                        targetMonth: month,
                        note: noteCtrl.text,
                      );
                      Navigator.pop(ctx);
                      onToast('İşçi axtarışı elanı paylaşıldı!');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.amberCard,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    child: const Text(
                      'Elanı yerləşdir',
                      style:
                          TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
                  onPressed: () => _showTextAnnouncementDialog(context),
                  icon: const Icon(Icons.campaign_outlined, size: 17),
                  label:
                      const Text('Mətn elanı', style: TextStyle(fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    minimumSize: const Size(0, 42),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showNewShiftAnnouncementSheet(context),
                  icon: const Icon(Icons.calendar_today_rounded, size: 15),
                  label: const Text('Yeni ay elanı',
                      style: TextStyle(fontSize: 12.5)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    minimumSize: const Size(0, 42),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showStaffSearchSheet(context),
              icon: const Icon(Icons.person_search_rounded, size: 18),
              label: const Text('İşçi axtarışı elanı',
                  style: TextStyle(fontSize: 13)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.amberCard,
                minimumSize: const Size(0, 42),
              ),
            ),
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
                    _showTextAnnouncementDialog(context, editing: ann),
                onVoteTap: onJumpToSchedule,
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
  final VoidCallback onVoteTap;

  const _AnnouncementCard({
    required this.announcement,
    required this.canManage,
    required this.onEdit,
    required this.onVoteTap,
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
              AvatarBadge(
                initials: author?.initials ?? 'İ',
                size: 34,
                avatar: state.avatarById(author?.avatarId),
                imageBase64: author?.profileImageBase64,
              ),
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
                    if (v == 'pin') state.togglePinAnnouncement(ann.id);
                    if (v == 'edit') widget.onEdit();
                    if (v == 'delete') state.deleteAnnouncement(ann.id);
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
          if (ann.isStaffSearch) ...[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                const StatusPill(
                  text: 'İşçi axtarışı',
                  bgColor: AppColors.amberSoft,
                  textColor: AppColors.amberCard,
                ),
                if (ann.staffRole != null && ann.staffRole!.isNotEmpty)
                  StatusPill(
                    text: ann.staffRole!,
                    bgColor: const Color(0xFFDCEAFE),
                    textColor: AppColors.primaryBlue,
                  ),
                if (ann.staffShiftKind != null)
                  StatusPill(
                    text: ann.staffShiftKind!.label,
                    bgColor: ann.staffShiftKind == ShiftKind.night
                        ? AppColors.purpleSoft
                        : AppColors.greenSoft,
                    textColor: ann.staffShiftKind == ShiftKind.night
                        ? AppColors.purple
                        : AppColors.green,
                  ),
              ],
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
          if (ann.isMonthlySchedule) ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: widget.onVoteTap,
              icon: const Icon(Icons.how_to_vote_rounded, size: 17),
              label: const Text('Səs ver / Uyğunluğu qeyd et'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                minimumSize: const Size(double.infinity, 40),
              ),
            ),
          ],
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
                  style: const TextStyle(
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
                    AvatarBadge(
                      initials: cu?.initials ?? 'İ',
                      size: 26,
                      avatar: state.avatarById(cu?.avatarId),
                      imageBase64: cu?.profileImageBase64,
                    ),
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
// TAB 2: UYĞUNLUQ, ÜMUMİ SEÇİMLƏR, BÖLGÜ, MANUAL OVERRIDE, 5-METRİKLİ STATİSTİKA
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

  void _manualEditSheet(
    BuildContext context,
    ShiftAssignment a,
    List<ShiftAssignment> monthAssignments,
  ) {
    final state = context.read<AppState>();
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
                '${AzDates.fullNumeric(a.date)} — Əl ilə idarəetmə',
                style:
                    const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        state.toggleSpecialDayOnAssignment(a.id);
                        Navigator.pop(ctx);
                        onToast(a.isSpecialDay
                            ? 'Xüsusi gün statusu çıxarıldı.'
                            : 'Bu gün xüsusi gün kimi işarələndi.');
                      },
                      icon: const Icon(Icons.star_outline_rounded, size: 17),
                      label: Text(
                        a.isSpecialDay ? 'Xüsusi günü sil' : 'Xüsusi gün et',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _pickSwapTargetSheet(context, a, monthAssignments);
                      },
                      icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                      label: const Text('Tarix dəyiş',
                          style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.remove_circle_outline,
                    color: AppColors.red),
                title: const Text('Bu tarixdən çıxar / boş saxla'),
                onTap: () {
                  state.manuallyAssignShift(a.id, null);
                  Navigator.pop(ctx);
                  onToast('Növbə ləğv edildi və aidiyyəti şəxsə bildiriş getdi.');
                },
              ),
              const Divider(height: 1),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  'İstənilən iştirakçını əlavə et (səs verməsə belə):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: room.memberIds.map((uid) {
                    final u = state.userById(uid);
                    final selected = a.userId == uid;
                    return ListTile(
                      leading: AvatarBadge(
                        initials: u?.initials ?? 'İ',
                        size: 32,
                        avatar: state.avatarById(u?.avatarId),
                      ),
                      title: Text(u?.fullName ?? uid),
                      subtitle: Text(u?.specialty ?? ''),
                      trailing: selected
                          ? const Icon(Icons.check_circle_rounded,
                              color: AppColors.green)
                          : null,
                      onTap: () {
                        state.manuallyAssignShift(a.id, uid);
                        Navigator.pop(ctx);
                        onToast('Dəyişiklik yadda saxlanıldı və bildiriş göndərildi.');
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

  void _pickSwapTargetSheet(
    BuildContext context,
    ShiftAssignment source,
    List<ShiftAssignment> monthAssignments,
  ) {
    final state = context.read<AppState>();
    final others =
        monthAssignments.where((x) => x.id != source.id).toList();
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
                '${AzDates.fullNumeric(source.date)} növbəsini hansı tarixlə dəyişək?',
                style:
                    const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: others.map((target) {
                    final u = target.userId != null
                        ? state.userById(target.userId!)?.fullName ?? ''
                        : 'Boş gün';
                    return ListTile(
                      leading: const Icon(Icons.swap_horiz_rounded),
                      title: Text(AzDates.fullNumeric(target.date)),
                      subtitle: Text(u),
                      onTap: () {
                        state.swapTwoAssignments(source.id, target.id);
                        Navigator.pop(ctx);
                        onToast('Növbələrin yeri dəyişdirildi və bildirişlər göndərildi!');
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

  void _swapRequestDialog(BuildContext context, ShiftAssignment a) {
    final state = context.read<AppState>();
    final others =
        room.memberIds.where((id) => id != state.currentUserId).toList();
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
                decoration:
                    const InputDecoration(labelText: 'Əvəzləyəcək əməkdaş'),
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
    final histSpec = state.historicalSpecialDaysForRoom(room.id, year, month);
    final stats = FairScheduler.computeStats(
      room.memberIds,
      assignments,
      historicalSpecial: histSpec,
    );

    final confirmedIds = room.memberIds
        .where((mid) => state.hasConfirmedAvailability(room.id, mid, year, month))
        .toList();
    final pendingIds = room.memberIds
        .where((mid) => !confirmedIds.contains(mid))
        .toList();
    final canEditMyAvail = !myAvail.isConfirmed && !config.isPublished;

    final pendingSwaps = state.allSwaps
        .where((s) => s.roomId == room.id && s.status == SwapStatus.pending)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: [
        // Month switcher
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

        // Personal Availability Voting
        if (!isInvisibleAdmin) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: myAvail.isConfirmed
                    ? AppColors.green.withValues(alpha: 0.6)
                    : context.softBorder,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Mənim uyğunluq seçiminim',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: context.primaryText,
                        ),
                      ),
                    ),
                    if (myAvail.isConfirmed)
                      const StatusPill(
                        text: 'Təsdiqlənib',
                        bgColor: AppColors.greenSoft,
                        textColor: AppColors.green,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  myAvail.isConfirmed
                      ? 'Seçiminiz təsdiqlənib və otaq sahibinə göndərilib. Cədvəl dərc olunana qədər geri götürüb redaktə edə bilərsiniz.'
                      : 'Günə toxunaraq "Çıxa bilirəm" (yaşıl) / "Çıxa bilmirəm" (qırmızı) seçin, sonra "Təsdiqlə və Göndər" düyməsini sıxın.',
                  style: TextStyle(fontSize: 12, color: context.mutedText),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Ümumi növbə sayım:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.primaryText,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: (canEditMyAvail && myAvail.maxShifts > 1)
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
                      onPressed:
                          (canEditMyAvail && myAvail.maxShifts < daysCount)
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
                    final isSpec = config.specialDays.contains(day);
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
                      onTap: !canEditMyAvail
                          ? null
                          : () {
                              state.setDayAvailability(
                                roomId: room.id,
                                userId: uid,
                                year: year,
                                month: month,
                                day: day,
                                canWork: status != true,
                              );
                            },
                      child: Opacity(
                        opacity: canEditMyAvail ? 1 : 0.72,
                        child: Container(
                          width: 40,
                          height: 36,
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSpec
                                  ? AppColors.purple
                                  : isWk
                                      ? AppColors.amber
                                      : Colors.transparent,
                              width: (isSpec || isWk) ? 1.6 : 0,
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
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                if (!config.isPublished)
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
                              'Təsdiq geri götürüldü. Seçiminizi yenidən redaktə edə bilərsiniz.');
                        }
                      },
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Seçimi geri götür / Redaktə et'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.amberCard,
                        side: const BorderSide(color: AppColors.amber),
                        minimumSize: const Size(double.infinity, 44),
                      ),
                    )
                  else
                    ElevatedButton.icon(
                      onPressed: () {
                        state.confirmAvailability(room.id, year, month);
                        onToast(
                            'Uyğunluq seçiminiz təsdiqləndi və otaq sahibinə göndərildi!');
                      },
                      icon: const Icon(Icons.check_circle_rounded, size: 18),
                      label: const Text(
                        'Təsdiqlə və Göndər',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        minimumSize: const Size(double.infinity, 46),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Shared Voting Overview ("Ümumi seçimlər") + Live Owner Counter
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
                state.tr('all_votes_view'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.primaryText,
                ),
              ),
              const SizedBox(height: 6),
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
                final noCount =
                    av.dayStatuses.values.where((v) => v == false).length;
                final pColor = participantColor(mid);
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 26,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: pColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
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
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: pColor,
                          ),
                        ),
                      ),
                      if (voted)
                        Text(
                          'Bəli: $yesCount • Xeyr: $noCount • Lim: ${av.maxShifts}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.green,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else
                        const StatusPill(
                          text: 'Təsdiqləməyib',
                          bgColor: AppColors.redSoft,
                          textColor: AppColors.red,
                        ),
                    ],
                  ),
                );
              }),
              if (canManage && pendingIds.isNotEmpty) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    final cnt = state.remindNonRespondingMembers(
                        room.id, year, month);
                    onToast(
                        '$cnt cavab verməyən iştirakçıya xatırlatma göndərildi.');
                  },
                  icon:
                      const Icon(Icons.notifications_active_outlined, size: 17),
                  label: Text(state.tr('remind_non_responders')),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 40),
                  ),
                ),
              ],
              if (canManage && !config.isPublished) ...[
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () {
                    final res = state.finalizeVotingAndBuildSchedule(
                      roomId: room.id,
                      year: year,
                      month: month,
                    );
                    onToast(res.emptyDays.isEmpty
                        ? 'Bütün səsvermələr başa çatdı! Avtomatik cədvəl quruldu.'
                        : 'Səsvermə yekunlaşdırıldı (${res.emptyDays.length} boş gün var).');
                  },
                  icon: const Icon(Icons.done_all_rounded, size: 18),
                  label: const Text(
                    'Səsverməni yekunlaşdır və cədvəli qur',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    minimumSize: const Size(double.infinity, 44),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Owner Scheduler Control Panel (NO "Növbə başına nəfər"!)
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
                const SizedBox(height: 4),
                Text(
                  'Şənbə-bazar avtomatik doldurulur. Prioritet: 1) cari ay xüsusi günlər → 2) tarixi xüsusi günlər → 3) ümumi balans.',
                  style: TextStyle(fontSize: 11.5, color: context.mutedText),
                ),
                const SizedBox(height: 8),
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
                            color: active ? AppColors.purple : context.cardBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '$d',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color:
                                  active ? Colors.white : context.primaryText,
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                ],
                DropdownButtonFormField<int>(
                  initialValue: config.minRestDays,
                  decoration: InputDecoration(
                    labelText: state.tr('rest_interval'),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [0, 1, 2, 3]
                      .map((v) => DropdownMenuItem(
                            value: v,
                            child: Text(v == 0
                                ? 'Məhdudiyyət yoxdur'
                                : 'Minimum $v gün istirahət'),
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
                const SizedBox(height: 10),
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
                        label: Text(state.tr('auto_distribute'),
                            style: const TextStyle(fontSize: 13)),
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
                                onToast('Cədvəl təsdiqləndi və dərc edildi!');
                              },
                        icon: const Icon(Icons.check_circle_outline, size: 17),
                        label: Text(state.tr('publish_schedule'),
                            style: const TextStyle(fontSize: 13)),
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

        // Pending Swaps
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
          const SizedBox(height: 14),
        ],

        // Schedule list + export + delete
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
              IconButton(
                tooltip: 'PDF ixrac',
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                onPressed: () => _export(context,
                    asPdf: true, assignments: assignments, stats: stats),
              ),
              IconButton(
                tooltip: 'Excel (CSV) ixrac',
                icon: const Icon(Icons.table_chart_outlined, size: 20),
                onPressed: () => _export(context,
                    asPdf: false, assignments: assignments, stats: stats),
              ),
              if (canManage)
                IconButton(
                  tooltip: 'Cədvəli sil',
                  icon: const Icon(Icons.delete_outline_rounded,
                      size: 20, color: AppColors.red),
                  onPressed: () {
                    state.deleteScheduleForMonth(room.id, year, month);
                    onToast('Bu ayın cədvəli silindi.');
                  },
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
            final pColor =
                a.userId != null ? participantColor(a.userId!) : AppColors.red;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: a.isEmpty
                    ? AppColors.redSoft
                        .withValues(alpha: context.isDark ? 0.25 : 1)
                    : pColor.withValues(alpha: context.isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: a.isEmpty
                      ? AppColors.red.withValues(alpha: 0.65)
                      : a.markedAbsent
                          ? AppColors.amber
                          : pColor.withValues(alpha: 0.4),
                  width: a.isEmpty ? 1.4 : 1.1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 4.5,
                    height: 38,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: a.isEmpty ? AppColors.red : pColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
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
                        if (a.isEmpty)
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
                                  assignedUser?.fullName ?? a.userId!,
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
                            if (a.isSaturday)
                              const StatusPill(
                                text: 'Şənbə',
                                bgColor: AppColors.amberSoft,
                                textColor: AppColors.amberCard,
                              ),
                            if (a.isSunday)
                              const StatusPill(
                                text: 'Bazar',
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
                          _swapRequestDialog(context, a);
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
                      onPressed: () =>
                          _manualEditSheet(context, a, assignments),
                    ),
                ],
              ),
            );
          }),

        // 5-Metric Detailed Statistics Card
        if (assignments.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            state.tr('fairness_stats'),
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
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: context.isDark
                        ? const Color(0xFF141D2E)
                        : const Color(0xFFF6F8FC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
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
                              u?.fullName ?? st.userId,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: participantColor(st.userId),
                              ),
                            ),
                          ),
                          if (st.historicalSpecialDays > 0)
                            StatusPill(
                              text: 'Tarixi xüs: ${st.historicalSpecialDays}',
                              bgColor: AppColors.purpleSoft,
                              textColor: AppColors.purple,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _miniStat('Toplam', st.total, AppColors.primaryBlue),
                          _miniStat('İş günü', st.weekday, context.primaryText),
                          _miniStat('Şənbə', st.saturday, AppColors.amberCard),
                          _miniStat('Bazar', st.sunday, AppColors.amberCard),
                          _miniStat('Xüsusi', st.specialDays, AppColors.purple),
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

  Widget _miniStat(String label, int val, Color color) {
    return Column(
      children: [
        Text(
          '$val',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: Colors.grey),
        ),
      ],
    );
  }
}

// ============================================================================
// TAB 3: İŞTİRAKÇILAR & GİRİŞ SORĞULARININ TƏSDİQİ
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
    final candidates =
        state.allUsers.where((u) => !room.memberIds.contains(u.id)).toList();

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
                      leading: AvatarBadge(
                        initials: u.initials,
                        size: 34,
                        avatar: state.avatarById(u.avatarId),
                      ),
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
    final pendingJoinReqs = state.pendingJoinRequestsForRoom(room.id);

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
                  label: const Text('Dəvət göndər',
                      style: TextStyle(fontSize: 13)),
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

        // Pending Join Requests (Owner & Authorized Sub-Admin approval)
        if (canManage && pendingJoinReqs.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: AppColors.tealSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.teal.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gözləyən giriş sorğuları (${pendingJoinReqs.length})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.teal,
                  ),
                ),
                const SizedBox(height: 8),
                ...pendingJoinReqs.map((req) {
                  final u = state.userById(req.userId);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AvatarBadge(
                      initials: u?.initials ?? 'İ',
                      size: 36,
                      avatar: state.avatarById(u?.avatarId),
                    ),
                    title: Text(u?.fullName ?? req.userId,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(req.note.isEmpty ? (u?.specialty ?? '') : req.note),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.check_circle,
                              color: AppColors.green),
                          onPressed: () {
                            state.respondToJoinRequest(req.id, approve: true);
                            onToast('Giriş sorğusu təsdiqləndi!');
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.cancel, color: AppColors.red),
                          onPressed: () =>
                              state.respondToJoinRequest(req.id, approve: false),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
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
                avatar: state.avatarById(u?.avatarId),
                imageBase64: u?.profileImageBase64,
                isOnline: u?.isOnline ?? false,
                bgColor:
                    memberIsOwner ? AppColors.navy : const Color(0xFF475569),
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
