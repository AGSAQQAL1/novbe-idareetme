import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../profile/user_profile_screen.dart';
import 'chat_screen.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _startNewChatSheet(BuildContext context) {
    final state = context.read<AppState>();
    final pickerCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final q = pickerCtrl.text.trim();
          final users = q.isEmpty
              ? state.visibleConnectedUsers()
              : state.searchUsers(q);
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Yeni şəxsi mesaj',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: pickerCtrl,
                    onChanged: (_) => setSheet(() {}),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'Ad, soyad və ya ixtisas üzrə axtar...',
                    ),
                  ),
                  if (q.isEmpty && !state.hasAnyAdminAccess) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Yalnız ortaq otaq və ya mesajlaşdığınız şəxslər göstərilir. Digərlərini axtarışla tapın.',
                      style: TextStyle(fontSize: 11.5, color: context.mutedText),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (users.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          q.isEmpty
                              ? 'Hələ əlaqəli istifadəçi yoxdur. Digər istifadəçiləri axtarışla tapa bilərsiniz.'
                              : 'Axtarışa uyğun istifadəçi tapılmadı.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 12.5, color: context.mutedText),
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: users.length,
                        itemBuilder: (_, idx) {
                          final u = users[idx];
                          final blockReason = state.canMessageUser(u.id);
                          return ListTile(
                            leading: AvatarBadge(
                              initials: u.initials,
                              size: 42,
                              avatar: state.avatarById(u.avatarId),
                              imageBase64: u.profileImageBase64,
                              isOnline: u.isOnline,
                            ),
                            title: Text(u.fullName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            subtitle: Text(
                              blockReason ?? '${u.specialty} • ${u.facility}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: blockReason != null
                                    ? AppColors.red
                                    : context.mutedText,
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ChatScreen(otherUserId: u.id),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                ],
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
    final partners = state.conversationPartners();
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = partners.where((u) {
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          u.specialty.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(state.tr('messages')),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_square),
            tooltip: state.tr('new_message'),
            onPressed: () => _startNewChatSheet(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Söhbət axtar...',
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 54,
                          color: context.mutedText.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Hələ mesajlaşma yoxdur.',
                          style: TextStyle(color: context.mutedText),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _startNewChatSheet(context),
                          icon: const Icon(Icons.message_rounded, size: 18),
                          label: Text(state.tr('new_message')),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(160, 44),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, idx) {
                      final u = filtered[idx];
                      final msgs = state.conversationWith(u.id);
                      final last = msgs.isNotEmpty ? msgs.last : null;
                      final unread = msgs
                          .where(
                            (m) =>
                                m.fromUserId == u.id &&
                                m.toUserId == state.currentUserId &&
                                !m.isRead,
                          )
                          .length;

                      return Container(
                        decoration: BoxDecoration(
                          color: context.cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.softBorder),
                        ),
                        child: ListTile(
                          leading: GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    UserProfileScreen(userId: u.id),
                              ),
                            ),
                            child: AvatarBadge(
                              initials: u.initials,
                              size: 46,
                              avatar: state.avatarById(u.avatarId),
                              imageBase64: u.profileImageBase64,
                              isOnline: u.isOnline,
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          UserProfileScreen(userId: u.id),
                                    ),
                                  ),
                                  child: Text(
                                    u.fullName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              if (last != null)
                                Text(
                                  AzDates.relativeTime(last.createdAt),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.mutedText,
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  last?.body ?? u.specialty,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: unread > 0
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    color: unread > 0
                                        ? context.primaryText
                                        : context.mutedText,
                                  ),
                                ),
                              ),
                              if (unread > 0)
                                Container(
                                  margin: const EdgeInsets.only(left: 8),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryBlue,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '$unread',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(otherUserId: u.id),
                              ),
                            );
                          },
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
