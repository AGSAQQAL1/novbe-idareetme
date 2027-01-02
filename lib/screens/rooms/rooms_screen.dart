import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../profile/user_profile_screen.dart';
import '../settings/settings_screen.dart';
import 'create_room_screen.dart';
import 'room_detail_screen.dart';

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  final _searchCtrl = TextEditingController();
  bool _showUsersTab = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _onRoomTap(Room room) async {
    final state = context.read<AppState>();
    final uid = state.currentUserId;
    if (uid == null) return;

    if (room.memberIds.contains(uid)) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => RoomDetailScreen(roomId: room.id)),
      );
      return;
    }

    if (room.blockedUserIds.contains(uid)) {
      _toast('Siz bu otağa girişdən bloklanmısınız.');
      return;
    }

    if (room.roomType == RoomType.publicRoom) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(room.name),
          content: Text(
            '"${room.name}" açıq otağına birbaşa qoşulmaq istəyirsiniz?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(state.tr('cancel')),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
              child: const Text('Qoşul'),
            ),
          ],
        ),
      );
      if (confirm == true && mounted) {
        final err = await state.joinRoomAsync(room.id);
        if (!mounted) return;
        if (err != null) {
          _toast(err);
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => RoomDetailScreen(roomId: room.id)),
          );
        }
      }
      return;
    }

    if (room.roomType == RoomType.passwordRoom) {
      final passCtrl = TextEditingController();
      String? errorText;
      final joined = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            title: Text('${room.name} (Şifrəli)'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                    'Şifrə ilə birbaşa daxil olun və ya otaq sahibinə giriş sorğusu göndərin:'),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: 'Otaq şifrəsi',
                    errorText: errorText,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  final err = state.sendJoinRequest(room.id);
                  Navigator.pop(ctx, false);
                  _toast(err ?? 'Giriş sorğusu otaq sahibinə göndərildi.');
                },
                child: const Text('Sorğu göndər'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final err = await state.joinRoomAsync(
                    room.id,
                    password: passCtrl.text,
                  );
                  if (!ctx.mounted) return;
                  if (err != null) {
                    setDlg(() => errorText = err);
                  } else {
                    Navigator.pop(ctx, true);
                  }
                },
                style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
                child: const Text('Daxil ol'),
              ),
            ],
          ),
        ),
      );
      passCtrl.dispose();
      if (joined == true && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => RoomDetailScreen(roomId: room.id)),
        );
      }
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final query = _searchCtrl.text;
    final rooms = state.searchRooms(query);
    final users = state.searchUsers(query);
    final uid = state.currentUserId;

    return Scaffold(
      appBar: AppBar(
        title: Text(state.tr('rooms')),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: state.tr('search_rooms_or_users'),
                    suffixIcon: query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CreateRoomScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: Text(
                      state.tr('create_room'),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.buttonBlue,
                      minimumSize: const Size(double.infinity, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    // Unified search switcher: Rooms vs Users in one clean row
                    Expanded(
                      child: ChoiceChip(
                        label: SizedBox(
                          width: double.infinity,
                          child: Text(
                            '${state.tr('rooms')} (${rooms.length})',
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        selected: !_showUsersTab,
                        onSelected: (_) => setState(() => _showUsersTab = false),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoiceChip(
                        label: SizedBox(
                          width: double.infinity,
                          child: Text(
                            '${state.tr('users')} (${users.length})',
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        selected: _showUsersTab,
                        onSelected: (_) => setState(() => _showUsersTab = true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_showUsersTab &&
              query.trim().isEmpty &&
              !state.hasAnyAdminAccess)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Text(
                'Yalnız sizinlə eyni otaqda olmuş və ya mesajlaşdığınız şəxslər göstərilir. Digər istifadəçiləri axtarışla tapa bilərsiniz.',
                style: TextStyle(fontSize: 11.5, color: context.mutedText),
              ),
            ),
          Expanded(
            child: _showUsersTab
                ? _buildUsersList(context, state, users)
                : _buildRoomsList(context, state, rooms, uid),
          ),
        ],
      ),
    );
  }

  Widget _buildRoomsList(
    BuildContext context,
    AppState state,
    List<Room> rooms,
    String? uid,
  ) {
    if (rooms.isEmpty) {
      return Center(
        child: Text(
          'Axtarışa uyğun otaq tapılmadı.',
          style: TextStyle(color: context.mutedText),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: rooms.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, idx) {
        final r = rooms[idx];
        final isMember = uid != null && r.memberIds.contains(uid);
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _onRoomTap(r),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isMember
                    ? AppColors.primaryBlue.withValues(alpha: 0.25)
                    : context.softBorder,
              ),
              boxShadow: context.isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Row(
              children: [
                RoomIconTile(
                  iconKey: r.iconKey,
                  size: 56,
                  avatar: state.avatarById(r.avatarId),
                  imageBase64: r.roomImageBase64,
                  borderColorValue: r.colorValue,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              r.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: context.primaryText,
                              ),
                            ),
                          ),
                          if (isMember) ...[
                            const SizedBox(width: 6),
                            StatusPill(
                              text: state.tr('member'),
                              bgColor: context.isDark
                                  ? AppColors.primaryBlue.withValues(alpha: 0.22)
                                  : const Color(0xFFE3EEFD),
                              textColor: AppColors.primaryBlue,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${r.hospitalName} • ${r.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: context.mutedText,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.people_outline_rounded,
                            size: 15,
                            color: context.mutedText,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${r.memberIds.length} ${state.tr('members')}',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.mutedText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PrivacyLockIcon(roomType: r.roomType),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildUsersList(
    BuildContext context,
    AppState state,
    List<AppUser> users,
  ) {
    if (users.isEmpty) {
      return Center(
        child: Text(
          'Axtarışa uyğun istifadəçi tapılmadı.',
          style: TextStyle(color: context.mutedText),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: users.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final u = users[idx];
        return Container(
          decoration: BoxDecoration(
            color: context.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.softBorder),
          ),
          child: ListTile(
            leading: AvatarBadge(
              initials: u.initials,
              size: 46,
              avatar: state.avatarById(u.avatarId),
              imageBase64: u.profileImageBase64,
              isOnline: u.isOnline,
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    u.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 6),
                StatusPill(
                  text: u.isOnline ? 'Onlayn' : 'Oflayn',
                  bgColor: u.isOnline
                      ? AppColors.greenSoft
                      : const Color(0xFFE9EEF5),
                  textColor: u.isOnline ? AppColors.green : Colors.grey.shade600,
                ),
              ],
            ),
            subtitle: Text(
              '${u.specialty}${u.department.isNotEmpty ? ' • ${u.department}' : ''}\n${u.isOnline ? 'Hazırda aktivdir' : (u.lastSeen != null ? 'Son görülmə: ${u.lastSeen!.day}.${u.lastSeen!.month}.${u.lastSeen!.year}' : u.facility)}',
              style: TextStyle(fontSize: 12, color: context.mutedText),
            ),
            isThreeLine: true,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => UserProfileScreen(userId: u.id),
              ),
            ),
          ),
        );
      },
    );
  }
}
