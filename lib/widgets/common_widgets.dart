import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/models.dart';

class AvatarBadge extends StatelessWidget {
  final String initials;
  final double size;
  final Color? bgColor;
  final Color? textColor;

  const AvatarBadge({
    super.key,
    required this.initials,
    this.size = 40,
    this.bgColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor ?? const Color(0xFF475569),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: textColor ?? Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class RoomIconTile extends StatelessWidget {
  final String iconKey;
  final double size;

  const RoomIconTile({
    super.key,
    required this.iconKey,
    this.size = 54,
  });

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color fg;
    Color bg;
    switch (iconKey) {
      case 'emergency':
        icon = Icons.medical_services_rounded;
        fg = const Color(0xFFE53935);
        bg = const Color(0xFFFDECEC);
        break;
      case 'therapy':
        icon = Icons.monitor_heart_rounded;
        fg = const Color(0xFF2B6CB0);
        bg = const Color(0xFFEBF4FF);
        break;
      case 'pediatrics':
        icon = Icons.child_care_rounded;
        fg = const Color(0xFF0D9488);
        bg = const Color(0xFFE6F7F5);
        break;
      case 'cardiology':
        icon = Icons.favorite_rounded;
        fg = const Color(0xFFD93850);
        bg = const Color(0xFFFCE8EC);
        break;
      case 'dermatology':
        icon = Icons.spa_rounded;
        fg = const Color(0xFF2F855A);
        bg = const Color(0xFFEAF7EF);
        break;
      case 'shield':
        icon = Icons.verified_user_rounded;
        fg = AppColors.purple;
        bg = AppColors.purpleSoft;
        break;
      default:
        icon = Icons.local_hospital_rounded;
        fg = AppColors.teal;
        bg = AppColors.tealSurface;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.isDark ? bg.withValues(alpha: 0.18) : bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: fg, size: size * 0.54),
    );
  }
}

class PrivacyLockIcon extends StatelessWidget {
  final RoomType roomType;
  const PrivacyLockIcon({super.key, required this.roomType});

  @override
  Widget build(BuildContext context) {
    switch (roomType) {
      case RoomType.publicRoom:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.green.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.lock_open_rounded,
            color: AppColors.green,
            size: 24,
          ),
        );
      case RoomType.passwordRoom:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.greyLock.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.lock_rounded,
            color: AppColors.greyLock,
            size: 24,
          ),
        );
      case RoomType.inviteOnly:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.purple.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.shield_outlined,
            color: AppColors.purple,
            size: 24,
          ),
        );
    }
  }
}

class StatusPill extends StatelessWidget {
  final String text;
  final Color bgColor;
  final Color textColor;

  const StatusPill({
    super.key,
    required this.text,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
