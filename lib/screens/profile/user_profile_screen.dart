import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../messages/chat_screen.dart';
import '../rooms/room_detail_screen.dart';

class UserProfileScreen extends StatelessWidget {
  final String userId;
  const UserProfileScreen({super.key, required this.userId});

  void _inviteSheet(BuildContext context, AppUser targetUser) {
    final state = context.read<AppState>();
    final rooms = state.invitableRoomsByCurrentUser();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${targetUser.fullName} — Otağıma dəvət et',
              style:
                  const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Qəbul edilən dəvət paroldan asılı olmayaraq birbaşa giriş təmin edir.',
              style: TextStyle(fontSize: 12, color: context.mutedText),
            ),
            const SizedBox(height: 12),
            if (rooms.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                    'Dəvət göndərmək üçün sahib/moderator olduğunuz otaq yoxdur.'),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: rooms.map((r) {
                    return ListTile(
                      leading: RoomIconTile(
                        iconKey: r.iconKey,
                        size: 42,
                        avatar: state.avatarById(r.avatarId),
                      ),
                      title: Text(r.name),
                      subtitle: Text('${r.roomType.label} • ${r.hospitalName}'),
                      trailing: const Icon(Icons.send_rounded,
                          color: AppColors.primaryBlue),
                      onTap: () {
                        final err = state.sendInvite(
                          roomId: r.id,
                          toUserId: targetUser.id,
                        );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              err ??
                                  '${targetUser.fullName} "${r.name}" otağına dəvət edildi.',
                            ),
                          ),
                        );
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

  void _joinSheet(BuildContext context, AppUser targetUser) {
    final state = context.read<AppState>();
    final rooms = state.joinableRoomsOfUser(targetUser.id);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${targetUser.fullName} — Otaqları',
              style:
                  const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (rooms.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Açıq və ya şifrəli otaq tapılmadı.'),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: rooms.map((r) {
                    return ListTile(
                      leading: RoomIconTile(
                        iconKey: r.iconKey,
                        size: 42,
                        avatar: state.avatarById(r.avatarId),
                      ),
                      title: Text(r.name),
                      subtitle: Text(
                          '${r.roomType.label} • ${r.memberIds.length} iştirakçı'),
                      trailing: PrivacyLockIcon(roomType: r.roomType),
                      onTap: () async {
                        Navigator.pop(ctx);
                        if (r.memberIds.contains(state.currentUserId)) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => RoomDetailScreen(roomId: r.id),
                            ),
                          );
                          return;
                        }
                        if (r.roomType == RoomType.publicRoom) {
                          final err = await state.joinRoomAsync(r.id);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  err ?? '"${r.name}" otağına qoşuldunuz!'),
                            ),
                          );
                        } else {
                          _promptPasswordOrRequest(context, r);
                        }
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

  void _promptPasswordOrRequest(BuildContext context, Room r) {
    final passCtrl = TextEditingController();
    final state = context.read<AppState>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${r.name} (Şifrəli)'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          decoration:
              const InputDecoration(hintText: 'Otaq şifrəsini daxil edin'),
        ),
        actions: [
          TextButton(
            onPressed: () {
              final err = state.sendJoinRequest(r.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(err ?? 'Giriş sorğusu otaq sahibinə göndərildi.'),
                ),
              );
            },
            child: const Text('Sorğu göndər'),
          ),
          ElevatedButton(
            onPressed: () async {
              final err = await state.joinRoomAsync(
                r.id,
                password: passCtrl.text,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text(err ?? '"${r.name}" otağına qoşuldunuz!')),
              );
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
            child: const Text('Qoşul'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.userById(userId);
    final me = state.currentUser;
    if (user == null || me == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: const Center(child: Text('İstifadəçi tapılmadı.')),
      );
    }

    final joinable = state.joinableRoomsOfUser(user.id);
    final isBlocked = me.blockedUserIds.contains(user.id);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: Text(state.tr('nav_profile'),
            style: const TextStyle(color: Colors.white)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            onSelected: (v) {
              if (v == 'block') {
                state.togglePersonalBlock(user.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isBlocked
                          ? '${user.fullName} blokdan çıxarıldı.'
                          : '${user.fullName} bloklandı.',
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'block',
                child: Text(
                  isBlocked ? 'Blokdan çıxar' : 'Bu istifadəçini blokla',
                  style: TextStyle(
                    color: isBlocked ? AppColors.green : AppColors.red,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Center(
            child: AvatarBadge(
              initials: user.initials,
              size: 86,
              avatar: state.avatarById(user.avatarId),
              imageBase64: user.profileImageBase64,
              isOnline: user.isOnline,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              user.fullName,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: context.primaryText,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: StatusPill(
              text: user.isOnline ? '● Onlayn' : '● Oflayn',
              bgColor: user.isOnline
                  ? AppColors.greenSoft
                  : const Color(0xFFE9EEF5),
              textColor: user.isOnline ? AppColors.green : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: StatusPill(
              text:
                  'İxtisas: ${user.specialty}${user.department.isNotEmpty ? ' • ${user.department}' : ''}',
              bgColor: context.isDark
                  ? AppColors.surfaceTintDark
                  : const Color(0xFFE7ECF6),
              textColor: context.primaryText,
            ),
          ),
          if (user.facility.isNotEmpty) ...[
            const SizedBox(height: 6),
            Center(
              child: Text(
                'Müəssisə: ${user.facility}',
                style: TextStyle(color: context.mutedText, fontSize: 13.5),
              ),
            ),
          ],
          if (state.displayEmailFor(user).isNotEmpty) ...[
            const SizedBox(height: 6),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    user.emailVerified
                        ? Icons.verified_rounded
                        : Icons.mail_outline_rounded,
                    size: 15,
                    color: user.emailVerified
                        ? AppColors.green
                        : context.mutedText,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    state.displayEmailFor(user),
                    style: TextStyle(color: context.mutedText, fontSize: 13),
                  ),
                  if (user.hideEmail && state.hasAnyAdminAccess) ...[
                    const SizedBox(width: 6),
                    const StatusPill(
                      text: 'Gizli (Admin)',
                      bgColor: AppColors.purpleSoft,
                      textColor: AppColors.purple,
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _inviteSheet(context, user),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 17),
                  label: Text(state.tr('invite_to_room'),
                      style: const TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    minimumSize: const Size(0, 46),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _joinSheet(context, user),
                  icon: const Icon(Icons.meeting_room_outlined, size: 17),
                  label: Text(state.tr('join_room'),
                      style: const TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                    minimumSize: const Size(0, 46),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChatScreen(otherUserId: user.id),
              ),
            ),
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
            label: Text(state.tr('new_message')),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 44),
            ),
          ),
          const SizedBox(height: 22),

          Text(
            'Görünən otaqlar (Açıq / Şifrəli)',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: context.primaryText,
            ),
          ),
          const SizedBox(height: 8),
          if (joinable.isEmpty)
            Text(
              'Açıq və ya şifrəli otaq yoxdur.',
              style: TextStyle(color: context.mutedText),
            )
          else
            ...joinable.map(
              (r) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.softBorder),
                ),
                child: ListTile(
                  leading: RoomIconTile(
                    iconKey: r.iconKey,
                    size: 42,
                    avatar: state.avatarById(r.avatarId),
                  ),
                  title: Text(r.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle:
                      Text('${r.hospitalName} • ${r.memberIds.length} üzv'),
                  trailing: PrivacyLockIcon(roomType: r.roomType),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
