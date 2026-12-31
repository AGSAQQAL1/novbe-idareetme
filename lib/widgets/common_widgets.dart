import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/models.dart';

const List<int> kRoomColorPalette = [
  0xFF2F80ED, // Blue
  0xFF0D9488, // Teal
  0xFF7C3AED, // Purple
  0xFFE53935, // Red
  0xFFD97706, // Amber
  0xFF2F855A, // Green
  0xFFD93850, // Rose
  0xFF1E3A70, // Navy
  0xFF0891B2, // Cyan
  0xFF9333EA, // Violet
];

/// Deterministic distinct color for each participant inside schedule tables.
Color participantColor(String userId) {
  var hash = 0;
  for (var i = 0; i < userId.length; i++) {
    hash = (hash * 31 + userId.codeUnitAt(i)) & 0x7FFFFFFF;
  }
  return Color(kRoomColorPalette[hash % kRoomColorPalette.length]);
}

Uint8List? _safeDecodeBase64(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    final cleaned = raw.contains(',') ? raw.split(',').last : raw;
    return base64Decode(cleaned);
  } catch (_) {
    return null;
  }
}

IconData medicalIconData(String key) {
  switch (key) {
    case 'emergency':
      return Icons.medical_services_rounded;
    case 'therapy':
      return Icons.monitor_heart_rounded;
    case 'pediatrics':
      return Icons.child_care_rounded;
    case 'cardiology':
      return Icons.favorite_rounded;
    case 'dermatology':
      return Icons.spa_rounded;
    case 'doctor':
      return Icons.person_search_rounded;
    case 'nurse':
      return Icons.healing_rounded;
    case 'lab':
      return Icons.biotech_rounded;
    case 'pharmacy':
      return Icons.medication_rounded;
    case 'pulse':
      return Icons.emergency_rounded;
    case 'shield':
      return Icons.verified_user_rounded;
    case 'vaccine':
      return Icons.vaccines_rounded;
    default:
      return Icons.local_hospital_rounded;
  }
}

class AvatarBadge extends StatelessWidget {
  final String initials;
  final double size;
  final Color? bgColor;
  final Color? textColor;
  final MedicalAvatar? avatar;
  final String? imageBase64;
  final bool? isOnline;

  const AvatarBadge({
    super.key,
    required this.initials,
    this.size = 40,
    this.bgColor,
    this.textColor,
    this.avatar,
    this.imageBase64,
    this.isOnline,
  });

  @override
  Widget build(BuildContext context) {
    final imgBytes = _safeDecodeBase64(imageBase64 ?? avatar?.imageBase64);
    Widget circle;
    if (imgBytes != null) {
      circle = ClipOval(
        child: Image.memory(
          imgBytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    } else if (avatar != null) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final bg = Color(avatar!.bgValue);
      final fg = Color(avatar!.colorValue);
      circle = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isDark ? bg.withValues(alpha: 0.22) : bg,
          shape: BoxShape.circle,
          border: Border.all(color: fg.withValues(alpha: 0.28), width: 1.2),
        ),
        alignment: Alignment.center,
        child: Icon(
          medicalIconData(avatar!.iconKey),
          color: fg,
          size: size * 0.52,
        ),
      );
    } else {
      circle = Container(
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

    if (isOnline == null) return circle;
    final dotSize = (size * 0.28).clamp(9.0, 18.0);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                color: isOnline!
                    ? const Color(0xFF26A96C)
                    : const Color(0xFF94A3B8),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  width: 1.8,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RoomIconTile extends StatelessWidget {
  final String iconKey;
  final double size;
  final MedicalAvatar? avatar;
  final String? imageBase64;
  final int? borderColorValue;

  const RoomIconTile({
    super.key,
    required this.iconKey,
    this.size = 54,
    this.avatar,
    this.imageBase64,
    this.borderColorValue,
  });

  @override
  Widget build(BuildContext context) {
    final imgBytes = _safeDecodeBase64(imageBase64 ?? avatar?.imageBase64);
    if (imgBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.memory(
          imgBytes,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final key = avatar?.iconKey ?? iconKey;
    Color fg;
    Color bg;

    if (avatar != null) {
      fg = Color(avatar!.colorValue);
      bg = Color(avatar!.bgValue);
    } else {
      switch (key) {
        case 'emergency':
          fg = const Color(0xFFE53935);
          bg = const Color(0xFFFDECEC);
          break;
        case 'therapy':
          fg = const Color(0xFF2B6CB0);
          bg = const Color(0xFFEBF4FF);
          break;
        case 'pediatrics':
          fg = const Color(0xFF0D9488);
          bg = const Color(0xFFE6F7F5);
          break;
        case 'cardiology':
          fg = const Color(0xFFD93850);
          bg = const Color(0xFFFCE8EC);
          break;
        case 'dermatology':
          fg = const Color(0xFF2F855A);
          bg = const Color(0xFFEAF7EF);
          break;
        case 'shield':
          fg = const Color(0xFF6C3E9B);
          bg = const Color(0xFFEEE6F7);
          break;
        default:
          fg = const Color(0xFF3F97A2);
          bg = const Color(0xFFE7F2F3);
      }
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? bg.withValues(alpha: 0.2) : bg,
        borderRadius: BorderRadius.circular(14),
        border: borderColorValue != null
            ? Border.all(
                color: Color(borderColorValue!).withValues(alpha: 0.45),
                width: 1.5,
              )
            : null,
      ),
      child: Icon(medicalIconData(key), color: fg, size: size * 0.54),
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
            color: const Color(0xFF26A96C).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.lock_open_rounded,
            color: Color(0xFF26A96C),
            size: 24,
          ),
        );
      case RoomType.passwordRoom:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF8E99AB).withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.lock_rounded,
            color: Color(0xFF8E99AB),
            size: 24,
          ),
        );
      case RoomType.inviteOnly:
        return Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF6C3E9B).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.shield_outlined,
            color: Color(0xFF6C3E9B),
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
