import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/image_helper.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../rooms/room_detail_screen.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  late TextEditingController _rulesCtrl;
  final _deptCtrl = TextEditingController();
  final _roleCtrl = TextEditingController();
  static const _uuid = Uuid();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 9, vsync: this);
    _rulesCtrl = TextEditingController(
      text: context.read<AppState>().platformRules,
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    _rulesCtrl.dispose();
    _deptCtrl.dispose();
    _roleCtrl.dispose();
    super.dispose();
  }

  void _editSubAdminDialog(AppState state, AppUser u) {
    var enabled = u.isSubAdmin;
    var perms = u.subAdminPermissions;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Köməkçi Admin: ${u.fullName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Köməkçi Admin aktivdir',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  value: enabled,
                  onChanged: (v) => setDlg(() => enabled = v),
                ),
                if (enabled) ...[
                  const Divider(),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Otaqları redaktə / silmə'),
                    value: perms.manageRooms,
                    onChanged: (v) => setDlg(
                        () => perms = perms.copyWith(manageRooms: v ?? false)),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Elanları idarəetmə'),
                    value: perms.manageAnnouncements,
                    onChanged: (v) => setDlg(() => perms =
                        perms.copyWith(manageAnnouncements: v ?? false)),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cədvəlləri manual redaktə'),
                    value: perms.manageSchedules,
                    onChanged: (v) => setDlg(() =>
                        perms = perms.copyWith(manageSchedules: v ?? false)),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Giriş sorğuları / üzv idarəetmə'),
                    value: perms.manageMembers,
                    onChanged: (v) => setDlg(() =>
                        perms = perms.copyWith(manageMembers: v ?? false)),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Şöbə / kateqoriya idarəetmə'),
                    value: perms.manageDepartments,
                    onChanged: (v) => setDlg(() =>
                        perms = perms.copyWith(manageDepartments: v ?? false)),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Avatar kitabxanası idarəetmə'),
                    value: perms.manageAvatars,
                    onChanged: (v) => setDlg(() =>
                        perms = perms.copyWith(manageAvatars: v ?? false)),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('İstifadəçi bloklama'),
                    value: perms.blockUsers,
                    onChanged: (v) => setDlg(
                        () => perms = perms.copyWith(blockUsers: v ?? false)),
                  ),
                ],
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
                state.adminSetSubAdmin(
                  userId: u.id,
                  enabled: enabled,
                  permissions: perms,
                );
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(enabled
                        ? '${u.fullName} üçün köməkçi admin hüquqları yeniləndi.'
                        : '${u.fullName} köməkçi adminlikdən çıxarıldı.'),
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

  Future<void> _confirmDeleteUser(AppState state, AppUser u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İstifadəçini sil'),
        content: Text(
          '"${u.fullName}" adlı istifadəçini sistemdən birdəfəlik silmək istədiyinizə əminsiniz?',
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
    if (ok == true) {
      final err = await state.adminDeleteUserAsync(u.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? '${u.fullName} sistemdən silindi.'),
        ),
      );
    }
  }

  void _editAnnouncementDialog(AppState state, Announcement ann) {
    final titleCtrl = TextEditingController(text: ann.title);
    final bodyCtrl = TextEditingController(text: ann.body);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Elanı redaktə et'),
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
              if (titleCtrl.text.trim().isEmpty) return;
              state.updateAnnouncement(
                ann.id,
                title: titleCtrl.text,
                body: bodyCtrl.text,
              );
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Elan yeniləndi.')),
              );
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(110, 42)),
            child: const Text('Yadda saxla'),
          ),
        ],
      ),
    );
  }

  void _addAvatarDialog(AppState state) {
    final labelCtrl = TextEditingController();
    const iconOptions = [
      'emergency',
      'therapy',
      'cardiology',
      'pediatrics',
      'dermatology',
      'doctor',
      'nurse',
      'lab',
      'pharmacy',
      'pulse',
      'vaccine',
      'shield',
    ];
    const colorOptions = [
      [0xFF2F80ED, 0xFFE3EEFD],
      [0xFF0D9488, 0xFFE6F7F5],
      [0xFFE53935, 0xFFFDECEC],
      [0xFF7C3AED, 0xFFF3E8FF],
      [0xFFD97706, 0xFFFEF3C7],
      [0xFF1E3A70, 0xFFE4ECF9],
    ];
    var iconKey = iconOptions.first;
    var colorIdx = 0;
    String? pickedBase64;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Yeni Tibbi Avatar əlavə et'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(labelText: 'Avatar adı'),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final b64 = await ImageHelper.pickCompressedBase64();
                      if (b64 != null) {
                        setDlg(() => pickedBase64 = b64);
                      }
                    },
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text(
                      pickedBase64 == null
                          ? 'Qalereyadan şəkil yüklə'
                          : 'Şəkil seçildi (dəyişdir)',
                    ),
                  ),
                ),
                if (pickedBase64 != null) ...[
                  const SizedBox(height: 10),
                  AvatarBadge(
                    initials: '',
                    size: 64,
                    imageBase64: pickedBase64,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: iconOptions.map((k) {
                      final active = k == iconKey;
                      return InkWell(
                        onTap: () => setDlg(() => iconKey = k),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: active
                                ? AppColors.teal.withValues(alpha: 0.2)
                                : Colors.transparent,
                            border: Border.all(
                              color:
                                  active ? AppColors.teal : Colors.grey.shade300,
                            ),
                          ),
                          child: Icon(medicalIconData(k), size: 22),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: List.generate(colorOptions.length, (i) {
                      final active = i == colorIdx;
                      return InkWell(
                        onTap: () => setDlg(() => colorIdx = i),
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: Color(colorOptions[i][0]),
                            shape: BoxShape.circle,
                            border: active
                                ? Border.all(color: Colors.black, width: 2.5)
                                : null,
                          ),
                        ),
                      );
                    }),
                  ),
                ],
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
                if (labelCtrl.text.trim().isEmpty) return;
                state.adminAddAvatar(
                  MedicalAvatar(
                    id: 'av_${_uuid.v4().substring(0, 6)}',
                    label: labelCtrl.text.trim(),
                    iconKey: iconKey,
                    colorValue: colorOptions[colorIdx][0],
                    bgValue: colorOptions[colorIdx][1],
                    imageBase64: pickedBase64,
                  ),
                );
                Navigator.pop(ctx);
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
              child: const Text('Əlavə et'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.hasAnyAdminAccess) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Paneli')),
        body: const Center(
          child: Text('Bu bölməyə yalnız səlahiyyətli admin daxil ola bilər.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.teal),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(state.isCurrentAdmin
            ? state.tr('admin_panel')
            : state.tr('sub_admin_panel')),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          labelColor: AppColors.teal,
          indicatorColor: AppColors.teal,
          tabs: const [
            Tab(text: 'Otaqlar'),
            Tab(text: 'İstifadəçilər'),
            Tab(text: 'Elanlar'),
            Tab(text: 'Şöbələr'),
            Tab(text: 'Vəzifələr'),
            Tab(text: 'Avatar & Qaydalar'),
            Tab(text: 'Tablar'),
            Tab(text: 'Mətnlər'),
            Tab(text: 'Jurnal'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildRoomsTab(context, state),
          _buildUsersTab(context, state),
          _buildAnnouncementsTab(context, state),
          _buildDepartmentsTab(context, state),
          _buildRolesTab(context, state),
          _buildAvatarsAndRulesTab(context, state),
          _buildRoomTabsConfigTab(context, state),
          _buildUiTextsTab(context, state),
          _buildAuditLogTab(context, state),
        ],
      ),
    );
  }

  Widget _buildRoomsTab(BuildContext context, AppState state) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ...state.allRooms.map((r) {
          final badgeBg = r.roomType == RoomType.publicRoom
              ? AppColors.teal
              : r.roomType == RoomType.passwordRoom
                  ? AppColors.amber
                  : AppColors.purple;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.softBorder),
            ),
            child: ListTile(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => RoomDetailScreen(
                    roomId: r.id,
                    isInvisibleAdmin: state.isCurrentAdmin,
                  ),
                ),
              ),
              leading: RoomIconTile(
                iconKey: r.iconKey,
                size: 40,
                avatar: state.avatarById(r.avatarId),
                imageBase64: r.roomImageBase64,
                borderColorValue: r.colorValue,
              ),
              title: Text(r.name,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${r.memberIds.length} üzv • ${r.category}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StatusPill(
                    text: r.roomType.adminBadge,
                    bgColor: badgeBg,
                    textColor: Colors.white,
                  ),
                  if (state.canManageRooms)
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.red, size: 20),
                      onPressed: () => state.deleteRoom(r.id),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildUsersTab(BuildContext context, AppState state) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: state.allUsers.map((u) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.softBorder),
          ),
          child: Row(
            children: [
              AvatarBadge(
                initials: u.initials,
                size: 42,
                avatar: state.avatarById(u.avatarId),
                imageBase64: u.profileImageBase64,
                isOnline: u.isOnline,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(u.fullName,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        if (u.isAdmin)
                          const StatusPill(
                            text: 'Baş Admin',
                            bgColor: AppColors.tealSurface,
                            textColor: AppColors.teal,
                          ),
                        if (u.isSubAdmin)
                          const StatusPill(
                            text: 'Köməkçi Admin',
                            bgColor: AppColors.purpleSoft,
                            textColor: AppColors.purple,
                          ),
                        if (u.isBlocked)
                          const StatusPill(
                            text: 'Bloklanıb',
                            bgColor: AppColors.redSoft,
                            textColor: AppColors.red,
                          ),
                      ],
                    ),
                    Text(
                      '${u.specialty}${u.email.isNotEmpty ? ' • ${u.email}' : ''}',
                      style: TextStyle(fontSize: 12, color: context.mutedText),
                    ),
                  ],
                ),
              ),
              if (!u.isAdmin) ...[
                if (state.isCurrentAdmin)
                  IconButton(
                    tooltip: 'Köməkçi Admin hüquqları',
                    icon: const Icon(Icons.admin_panel_settings_outlined,
                        color: AppColors.purple, size: 21),
                    onPressed: () => _editSubAdminDialog(state, u),
                  ),
                if (state.canBlockUsers)
                  TextButton(
                    onPressed: () => state.adminToggleBlockUser(u.id),
                    child: Text(
                      u.isBlocked ? 'Aktiv et' : 'Blokla',
                      style: TextStyle(
                        color: u.isBlocked ? AppColors.green : AppColors.red,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (state.isCurrentAdmin)
                  IconButton(
                    tooltip: 'İstifadəçini sistemdən sil',
                    icon: const Icon(Icons.delete_forever_outlined,
                        color: AppColors.red, size: 22),
                    onPressed: () => _confirmDeleteUser(state, u),
                  ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAnnouncementsTab(BuildContext context, AppState state) {
    final all = state.allAnnouncements;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Platformadakı bütün elanlar (${all.length})',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: context.primaryText,
          ),
        ),
        const SizedBox(height: 10),
        if (all.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: Center(child: Text('Hələ heç bir elan yoxdur.')),
          )
        else
          ...all.map((ann) {
            final room = ann.roomId.isNotEmpty ? state.roomById(ann.roomId) : null;
            final author = state.userById(ann.authorId);
            final typeLabel = ann.isStaffSearch
                ? 'İşçi axtarışı'
                : ann.isMonthlySchedule
                    ? 'Növbə cədvəli'
                    : 'Mətn elanı';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: ann.isExpired
                      ? AppColors.red.withValues(alpha: 0.4)
                      : context.softBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StatusPill(
                              text: typeLabel,
                              bgColor: AppColors.tealSurface,
                              textColor: AppColors.teal,
                            ),
                            StatusPill(
                              text: room != null
                                  ? 'Otaq: ${room.name}'
                                  : (ann.audienceMode == 'public'
                                      ? 'Hər kəsə açıq'
                                      : ann.audienceMode == 'allRooms'
                                          ? 'Bütün otaqlar'
                                          : 'Ümumi'),
                              bgColor: context.tintBlueBg,
                              textColor: AppColors.primaryBlue,
                            ),
                            if (ann.isPermanent)
                              const StatusPill(
                                text: 'Daimi',
                                bgColor: AppColors.greenSoft,
                                textColor: AppColors.green,
                              ),
                            if (ann.isExpired)
                              const StatusPill(
                                text: 'Müddəti bitib',
                                bgColor: AppColors.redSoft,
                                textColor: AppColors.red,
                              ),
                          ],
                        ),
                      ),
                      if (state.canManageAnnouncements) ...[
                        IconButton(
                          tooltip: 'Redaktə et',
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          onPressed: () => _editAnnouncementDialog(state, ann),
                        ),
                        IconButton(
                          tooltip: 'Sil',
                          icon: const Icon(Icons.delete_outline,
                              size: 19, color: AppColors.red),
                          onPressed: () => state.deleteAnnouncement(ann.id),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    ann.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  if (ann.body.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      ann.body,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: context.mutedText),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    'Müəllif: ${author?.fullName ?? ann.authorId} • ${AzDates.relativeTime(ann.createdAt)}${ann.durationDays != null && !ann.isPermanent ? ' • ${ann.durationDays} gün' : ''}',
                    style: TextStyle(fontSize: 11, color: context.mutedText),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildDepartmentsTab(BuildContext context, AppState state) {
    if (!state.canManageDepartments) {
      return const Center(
          child: Text('Şöbələri idarə etmək üçün icazəniz yoxdur.'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _deptCtrl,
                decoration:
                    const InputDecoration(hintText: 'Yeni şöbə / kateqoriya'),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () {
                if (_deptCtrl.text.trim().isEmpty) return;
                state.adminAddDepartment(_deptCtrl.text);
                _deptCtrl.clear();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                minimumSize: const Size(84, 48),
              ),
              child: const Text('Əlavə'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...state.departments.map((dep) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.softBorder),
            ),
            child: ListTile(
              title: Text(dep,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: () {
                      final ctrl = TextEditingController(text: dep);
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Şöbə adını dəyiş'),
                          content: TextField(controller: ctrl),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Ləğv et'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                state.adminRenameDepartment(dep, ctrl.text);
                                Navigator.pop(ctx);
                              },
                              style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(100, 42)),
                              child: const Text('Yadda saxla'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: AppColors.red, size: 20),
                    onPressed: () => state.adminDeleteDepartment(dep),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildRolesTab(BuildContext context, AppState state) {
    if (!state.isCurrentAdmin) {
      return const Center(
        child: Text('Vəzifə siyahısını yalnız Baş Admin idarə edə bilər.'),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Sistem üzrə vəzifə və rollar (Qeydiyyat və Profil üçün)',
          style: TextStyle(fontSize: 12.5, color: context.mutedText),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _roleCtrl,
                decoration:
                    const InputDecoration(hintText: 'Yeni vəzifə / rol adı'),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () {
                if (_roleCtrl.text.trim().isEmpty) return;
                state.adminAddRole(_roleCtrl.text);
                _roleCtrl.clear();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                minimumSize: const Size(84, 48),
              ),
              child: const Text('Əlavə'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...state.roles.map((role) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.softBorder),
            ),
            child: ListTile(
              leading: const Icon(Icons.badge_outlined, color: AppColors.teal),
              title: Text(role,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    onPressed: () {
                      final ctrl = TextEditingController(text: role);
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Vəzifə adını dəyiş'),
                          content: TextField(controller: ctrl),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Ləğv et'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                state.adminRenameRole(role, ctrl.text);
                                Navigator.pop(ctx);
                              },
                              style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(100, 42)),
                              child: const Text('Yadda saxla'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: AppColors.red, size: 20),
                    onPressed: state.roles.length <= 1
                        ? null
                        : () => state.adminDeleteRole(role),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildAvatarsAndRulesTab(BuildContext context, AppState state) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (state.canManageAvatars) ...[
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Vahid Tibbi Avatar Kitabxanası',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _addAvatarDialog(state),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Əlavə et', style: TextStyle(fontSize: 12)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  minimumSize: const Size(0, 38),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1,
            ),
            itemCount: state.avatarLibrary.length,
            itemBuilder: (_, idx) {
              final av = state.avatarLibrary[idx];
              return Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.softBorder),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AvatarBadge(initials: '', size: 42, avatar: av),
                          const SizedBox(height: 4),
                          Text(
                            av.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      right: -6,
                      top: -6,
                      child: IconButton(
                        icon: const Icon(Icons.close_rounded,
                            size: 16, color: AppColors.red),
                        onPressed: () => state.adminDeleteAvatar(av.id),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 22),
        ],
        if (state.isCurrentAdmin) ...[
          const Text(
            'Qaydalar İdarəetməsi',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _rulesCtrl,
            maxLines: 5,
            decoration: const InputDecoration(
              hintText: 'Platforma qaydalarını buraya yazın...',
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () {
              state.adminUpdatePlatformRules(_rulesCtrl.text);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Qaydalar yadda saxlanıldı.')),
              );
            },
            icon: const Icon(Icons.save_rounded),
            label: const Text('Qaydaları yadda saxla'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.teal),
          ),
        ],
      ],
    );
  }

  // ---------------- TAB 7: OTAQ TABLARININ İDARƏSİ ----------------

  Widget _buildRoomTabsConfigTab(BuildContext context, AppState state) {
    if (!state.isCurrentAdmin) {
      return const Center(
        child: Text('Otaq tablarını yalnız Baş Admin idarə edə bilər.'),
      );
    }
    final tabs = List<RoomTabConfig>.from(state.roomTabsConfig);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Otaq daxili tab adları və ardıcıllığı',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: context.primaryText,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () {
                state.adminUpdateRoomTabs(RoomTabConfig.defaults);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Tablar ilkin vəziyyətə qaytarıldı.'),
                  ),
                );
              },
              icon: const Icon(Icons.restore_rounded, size: 17),
              label: const Text('Sıfırla'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Oxlarla sıranı dəyişə, qələm işarəsi ilə tab adını yeniləyə bilərsiniz. Dəyişiklik bütün otaqlarda dərhal tətbiq olunur.',
          style: TextStyle(fontSize: 12, color: context.mutedText),
        ),
        const SizedBox(height: 12),
        ...List.generate(tabs.length, (i) {
          final t = tabs[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.softBorder),
            ),
            child: ListTile(
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.tealSurface,
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.teal,
                    fontSize: 13,
                  ),
                ),
              ),
              title: Text(
                t.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                'Açar: ${t.key}${t.key == 'special' ? ' • Yalnız sahib/admin' : ''}',
                style: TextStyle(fontSize: 11.5, color: context.mutedText),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Yuxarı qaldır',
                    icon: const Icon(Icons.arrow_upward_rounded, size: 19),
                    onPressed: i == 0
                        ? null
                        : () {
                            final updated = List<RoomTabConfig>.from(tabs);
                            final moved = updated.removeAt(i);
                            updated.insert(i - 1, moved);
                            state.adminUpdateRoomTabs(updated);
                          },
                  ),
                  IconButton(
                    tooltip: 'Aşağı endir',
                    icon: const Icon(Icons.arrow_downward_rounded, size: 19),
                    onPressed: i == tabs.length - 1
                        ? null
                        : () {
                            final updated = List<RoomTabConfig>.from(tabs);
                            final moved = updated.removeAt(i);
                            updated.insert(i + 1, moved);
                            state.adminUpdateRoomTabs(updated);
                          },
                  ),
                  IconButton(
                    tooltip: 'Adını dəyiş',
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    onPressed: () {
                      final ctrl = TextEditingController(text: t.title);
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Tab adını dəyiş'),
                          content: TextField(
                            controller: ctrl,
                            decoration:
                                const InputDecoration(labelText: 'Yeni ad'),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Ləğv et'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                final nv = ctrl.text.trim();
                                if (nv.isEmpty) return;
                                final updated = List<RoomTabConfig>.from(tabs);
                                updated[i] = t.copyWith(title: nv);
                                state.adminUpdateRoomTabs(updated);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Tab adı "$nv" olaraq yeniləndi.'),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(110, 42)),
                              child: const Text('Yadda saxla'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ---------------- TAB 8: MƏTN VƏ ETİKET REDAKTƏSİ ----------------

  Widget _buildUiTextsTab(BuildContext context, AppState state) {
    if (!state.isCurrentAdmin) {
      return const Center(
        child: Text('Mətn və etiket redaktəsi yalnız Baş Admin üçündür.'),
      );
    }
    const presetKeys = <String>[
      'nav_home',
      'rooms',
      'nav_shifts',
      'nav_notifs',
      'nav_profile',
      'announcements',
      'schedule_tab',
      'members_tab',
      'create_room',
      'admin_panel',
      'sub_admin_panel',
    ];
    final overrides = state.uiTextOverrides;
    final allKeys = <String>{...presetKeys, ...overrides.keys}.toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Tətbiq mətnləri və etiketlər',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: context.primaryText,
                ),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                final keyCtrl = TextEditingController();
                final valCtrl = TextEditingController();
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Yeni mətn dəyişikliyi'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: keyCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Açar (məs: nav_home)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: valCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Yeni mətn',
                          ),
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
                          final k = keyCtrl.text.trim();
                          final v = valCtrl.text.trim();
                          if (k.isEmpty || v.isEmpty) return;
                          state.adminSetUiTextOverride(k, v);
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('"$k" etiketi yeniləndi.'),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(100, 42)),
                        child: const Text('Əlavə et'),
                      ),
                    ],
                  ),
                );
              },
              icon: const Icon(Icons.add, size: 17),
              label: const Text('Yeni açar', style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                minimumSize: const Size(0, 38),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'İstənilən interfeys etiketini redaktə edin. Dəyişikliklər dərhal tətbiq edilir və serverə sinxronizasiya olunur.',
          style: TextStyle(fontSize: 12, color: context.mutedText),
        ),
        const SizedBox(height: 12),
        ...allKeys.map((k) {
          final hasOverride = overrides.containsKey(k);
          final currentVal = state.tr(k);
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: hasOverride
                    ? AppColors.teal.withValues(alpha: 0.55)
                    : context.softBorder,
              ),
            ),
            child: ListTile(
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      currentVal,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (hasOverride)
                    const StatusPill(
                      text: 'Dəyişdirilib',
                      bgColor: AppColors.tealSurface,
                      textColor: AppColors.teal,
                    ),
                ],
              ),
              subtitle: Text(
                'Açar: $k',
                style: TextStyle(fontSize: 11.5, color: context.mutedText),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasOverride)
                    IconButton(
                      tooltip: 'Orijinala qaytar',
                      icon: const Icon(Icons.restore_rounded,
                          size: 19, color: AppColors.amber),
                      onPressed: () => state.adminResetUiTextOverride(k),
                    ),
                  IconButton(
                    tooltip: 'Redaktə et',
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    onPressed: () {
                      final ctrl = TextEditingController(text: currentVal);
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: Text('Etiketi redaktə et: $k'),
                          content: TextField(
                            controller: ctrl,
                            decoration:
                                const InputDecoration(labelText: 'Yeni mətn'),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Ləğv et'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                state.adminSetUiTextOverride(k, ctrl.text);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('"$k" yeniləndi.'),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(110, 42)),
                              child: const Text('Yadda saxla'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ---------------- TAB 9: AUDİT LOG (FƏALİYYƏT JURNALI) ----------------

  Widget _buildAuditLogTab(BuildContext context, AppState state) {
    if (!state.isCurrentAdmin) {
      return const Center(
        child: Text('Fəaliyyət jurnalı yalnız Baş Admin üçün əlçatandır.'),
      );
    }
    final logs = state.auditLogs;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Fəaliyyət Jurnalı (${logs.length})',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: context.primaryText,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => state.refreshFromServer(),
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('Yenilə'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Admin tərəfindən edilən bütün dəyişikliklərin, konfiqurasiya yeniləmələrinin və əməliyyatların təhlükəsiz tarixçəsi.',
          style: TextStyle(fontSize: 12, color: context.mutedText),
        ),
        const SizedBox(height: 12),
        if (logs.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 40),
            child: Center(
              child: Text('Hələ jurnal qeydi yoxdur.'),
            ),
          )
        else
          ...logs.map((log) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.softBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.history_rounded,
                          size: 17, color: AppColors.primaryBlue),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          log.action,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (log.targetType.isNotEmpty)
                        StatusPill(
                          text: log.targetType,
                          bgColor: context.tintBlueBg,
                          textColor: AppColors.primaryBlue,
                        ),
                    ],
                  ),
                  if (log.details.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      log.details,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: context.primaryText,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Text(
                    'İcra edən: ${log.actorName} • ${AzDates.relativeTime(log.createdAt)}',
                    style: TextStyle(fontSize: 11, color: context.mutedText),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}
