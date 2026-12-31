import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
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
              child: const Text('Ləğv et'),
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
        final err = state.joinRoom(room.id);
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
            title: Text('${room.name} (Şifrəli otaq)'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Bu otağa qoşulmaq üçün şifrəni daxil edin:'),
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
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Ləğv et'),
              ),
              ElevatedButton(
                onPressed: () {
                  final err = state.joinRoom(room.id, password: passCtrl.text);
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
    final rooms = state.searchRooms(_searchCtrl.text);
    final uid = state.currentUserId;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Otaqlar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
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
                    hintText: 'otaq axtar',
                    suffixIcon: _searchCtrl.text.isNotEmpty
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
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CreateRoomScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text(
                      'YENİ OTAQ YARAT',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.buttonBlue,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: rooms.isEmpty
                ? Center(
                    child: Text(
                      'Axtarışa uyğun otaq tapılmadı.',
                      style: TextStyle(color: context.mutedText),
                    ),
                  )
                : ListView.separated(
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
                              RoomIconTile(iconKey: r.iconKey, size: 56),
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
                                            text: 'Üzv',
                                            bgColor: context.isDark
                                                ? AppColors.primaryBlue
                                                    .withValues(alpha: 0.22)
                                                : const Color(0xFFE3EEFD),
                                            textColor: AppColors.primaryBlue,
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${r.hospitalName} • ${r.shiftKind.shortLabel}',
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
                                          '${r.memberIds.length} iştirakçı',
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
                  ),
          ),
        ],
      ),
    );
  }
}
