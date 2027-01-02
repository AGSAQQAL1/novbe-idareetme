import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../home/announcements_hub_screen.dart';
import '../messages/chat_screen.dart';
import '../rooms/room_detail_screen.dart';
import '../rooms/shift_reminder_tracker_screen.dart';
import '../schedule/my_shifts_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationType? _filter;
  final Set<String> _expandedOfferIds = {};
  final Set<String> _expandedPanelIds = {};

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kateqoriyaya görə filtrlə',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Hamısı'),
                  selected: _filter == null,
                  onSelected: (_) {
                    setState(() => _filter = null);
                    Navigator.pop(ctx);
                  },
                ),
                _filterChip(ctx, NotificationType.shiftReminder, 'Növbə xatırlatması'),
                _filterChip(ctx, NotificationType.shiftReplacementOffer, 'Əvəzetmə sorğusu'),
                _filterChip(ctx, NotificationType.shiftReminderOwnerAlert, 'Cavab izləmə'),
                _filterChip(ctx, NotificationType.absenceAlert, 'Gələ bilməmə'),
                _filterChip(ctx, NotificationType.vacantOffer, 'Boş növbə təklifi'),
                _filterChip(ctx, NotificationType.scheduleChange, 'Cədvəl dəyişikliyi'),
                _filterChip(ctx, NotificationType.joinRequest, 'Giriş sorğusu'),
                _filterChip(ctx, NotificationType.monthlySchedule, 'Yeni növbə elanı'),
                _filterChip(ctx, NotificationType.conflict, 'Toqquşma'),
                _filterChip(ctx, NotificationType.invite, 'Dəvət'),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(BuildContext ctx, NotificationType t, String label) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == t,
      onSelected: (_) {
        setState(() => _filter = t);
        Navigator.pop(ctx);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    var items = state.notificationsForCurrentUser();
    if (_filter != null) {
      items = items.where((n) => n.type == _filter).toList();
    }

    final absenceAlerts = items
        .where((n) =>
            n.type == NotificationType.absenceAlert ||
            n.type == NotificationType.vacantOffer)
        .toList();
    final announcementItems = items
        .where((n) =>
            n.type == NotificationType.monthlySchedule ||
            n.type == NotificationType.newAnnouncement)
        .toList();
    final otherItems = items
        .where((n) =>
            n.type != NotificationType.absenceAlert &&
            n.type != NotificationType.vacantOffer &&
            n.type != NotificationType.monthlySchedule &&
            n.type != NotificationType.newAnnouncement)
        .toList();

    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Text(
          state.tr('nav_notifs'),
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: context.isDark ? Colors.white : AppColors.navyDark,
          ),
        ),
        actions: [
          if (state.unreadNotificationCount > 0)
            TextButton(
              onPressed: () => state.markAllNotificationsRead(),
              child: const Text(
                'Hamısını oxunmuş et',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
          if (items.isNotEmpty)
            IconButton(
              tooltip: 'Hamısını sil',
              icon: const Icon(
                Icons.delete_sweep_outlined,
                color: AppColors.red,
                size: 22,
              ),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Bütün bildirişləri sil'),
                    content: const Text(
                      'Siyahıdakı bütün bildirişlər birdəfəlik silinəcək. Davam edilsin?',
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
                        child: const Text('Hamısını sil'),
                      ),
                    ],
                  ),
                );
                if (ok == true) {
                  state.deleteAllNotifications();
                }
              },
            ),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.softBorder),
              ),
              child: const Icon(Icons.filter_alt_outlined, size: 20),
            ),
            onPressed: _showFilterSheet,
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: items.isEmpty
          ? Center(
              child: Text(
                'Bildiriş yoxdur.',
                style: TextStyle(color: context.mutedText),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 26),
              children: [
                if (absenceAlerts.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.amberCard,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Növbəyə gələ bilməmə\nxəbərdarlıqları',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            Icon(Icons.warning_amber_rounded,
                                color: Colors.white, size: 30),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...absenceAlerts.map((n) {
                          final alert = n.relatedId != null
                              ? state.absenceAlertById(n.relatedId!)
                              : null;
                          final card =
                              (n.type == NotificationType.absenceAlert &&
                                      alert != null)
                                  ? _buildOwnerTrackingCard(state, n, alert)
                                  : _buildInteractiveOfferCard(state, n, alert);
                          return _wrapDismissible(state, n, card);
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                ...otherItems.map((n) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _wrapDismissible(
                        state,
                        n,
                        _buildStandardAlertCard(state, n),
                      ),
                    )),
                if (announcementItems.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.blueCard,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Column(
                      children: announcementItems.map((n) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _wrapDismissible(
                            state,
                            n,
                            InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _openNotificationTarget(state, n),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: context.cardBg,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const StatusPill(
                                          text: 'Yeni növbə elanı',
                                          bgColor: AppColors.blueCard,
                                          textColor: Colors.white,
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          tooltip: 'Sil',
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 19,
                                            color: AppColors.red,
                                          ),
                                          onPressed: () =>
                                              state.deleteNotification(n.id),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      n.title,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: context.primaryText,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      n.body,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: context.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _wrapDismissible(AppState state, AppNotification n, Widget child) {
    return Dismissible(
      key: ValueKey('notif_${n.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: AppColors.red,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_rounded, color: Colors.white),
            SizedBox(width: 6),
            Text(
              'Sil',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      onDismissed: (_) => state.deleteNotification(n.id),
      child: child,
    );
  }

  Widget _buildOwnerTrackingCard(
    AppState state,
    AppNotification n,
    AbsenceAlert alert,
  ) {
    final isExpanded = _expandedPanelIds.contains(n.id);
    final coming = alert.comingUserIds;
    final notComing = alert.notComingUserIds;
    final total = (coming.length + notComing.length).clamp(1, 999);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        onTap: () {
          state.markNotificationRead(n.id);
          setState(() {
            isExpanded
                ? _expandedPanelIds.remove(n.id)
                : _expandedPanelIds.add(n.id);
          });
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  AzDates.relativeTime(n.createdAt),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.mutedText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: context.mutedText,
                ),
                const Spacer(),
                const Icon(Icons.warning_amber_rounded,
                    color: AppColors.amberCard, size: 18),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              n.title,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: context.primaryText,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (coming.isNotEmpty)
                  Expanded(
                    flex: coming.length,
                    child: Container(
                      height: 8,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: AppColors.green,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                if (notComing.isNotEmpty)
                  Expanded(
                    flex: notComing.length,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.red,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                if (coming.isEmpty && notComing.isEmpty)
                  Expanded(
                    flex: total,
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: context.softBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${coming.length} nəfər gəlir • ${notComing.length} nəfər gələ bilmir',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: context.primaryText,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                StatusPill(
                  text: 'Gəlir: ${coming.length}',
                  bgColor: AppColors.greenSoft,
                  textColor: AppColors.green,
                ),
                const SizedBox(width: 8),
                StatusPill(
                  text: 'Gələ bilmir: ${notComing.length}',
                  bgColor: AppColors.redSoft,
                  textColor: AppColors.red,
                ),
                const Spacer(),
                if (n.roomId != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => _openNotificationTarget(state, n),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: const Text('Otağa keç',
                        style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(Icons.circle, color: AppColors.green, size: 11),
                  const SizedBox(width: 6),
                  Text(
                    'Gələcəklər (${coming.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...coming.map((uid) {
                final u = state.userById(uid);
                return _attendanceRow(
                  u?.initials ?? 'İ',
                  u?.fullName ?? uid,
                  u?.specialty ?? '',
                  isComing: true,
                  highlighted: false,
                );
              }),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.cancel_rounded,
                      color: AppColors.red, size: 14),
                  const SizedBox(width: 6),
                  Text(
                    'Gələ bilməyənlər (${notComing.length})',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...notComing.map((uid) {
                final u = state.userById(uid);
                return _attendanceRow(
                  u?.initials ?? 'İ',
                  u?.fullName ?? uid,
                  u?.specialty ?? '',
                  isComing: false,
                  highlighted: uid == alert.absentUserId,
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _attendanceRow(
    String initials,
    String name,
    String role, {
    required bool isComing,
    required bool highlighted,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.redSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          AvatarBadge(
            initials: initials,
            size: 28,
            bgColor: isComing ? AppColors.greenSoft : AppColors.redSoft,
            textColor: isComing ? AppColors.green : AppColors.red,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(color: context.primaryText, fontSize: 13),
                children: [
                  TextSpan(
                    text: name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (role.isNotEmpty) TextSpan(text: ' — $role'),
                ],
              ),
            ),
          ),
          Icon(
            isComing ? Icons.check_rounded : Icons.close_rounded,
            color: isComing ? AppColors.green : AppColors.red,
            size: 19,
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveOfferCard(
    AppState state,
    AppNotification n,
    AbsenceAlert? alert,
  ) {
    final isExpanded = _expandedOfferIds.contains(n.id);
    final myChoice = alert?.userResponses[state.currentUserId];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        onTap: () {
          state.markNotificationRead(n.id);
          setState(() {
            isExpanded
                ? _expandedOfferIds.remove(n.id)
                : _expandedOfferIds.add(n.id);
          });
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    '${n.title} ${n.body}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: context.primaryText,
                    ),
                  ),
                ),
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: context.mutedText,
                ),
              ],
            ),
            if (myChoice != null) ...[
              const SizedBox(height: 8),
              StatusPill(
                text: myChoice == 'accepted'
                    ? 'Qəbul edildi — növbə sizə təyin olundu'
                    : 'Rədd edildi',
                bgColor: myChoice == 'accepted'
                    ? AppColors.greenSoft
                    : AppColors.redSoft,
                textColor: myChoice == 'accepted'
                    ? AppColors.green
                    : AppColors.red,
              ),
            ],
            if (isExpanded && alert != null && myChoice == null) ...[
              const SizedBox(height: 12),
              Text(
                'Cavabınızı seçin:',
                style: TextStyle(
                  fontSize: 13,
                  color: context.mutedText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        state.respondToVacantOffer(alert.id, accept: true);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Təşəkkürlər! Növbə sizə təyin olundu və təqvimə əlavə edildi.'),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navyDark,
                        minimumSize: const Size(0, 44),
                      ),
                      child: const Text('Hə, götürürəm',
                          style: TextStyle(fontSize: 13)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        state.respondToVacantOffer(alert.id, accept: false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Cavabınız otaq sahibinə göndərildi.'),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        side: BorderSide(color: context.primaryText),
                      ),
                      child: Text(
                        'Götürə bilmərəm',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: context.primaryText,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openNotificationTarget(AppState state, AppNotification n) {
    state.markNotificationRead(n.id);
    switch (n.type) {
      case NotificationType.directMessage:
        if (n.relatedId != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChatScreen(otherUserId: n.relatedId!),
            ),
          );
        }
        return;
      case NotificationType.shiftReminderOwnerAlert:
        if (n.roomId != null) {
          final room = state.roomById(n.roomId!);
          final isOwner =
              room != null &&
              (room.ownerId == state.currentUserId || state.isCurrentAdmin);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => isOwner
                  ? ShiftReminderTrackerScreen(roomId: n.roomId!)
                  : RoomDetailScreen(roomId: n.roomId!, initialTab: 1),
            ),
          );
        }
        return;
      case NotificationType.conflict:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const MyShiftsScreen()),
        );
        return;
      case NotificationType.shiftReminder:
      case NotificationType.shiftReplacementOffer:
      case NotificationType.scheduleChange:
      case NotificationType.monthlySchedule:
        if (n.roomId != null && state.roomById(n.roomId!) != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  RoomDetailScreen(roomId: n.roomId!, initialTab: 1),
            ),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const MyShiftsScreen()),
          );
        }
        return;
      case NotificationType.newAnnouncement:
        if (n.roomId != null && state.roomById(n.roomId!) != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  RoomDetailScreen(roomId: n.roomId!, initialTab: 0),
            ),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AnnouncementsHubScreen()),
          );
        }
        return;
      case NotificationType.invite:
      case NotificationType.joinRequest:
        if (n.roomId != null && state.roomById(n.roomId!) != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  RoomDetailScreen(roomId: n.roomId!, initialTab: 2),
            ),
          );
        }
        return;
      case NotificationType.absenceAlert:
      case NotificationType.vacantOffer:
        if (n.roomId != null && state.roomById(n.roomId!) != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  RoomDetailScreen(roomId: n.roomId!, initialTab: 1),
            ),
          );
        }
        return;
      case NotificationType.emptySlot:
      case NotificationType.swapRequest:
      case NotificationType.reminder:
        if (n.roomId != null && state.roomById(n.roomId!) != null) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  RoomDetailScreen(roomId: n.roomId!, initialTab: 1),
            ),
          );
        } else {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const MyShiftsScreen()),
          );
        }
        return;
    }
  }

  Widget _buildStandardAlertCard(AppState state, AppNotification n) {
    final isConflict = n.type == NotificationType.conflict;
    final isInvite = n.type == NotificationType.invite;
    final isJoinReq = n.type == NotificationType.joinRequest;
    final isDM = n.type == NotificationType.directMessage;
    final isSchedChange = n.type == NotificationType.scheduleChange;
    final isShiftRem = n.type == NotificationType.shiftReminder;
    final isOwnerRemAlert = n.type == NotificationType.shiftReminderOwnerAlert;
    final isReplaceOffer = n.type == NotificationType.shiftReplacementOffer;

    final invite =
        isInvite && n.relatedId != null ? state.inviteById(n.relatedId!) : null;
    final joinReq = isJoinReq && n.relatedId != null
        ? state.joinRequestById(n.relatedId!)
        : null;
    final reminderRec =
        (isShiftRem || isOwnerRemAlert || isReplaceOffer) && n.relatedId != null
            ? state.reminderById(n.relatedId!)
            : null;
    final myRemResp = reminderRec?.responses[state.currentUserId];

    final isUnread = !n.isRead;
    final accentColor = isConflict
        ? AppColors.red
        : (isShiftRem || isReplaceOffer)
            ? AppColors.amberCard
            : (isSchedChange || isOwnerRemAlert)
                ? AppColors.teal
                : AppColors.primaryBlue;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openNotificationTarget(state, n),
      child: Opacity(
        opacity: isUnread ? 1.0 : 0.78,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: !isUnread
                ? (context.isDark
                    ? const Color(0xFF141C2B)
                    : const Color(0xFFF4F6FA))
                : isConflict
                    ? AppColors.redSoft
                        .withValues(alpha: context.isDark ? 0.25 : 1)
                    : (isShiftRem || isReplaceOffer)
                        ? AppColors.amberSoft
                            .withValues(alpha: context.isDark ? 0.22 : 0.85)
                        : (isSchedChange || isOwnerRemAlert)
                            ? AppColors.tealSurface
                                .withValues(alpha: context.isDark ? 0.24 : 1)
                            : context.tintBlueBg,
            borderRadius: BorderRadius.circular(18),
            border: Border(
              top: BorderSide(
                color: isUnread
                    ? accentColor.withValues(alpha: 0.45)
                    : context.softBorder,
              ),
              right: BorderSide(
                color: isUnread
                    ? accentColor.withValues(alpha: 0.45)
                    : context.softBorder,
              ),
              bottom: BorderSide(
                color: isUnread
                    ? accentColor.withValues(alpha: 0.45)
                    : context.softBorder,
              ),
              left: BorderSide(
                color: isUnread ? accentColor : context.softBorder,
                width: isUnread ? 4.5 : 1.0,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (isUnread)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Icon(
                    isConflict
                        ? Icons.error_outline_rounded
                        : isInvite
                            ? Icons.mail_outline_rounded
                            : isJoinReq
                                ? Icons.person_add_outlined
                                : isDM
                                    ? Icons.chat_bubble_outline_rounded
                                    : isShiftRem
                                        ? Icons.alarm_rounded
                                        : isReplaceOffer
                                            ? Icons.swap_horiz_rounded
                                            : isOwnerRemAlert
                                                ? Icons.track_changes_rounded
                                                : isSchedChange
                                                    ? Icons.event_repeat_rounded
                                                    : Icons
                                                        .info_outline_rounded,
                    color: isUnread ? accentColor : context.mutedText,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      n.title,
                      style: TextStyle(
                        fontWeight:
                            isUnread ? FontWeight.w800 : FontWeight.w500,
                        fontSize: 14.5,
                        color: isUnread
                            ? (isConflict ? AppColors.red : context.primaryText)
                            : context.mutedText,
                      ),
                    ),
                  ),
                  Text(
                    AzDates.relativeTime(n.createdAt),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight:
                          isUnread ? FontWeight.w700 : FontWeight.w400,
                      color: isUnread ? accentColor : context.mutedText,
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Sil',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: AppColors.red,
                  ),
                  onPressed: () => state.deleteNotification(n.id),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              n.body,
              style: TextStyle(fontSize: 13, color: context.mutedText),
            ),
            if (isShiftRem && reminderRec != null) ...[
              const SizedBox(height: 10),
              if (myRemResp != null)
                StatusPill(
                  text: myRemResp == 'coming'
                      ? 'Cavabınız: Növbəyə gələ biləcəm'
                      : 'Cavabınız: Gələ bilməyəcəm',
                  bgColor: myRemResp == 'coming'
                      ? AppColors.greenSoft
                      : AppColors.redSoft,
                  textColor: myRemResp == 'coming'
                      ? AppColors.green
                      : AppColors.red,
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final err = await state.respondToShiftReminder(
                            reminderRec.id,
                            coming: true,
                          );
                          state.markNotificationRead(n.id);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err ??
                                  'Təsdiq edildi! Otaq sahibinə bildiriş göndərildi.'),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          minimumSize: const Size(0, 40),
                        ),
                        child: const Text('Növbəyə gələ biləcəm',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final err = await state.respondToShiftReminder(
                            reminderRec.id,
                            coming: false,
                          );
                          state.markNotificationRead(n.id);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err ??
                                  'Otaq sahibinə gələ bilməyəcəyiniz bildirildi.'),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.red,
                          minimumSize: const Size(0, 40),
                        ),
                        child: const Text('Gələ bilməyəcəm',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
            ],
            if (isOwnerRemAlert && reminderRec != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (reminderRec.status == 'cant_come' &&
                      !reminderRec.sharedWithOthers)
                    ElevatedButton.icon(
                      onPressed: () async {
                        final err = await state
                            .shareReminderWithOthers(reminderRec.id);
                        state.markNotificationRead(n.id);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(err ??
                                'Sorğu digər iştirakçılara göndərildi!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.share_rounded, size: 16),
                      label: const Text('Digərləri ilə paylaş',
                          style: TextStyle(fontSize: 12.5)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        minimumSize: const Size(0, 38),
                      ),
                    ),
                  if (n.roomId != null)
                    OutlinedButton.icon(
                      onPressed: () {
                        state.markNotificationRead(n.id);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ShiftReminderTrackerScreen(
                                roomId: n.roomId!),
                          ),
                        );
                      },
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('İzləmə paneli',
                          style: TextStyle(fontSize: 12.5)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                      ),
                    ),
                ],
              ),
            ],
            if (isReplaceOffer && reminderRec != null) ...[
              const SizedBox(height: 10),
              if (reminderRec.status == 'replaced')
                StatusPill(
                  text:
                      'Qəbul edilib (${state.userById(reminderRec.acceptedByUserId ?? '')?.fullName ?? 'Əməkdaş'})',
                  bgColor: AppColors.greenSoft,
                  textColor: AppColors.green,
                )
              else if (myRemResp == 'cant_come')
                const StatusPill(
                  text: 'Cavabınız: Gələ bilməyəcəm',
                  bgColor: AppColors.redSoft,
                  textColor: AppColors.red,
                )
              else if (reminderRec.originalUserId != state.currentUserId)
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          final err = await state
                              .acceptShiftReplacement(reminderRec.id);
                          state.markNotificationRead(n.id);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err ??
                                  'Təsdiqləndi! Növbə avtomatik sizin adınıza keçirildi.'),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.green,
                          minimumSize: const Size(0, 40),
                        ),
                        child: const Text('Gələ biləcəm (qəbul et)',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final err = await state.respondToShiftReminder(
                            reminderRec.id,
                            coming: false,
                          );
                          state.markNotificationRead(n.id);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(err ??
                                  'Cavabınız otaq sahibinə göndərildi.'),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                        ),
                        child: const Text('Gələ bilməyəcəm',
                            style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ],
                ),
            ],
            if (invite != null && invite.status == InviteStatus.pending) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        state.respondToInvite(invite.id, accept: true);
                        state.markNotificationRead(n.id);
                        if (n.roomId != null) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  RoomDetailScreen(roomId: n.roomId!),
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        minimumSize: const Size(0, 40),
                      ),
                      child: const Text('Qəbul et'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        state.respondToInvite(invite.id, accept: false);
                        state.markNotificationRead(n.id);
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      child: const Text('İmtina et'),
                    ),
                  ),
                ],
              ),
            ],
            if (joinReq != null && joinReq.status == InviteStatus.pending) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        state.respondToJoinRequest(joinReq.id, approve: true);
                        state.markNotificationRead(n.id);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        minimumSize: const Size(0, 40),
                      ),
                      child: const Text('Təsdiqlə'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        state.respondToJoinRequest(joinReq.id, approve: false);
                        state.markNotificationRead(n.id);
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 40),
                      ),
                      child: const Text('Rədd et'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }
}
