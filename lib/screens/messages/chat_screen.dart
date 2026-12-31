import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../profile/user_profile_screen.dart';

class ChatScreen extends StatefulWidget {
  final String otherUserId;
  const ChatScreen({super.key, required this.otherUserId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().markConversationRead(widget.otherUserId);
    });
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    _msgCtrl.clear();
    final err = await context.read<AppState>().sendDirectMessageAsync(
          widget.otherUserId,
          text,
        );
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final other = state.userById(widget.otherUserId);
    final me = state.currentUser;
    if (other == null || me == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mesaj')),
        body: const Center(child: Text('İstifadəçi tapılmadı.')),
      );
    }

    final isBlockedByMe = me.blockedUserIds.contains(other.id);
    final restriction = state.canMessageUser(other.id);
    final messages = state.conversationWith(other.id);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => UserProfileScreen(userId: other.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Row(
              children: [
                AvatarBadge(
                  initials: other.initials,
                  size: 36,
                  avatar: state.avatarById(other.avatarId),
                  imageBase64: other.profileImageBase64,
                  isOnline: other.isOnline,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        other.fullName,
                        style: const TextStyle(fontSize: 16),
                      ),
                      Text(
                        other.isOnline
                            ? 'Onlayn'
                            : (other.lastSeen != null
                                ? 'Son görülmə: ${AzDates.relativeTime(other.lastSeen!)}'
                                : other.specialty),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: other.isOnline
                              ? AppColors.green
                              : context.mutedText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'block') {
                state.togglePersonalBlock(other.id);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      isBlockedByMe
                          ? '${other.fullName} blokdan çıxarıldı.'
                          : '${other.fullName} bloklandı.',
                    ),
                  ),
                );
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'block',
                child: Text(
                  isBlockedByMe ? 'Blokdan çıxar' : 'Bu şəxsi blokla',
                  style: TextStyle(
                    color: isBlockedByMe ? AppColors.green : AppColors.red,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      'Söhbətə ilk mesajı göndərin.',
                      style: TextStyle(color: context.mutedText),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (_, idx) {
                      final m = messages[idx];
                      final isMine = m.fromUserId == me.id;
                      return Align(
                        alignment: isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.76,
                          ),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isMine
                                ? AppColors.primaryBlue
                                : context.cardBg,
                            borderRadius: BorderRadius.circular(16).copyWith(
                              bottomRight: isMine
                                  ? const Radius.circular(4)
                                  : const Radius.circular(16),
                              bottomLeft: !isMine
                                  ? const Radius.circular(4)
                                  : const Radius.circular(16),
                            ),
                            border: isMine
                                ? null
                                : Border.all(color: context.softBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                m.body,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  color: isMine
                                      ? Colors.white
                                      : context.primaryText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    AzDates.relativeTime(m.createdAt),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isMine
                                          ? Colors.white70
                                          : context.mutedText,
                                    ),
                                  ),
                                  if (isMine) ...[
                                    const SizedBox(width: 4),
                                    Icon(
                                      m.deliveryStatus == 'sent'
                                          ? Icons.done_rounded
                                          : Icons.done_all_rounded,
                                      size: 14,
                                      color: m.deliveryStatus == 'read'
                                          ? const Color(0xFF4ADE80)
                                          : Colors.white70,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (restriction != null)
            Container(
              width: double.infinity,
              color: AppColors.redSoft,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                restriction,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.red,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  border: Border(top: BorderSide(color: context.softBorder)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Mesajınızı yazın...',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _send,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                      ),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
