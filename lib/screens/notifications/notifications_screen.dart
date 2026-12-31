import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../rooms/room_detail_screen.dart';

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
                _filterChip(ctx, NotificationType.absenceAlert, 'Gələ bilməmə'),
                _filterChip(ctx, NotificationType.vacantOffer, 'Boş növbə təklifi'),
                _filterChip(ctx, NotificationType.monthlySchedule, 'Yeni növbə elanı'),
                _filterChip(ctx, NotificationType.conflict, 'Toqquşma'),
                _filterChip(ctx, NotificationType.invite, 'Dəvət'),
                _filterChip(ctx, NotificationType.emptySlot, 'Boş gün'),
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
          'Bildirişlər',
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
              child: const Text('Oxunmuş et', style: TextStyle(fontSize: 12)),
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
                // AMBER SECTION: Növbəyə gələ bilməmə xəbərdarlıqları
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
                          if (n.type == NotificationType.absenceAlert &&
                              alert != null) {
                            return _buildOwnerTrackingCard(state, n, alert);
                          }
                          return _buildInteractiveOfferCard(state, n, alert);
                        }),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // OTHER IMPORTANT ALERTS (Conflicts, Invites, Empty Slots, Swaps)
                ...otherItems.map((n) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildStandardAlertCard(state, n),
                    )),

                // BLUE SECTION: Yeni növbə elanı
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
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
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
                                  const StatusPill(
                                    text: 'Yeni növbə elanı',
                                    bgColor: AppColors.blueCard,
                                    textColor: Colors.white,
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
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  /// Real-time Attendance Tracking Panel matching mockup photo-20261231-065055-xf7l0j.png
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
        boxShadow: [
          BoxShadow(
            color: AppColors.teal.withValues(alpha: 0.25),
            blurRadius: 12,
          ),
        ],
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

            // Segmented green/red real-time ratio bar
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
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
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
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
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

  /// Interactive expandable vacant shift offer matching mockup photo-20261231-065055-95xbrh.png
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
        boxShadow: isExpanded
            ? [
                BoxShadow(
                  color: AppColors.tealBright.withValues(alpha: 0.45),
                  blurRadius: 12,
                ),
              ]
            : null,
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
                                'Təşəkkürlər! Növbə sizə təyin olundu və "Növbələrim" təqviminə əlavə edildi.'),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.navyDark,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: const Text(
                        'Hə, götürürəm',
                        style: TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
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
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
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

  Widget _buildStandardAlertCard(AppState state, AppNotification n) {
    final isConflict = n.type == NotificationType.conflict;
    final isInvite = n.type == NotificationType.invite;
    final invite =
        isInvite && n.relatedId != null ? state.inviteById(n.relatedId!) : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isConflict
            ? AppColors.redSoft.withValues(alpha: context.isDark ? 0.2 : 1)
            : context.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isConflict
              ? AppColors.red.withValues(alpha: 0.5)
              : context.softBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isConflict
                    ? Icons.error_outline_rounded
                    : isInvite
                        ? Icons.mail_outline_rounded
                        : Icons.info_outline_rounded,
                color: isConflict ? AppColors.red : AppColors.primaryBlue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  n.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: isConflict ? AppColors.red : context.primaryText,
                  ),
                ),
              ),
              Text(
                AzDates.relativeTime(n.createdAt),
                style: TextStyle(fontSize: 11, color: context.mutedText),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            n.body,
            style: TextStyle(fontSize: 13, color: context.mutedText),
          ),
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
                    child: const Text('Qəbul et (Birbaşa giriş)'),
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
          ] else if (invite != null) ...[
            const SizedBox(height: 8),
            StatusPill(
              text: invite.status == InviteStatus.accepted
                  ? 'Dəvət qəbul edildi'
                  : 'İmtina edildi',
              bgColor: invite.status == InviteStatus.accepted
                  ? AppColors.greenSoft
                  : AppColors.redSoft,
              textColor: invite.status == InviteStatus.accepted
                  ? AppColors.green
                  : AppColors.red,
            ),
          ],
        ],
      ),
    );
  }
}
