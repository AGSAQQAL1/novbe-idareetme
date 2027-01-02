import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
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
  DirectMessage? _replyingTo;
  String? _replyAuthorName;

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

  void _setReply(DirectMessage m, String authorName) {
    setState(() {
      _replyingTo = m;
      _replyAuthorName = authorName;
    });
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    final reply = _replyingTo;
    final replyAuthor = _replyAuthorName;
    _msgCtrl.clear();
    setState(() {
      _replyingTo = null;
      _replyAuthorName = null;
    });
    final err = await context.read<AppState>().sendDirectMessageAsync(
          widget.otherUserId,
          text,
          replyToId: reply?.id,
          replyToAuthorName: replyAuthor,
          replyToPreview: reply?.body,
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
                      final senderName =
                          isMine ? me.fullName : other.fullName;
                      return GestureDetector(
                        onLongPress: () => _setReply(m, senderName),
                        child: Align(
                          alignment: isMine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (isMine)
                                IconButton(
                                  tooltip: 'Cavab ver (sitat)',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: Icon(
                                    Icons.reply_rounded,
                                    size: 16,
                                    color: context.mutedText
                                        .withValues(alpha: 0.7),
                                  ),
                                  onPressed: () => _setReply(m, senderName),
                                ),
                              Flexible(
                                child: Container(
                                  constraints: BoxConstraints(
                                    maxWidth:
                                        MediaQuery.of(context).size.width *
                                            0.74,
                                  ),
                                  margin: const EdgeInsets.only(
                                      bottom: 8, left: 4, right: 4),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: isMine
                                        ? AppColors.primaryBlue
                                        : context.cardBg,
                                    borderRadius:
                                        BorderRadius.circular(16).copyWith(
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (m.replyToPreview != null &&
                                          m.replyToPreview!.isNotEmpty)
                                        Container(
                                          margin:
                                              const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.fromLTRB(
                                              8, 5, 8, 5),
                                          decoration: BoxDecoration(
                                            color: isMine
                                                ? Colors.white
                                                    .withValues(alpha: 0.16)
                                                : context.tintBlueBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border(
                                              left: BorderSide(
                                                color: isMine
                                                    ? Colors.white
                                                    : AppColors.primaryBlue,
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              if ((m.replyToAuthorName ?? '')
                                                  .isNotEmpty)
                                                Text(
                                                  m.replyToAuthorName!,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: isMine
                                                        ? Colors.white
                                                        : AppColors.primaryBlue,
                                                  ),
                                                ),
                                              Text(
                                                m.replyToPreview!,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: isMine
                                                      ? Colors.white70
                                                      : context.mutedText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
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
                              ),
                              if (!isMine)
                                IconButton(
                                  tooltip: 'Cavab ver (sitat)',
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: Icon(
                                    Icons.reply_rounded,
                                    size: 16,
                                    color: context.mutedText
                                        .withValues(alpha: 0.7),
                                  ),
                                  onPressed: () => _setReply(m, senderName),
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_replyingTo != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                      decoration: BoxDecoration(
                        color: context.tintBlueBg,
                        border: Border(
                          top: BorderSide(color: context.softBorder),
                          left: const BorderSide(
                              color: AppColors.primaryBlue, width: 4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cavab: ${_replyAuthorName ?? ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primaryBlue,
                                  ),
                                ),
                                Text(
                                  _replyingTo!.body,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () => setState(() {
                              _replyingTo = null;
                              _replyAuthorName = null;
                            }),
                          ),
                        ],
                      ),
                    ),
                  Container(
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
                ],
              ),
            ),
        ],
      ),
    );
  }
}
