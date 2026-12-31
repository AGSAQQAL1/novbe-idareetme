import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../messages/messages_screen.dart';
import '../rooms/room_detail_screen.dart';
import '../settings/settings_screen.dart';
import 'announcements_hub_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onNavigateTab;
  const HomeScreen({super.key, required this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    if (user == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final targetDate = DateTime(now.year, now.month + 1, 1);
    final monthShifts =
        state.myShiftsForMonth(targetDate.year, targetDate.month);
    final currentMonthShifts = state.myShiftsForMonth(now.year, now.month);
    final allUpcoming = [...currentMonthShifts, ...monthShifts];
    final unread = state.unreadNotificationCount;
    final unreadMsgs = state.unreadMessagesCount;
    final bazaFeed = state.baseAnnouncements().take(2).toList();

    return Scaffold(
      backgroundColor: context.pageBg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => state.refreshFromServer(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${state.tr('welcome')}, ${user.firstName}',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: context.primaryText,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              state.tr('dashboard'),
                              style: TextStyle(
                                fontSize: 14,
                                color: context.mutedText,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: state.isServerConnected
                                    ? AppColors.green
                                    : AppColors.amber,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              state.isServerConnected
                                  ? 'Canlı (${state.onlineUsersCount} onlayn)'
                                  : 'Qoşulur...',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: state.isServerConnected
                                    ? AppColors.green
                                    : AppColors.amberCard,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Private Messages shortcut with numeric unread badge
                  InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const MessagesScreen()),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: context.cardBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: context.softBorder),
                          ),
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            color: context.primaryText,
                            size: 19,
                          ),
                        ),
                        if (unreadMsgs > 0)
                          Positioned(
                            right: -4,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryBlue,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: context.pageBg,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                unreadMsgs > 99 ? '99+' : '$unreadMsgs',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 7),
                  InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => onNavigateTab(4),
                    child: AvatarBadge(
                      initials: user.initials,
                      size: 38,
                      avatar: state.avatarById(user.avatarId),
                      imageBase64: user.profileImageBase64,
                      bgColor: AppColors.navyDark,
                    ),
                  ),
                  const SizedBox(width: 7),
                  InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => onNavigateTab(3),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: context.cardBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: context.softBorder),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            Icons.notifications_none_rounded,
                            color: context.primaryText,
                            size: 21,
                          ),
                          if (unread > 0)
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Personal Info Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: context.softBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            state.tr('personal_info'),
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: context.primaryText,
                            ),
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => onNavigateTab(4),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: context.isDark
                                  ? AppColors.surfaceTintDark
                                  : const Color(0xFFEDF1F8),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              state.tr('edit_profile'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.primaryText,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      user.fullName,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: context.primaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.specialty.isEmpty
                          ? 'İxtisas qeyd edilməyib'
                          : user.specialty,
                      style: TextStyle(fontSize: 13.5, color: context.mutedText),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.facility.isEmpty
                          ? 'Müəssisə qeyd edilməyib'
                          : user.facility,
                      style: TextStyle(fontSize: 13.5, color: context.mutedText),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => onNavigateTab(2),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.tintBlueBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: context.isDark
                                  ? AppColors.borderDark
                                  : const Color(0xFFC9D8F1),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                state.tr('shift_summary'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: context.primaryText,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      AzDates.shortMonths[targetDate.month - 1],
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: context.mutedText,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  StatusPill(
                                    text: monthShifts.isNotEmpty
                                        ? state.tr('active')
                                        : state.tr('empty'),
                                    bgColor: context.isDark
                                        ? AppColors.green.withValues(alpha: 0.2)
                                        : AppColors.greenSoft,
                                    textColor: AppColors.green,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${monthShifts.length} növbə',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: context.primaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AnnouncementsHubScreen(),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: context.cardBg,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: context.softBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      state.tr('base_announcements'),
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        color: context.primaryText,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: context.isDark
                                          ? AppColors.surfaceTintDark
                                          : const Color(0xFFEDF1F8),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 16,
                                      color: context.primaryText,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (bazaFeed.isEmpty)
                                Text(
                                  'Yeni aktiv elan yoxdur. Toxunub əlavə edin.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.mutedText,
                                  ),
                                )
                              else
                                ...bazaFeed.map((ann) {
                                  final isNew = DateTime.now()
                                          .difference(ann.createdAt)
                                          .inHours <
                                      24;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: InkWell(
                                      onTap: () {
                                        final room = ann.roomId.isNotEmpty
                                            ? state.roomById(ann.roomId)
                                            : null;
                                        if (room != null) {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => RoomDetailScreen(
                                                  roomId: room.id),
                                            ),
                                          );
                                        } else {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const AnnouncementsHubScreen(),
                                            ),
                                          );
                                        }
                                      },
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              ann.title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: context.primaryText,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          StatusPill(
                                            text: isNew ? 'Yeni' : 'Aktiv',
                                            bgColor: isNew
                                                ? AppColors.greenSoft
                                                : const Color(0xFFDCEAFE),
                                            textColor: isNew
                                                ? AppColors.green
                                                : AppColors.primaryBlue,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Sürətli keçidlər — STRICTLY ONLY "Ayarlar"!
              Text(
                state.tr('quick_links'),
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: context.primaryText,
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: context.softBorder),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: context.isDark
                              ? AppColors.surfaceTintDark
                              : const Color(0xFFE9EEF7),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.settings_outlined,
                          color: context.primaryText,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        state.tr('settings'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: context.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => onNavigateTab(2),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: context.cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.softBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.tr('my_shifts'),
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                color: context.primaryText,
                              ),
                            ),
                          ),
                          Text(
                            state.tr('see_all'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (allUpcoming.isEmpty)
                        Text(
                          'Təsdiqlənmiş növbə yoxdur.',
                          style: TextStyle(color: context.mutedText),
                        )
                      else
                        Container(
                          decoration: BoxDecoration(
                            color: context.isDark
                                ? const Color(0xFF141D2E)
                                : const Color(0xFFF3F5FA),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: allUpcoming.take(3).map((s) {
                              final room = state.roomById(s.roomId);
                              final roomName = room?.name ?? 'Növbə';
                              final roomColor = room != null
                                  ? Color(room.colorValue)
                                  : (s.shiftKind == ShiftKind.night
                                      ? AppColors.purple
                                      : AppColors.navy);
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 8),
                                      decoration: BoxDecoration(
                                        color: roomColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    SizedBox(
                                      width: 74,
                                      child: Text(
                                        AzDates.dayMonth(s.month, s.day),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                          color: context.primaryText,
                                        ),
                                      ),
                                    ),
                                    _pipe(context),
                                    Expanded(
                                      child: Text(
                                        '${s.startTime} - ${s.endTime}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: context.primaryText,
                                        ),
                                      ),
                                    ),
                                    _pipe(context),
                                    Flexible(
                                      child: Text(
                                        roomName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: roomColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pipe(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      width: 1,
      height: 16,
      color: context.softBorder,
    );
  }
}
