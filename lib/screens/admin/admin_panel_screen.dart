import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../rooms/room_detail_screen.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  late TextEditingController _rulesCtrl;

  @override
  void initState() {
    super.initState();
    _rulesCtrl = TextEditingController(
      text: context.read<AppState>().platformRules,
    );
  }

  @override
  void dispose() {
    _rulesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (!state.isCurrentAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin Paneli')),
        body: const Center(
          child: Text('Bu bölməyə yalnız Admin daxil ola bilər.'),
        ),
      );
    }

    final rooms = state.allRooms;
    final users = state.allUsers;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.teal),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Admin Paneli'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Bütün Otaqlar Card matching mockup photo-20261231-065055-778ab8.png
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bütün Otaqlar',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'İstənilən otağa xəbərdarlıqsız (görünməz) daxil olmaq üçün toxunun.',
                  style: TextStyle(fontSize: 12, color: context.mutedText),
                ),
                const SizedBox(height: 12),
                ...rooms.map((r) {
                  final badgeBg = r.roomType == RoomType.publicRoom
                      ? AppColors.teal
                      : r.roomType == RoomType.passwordRoom
                          ? AppColors.amber
                          : AppColors.purple;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: context.isDark
                          ? const Color(0xFF141D2E)
                          : const Color(0xFFFDFEFE),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: context.softBorder),
                    ),
                    child: ListTile(
                      onTap: () {
                        final inspected =
                            state.adminInspectRoomInvisibly(r.id);
                        if (inspected != null) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => RoomDetailScreen(
                                roomId: inspected.id,
                                isInvisibleAdmin: true,
                              ),
                            ),
                          );
                        }
                      },
                      title: Text(
                        r.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${r.memberIds.length} iştirakçı • ${r.hospitalName}',
                        style:
                            TextStyle(fontSize: 12, color: context.mutedText),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusPill(
                            text: r.roomType.adminBadge,
                            bgColor: badgeBg,
                            textColor: Colors.white,
                          ),
                          if (r.roomType == RoomType.passwordRoom) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.lock_rounded,
                                color: AppColors.amber, size: 18),
                          ],
                          if (r.roomType == RoomType.inviteOnly) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.shield_outlined,
                                color: AppColors.purple, size: 18),
                          ],
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // İstifadəçilər Card matching mockup with Block/Unblock controls
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'İstifadəçilər',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.primaryText,
                  ),
                ),
                const SizedBox(height: 10),
                ...users.map((u) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        AvatarBadge(
                          initials: u.initials,
                          size: 44,
                          bgColor: u.isBlocked
                              ? AppColors.red
                              : u.isAdmin
                                  ? AppColors.teal
                                  : const Color(0xFF475569),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      u.fullName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                  if (u.isAdmin) ...[
                                    const SizedBox(width: 6),
                                    const StatusPill(
                                      text: 'Admin',
                                      bgColor: AppColors.tealSurface,
                                      textColor: AppColors.teal,
                                    ),
                                  ],
                                  if (u.isBlocked) ...[
                                    const SizedBox(width: 6),
                                    const StatusPill(
                                      text: 'Bloklanıb',
                                      bgColor: AppColors.redSoft,
                                      textColor: AppColors.red,
                                    ),
                                  ],
                                ],
                              ),
                              if (u.email.isNotEmpty)
                                Text(
                                  u.email,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.mutedText,
                                  ),
                                ),
                              if (u.phone.isNotEmpty)
                                Text(
                                  u.phone,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.mutedText,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!u.isAdmin)
                          TextButton(
                            onPressed: () {
                              state.adminToggleBlockUser(u.id);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    u.isBlocked
                                        ? '${u.fullName} blokdan çıxarıldı.'
                                        : '${u.fullName} bloklandı.',
                                  ),
                                ),
                              );
                            },
                            child: Text(
                              u.isBlocked ? 'Aktiv et' : 'Blokla',
                              style: TextStyle(
                                color: u.isBlocked
                                    ? AppColors.green
                                    : AppColors.red,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Qaydalar İdarəetməsi (starts strictly empty until Admin writes rules!)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Qaydalar İdarəetməsi',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sistemdə ilkin olaraq boşdur. Yazdığınız qaydalar bütün istifadəçilərə göstəriləcək.',
                  style: TextStyle(fontSize: 12, color: context.mutedText),
                ),
                const SizedBox(height: 10),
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
                      const SnackBar(
                        content: Text('Qaydalar yadda saxlanıldı.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Qaydaları yadda saxla'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.teal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
