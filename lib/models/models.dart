enum RoomType { publicRoom, passwordRoom, inviteOnly }

extension RoomTypeX on RoomType {
  String get label {
    switch (this) {
      case RoomType.publicRoom:
        return 'İctimai';
      case RoomType.passwordRoom:
        return 'Parollu';
      case RoomType.inviteOnly:
        return 'Yalnız dəvətlə';
    }
  }

  String get adminBadge {
    switch (this) {
      case RoomType.publicRoom:
        return 'Açıq';
      case RoomType.passwordRoom:
        return 'Parollu';
      case RoomType.inviteOnly:
        return 'Dəvətlə / Gizli';
    }
  }

  static RoomType fromString(String? value) {
    return RoomType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => RoomType.publicRoom,
    );
  }
}

enum ShiftKind { day, night }

extension ShiftKindX on ShiftKind {
  String get label => this == ShiftKind.day ? 'Gündüz növbəsi' : 'Gecə növbəsi';
  String get shortLabel => this == ShiftKind.day ? 'Gündüz' : 'Gecə';
  String get defaultStart => this == ShiftKind.day ? '09:00' : '18:00';
  String get defaultEnd => this == ShiftKind.day ? '18:00' : '09:00';

  static ShiftKind fromString(String? value) {
    return value == 'night' ? ShiftKind.night : ShiftKind.day;
  }
}

/// 3-category private messaging privacy setting per user.
enum MessagePrivacy { everyone, sharedRoomsOnly, nobody }

extension MessagePrivacyX on MessagePrivacy {
  String get label {
    switch (this) {
      case MessagePrivacy.everyone:
        return 'Hər kəsdən qəbul et';
      case MessagePrivacy.sharedRoomsOnly:
        return 'Yalnız birgə otaqlarda olduğu şəxslərdən';
      case MessagePrivacy.nobody:
        return 'Heç kəsdən qəbul etmə';
    }
  }

  static MessagePrivacy fromString(String? value) {
    return MessagePrivacy.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MessagePrivacy.everyone,
    );
  }
}

/// Customizable Assistant Admin (Köməkçi Admin) permissions controlled by Head Admin.
class SubAdminPermissions {
  final bool manageRooms;
  final bool manageAnnouncements;
  final bool manageSchedules;
  final bool manageMembers;
  final bool manageDepartments;
  final bool manageAvatars;
  final bool blockUsers;

  const SubAdminPermissions({
    this.manageRooms = false,
    this.manageAnnouncements = false,
    this.manageSchedules = false,
    this.manageMembers = false,
    this.manageDepartments = false,
    this.manageAvatars = false,
    this.blockUsers = false,
  });

  bool get hasAny =>
      manageRooms ||
      manageAnnouncements ||
      manageSchedules ||
      manageMembers ||
      manageDepartments ||
      manageAvatars ||
      blockUsers;

  SubAdminPermissions copyWith({
    bool? manageRooms,
    bool? manageAnnouncements,
    bool? manageSchedules,
    bool? manageMembers,
    bool? manageDepartments,
    bool? manageAvatars,
    bool? blockUsers,
  }) =>
      SubAdminPermissions(
        manageRooms: manageRooms ?? this.manageRooms,
        manageAnnouncements: manageAnnouncements ?? this.manageAnnouncements,
        manageSchedules: manageSchedules ?? this.manageSchedules,
        manageMembers: manageMembers ?? this.manageMembers,
        manageDepartments: manageDepartments ?? this.manageDepartments,
        manageAvatars: manageAvatars ?? this.manageAvatars,
        blockUsers: blockUsers ?? this.blockUsers,
      );

  Map<String, dynamic> toJson() => {
        'manageRooms': manageRooms,
        'manageAnnouncements': manageAnnouncements,
        'manageSchedules': manageSchedules,
        'manageMembers': manageMembers,
        'manageDepartments': manageDepartments,
        'manageAvatars': manageAvatars,
        'blockUsers': blockUsers,
      };

  factory SubAdminPermissions.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const SubAdminPermissions();
    return SubAdminPermissions(
      manageRooms: j['manageRooms'] as bool? ?? false,
      manageAnnouncements: j['manageAnnouncements'] as bool? ?? false,
      manageSchedules: j['manageSchedules'] as bool? ?? false,
      manageMembers: j['manageMembers'] as bool? ?? false,
      manageDepartments: j['manageDepartments'] as bool? ?? false,
      manageAvatars: j['manageAvatars'] as bool? ?? false,
      blockUsers: j['blockUsers'] as bool? ?? false,
    );
  }
}

/// Unified Medical Avatar Library entry for both user profiles and rooms.
class MedicalAvatar {
  final String id;
  final String label;
  final String iconKey; // maps to crisp vector Material icon
  final int colorValue; // primary foreground ARGB
  final int bgValue; // soft background ARGB
  final bool forRooms;
  final bool forProfiles;
  final String? imageBase64; // optional custom gallery image uploaded by Admin

  const MedicalAvatar({
    required this.id,
    required this.label,
    required this.iconKey,
    required this.colorValue,
    required this.bgValue,
    this.forRooms = true,
    this.forProfiles = true,
    this.imageBase64,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'iconKey': iconKey,
        'colorValue': colorValue,
        'bgValue': bgValue,
        'forRooms': forRooms,
        'forProfiles': forProfiles,
        'imageBase64': imageBase64,
      };

  factory MedicalAvatar.fromJson(Map<String, dynamic> j) => MedicalAvatar(
        id: j['id'] as String,
        label: j['label'] as String? ?? 'Avatar',
        iconKey: j['iconKey'] as String? ?? 'medical',
        colorValue: j['colorValue'] as int? ?? 0xFF2F80ED,
        bgValue: j['bgValue'] as int? ?? 0xFFE3EEFD,
        forRooms: j['forRooms'] as bool? ?? true,
        forProfiles: j['forProfiles'] as bool? ?? true,
        imageBase64: j['imageBase64'] as String?,
      );
}

/// Individual customizable shift preparation alarm owned by a participant.
/// Supports multiple independent alarms for `'all'` rooms OR the same specific room.
class PersonalShiftAlarm {
  final String id;
  final String scopeKey; // 'all' or specific roomId
  final int daysBefore; // 0..30
  final int hoursBefore; // 0..23
  final String label;
  final bool enabled;

  const PersonalShiftAlarm({
    required this.id,
    required this.scopeKey,
    this.daysBefore = 0,
    this.hoursBefore = 5,
    this.label = '',
    this.enabled = true,
  });

  int get totalHoursBefore => daysBefore * 24 + hoursBefore;

  String get displayOffset {
    if (daysBefore == 0 && hoursBefore == 0) return 'Növbə başlayan anda';
    final parts = <String>[];
    if (daysBefore > 0) parts.add('$daysBefore gün');
    if (hoursBefore > 0) parts.add('$hoursBefore saat');
    return '${parts.join(' ')} əvvəl';
  }

  PersonalShiftAlarm copyWith({
    String? scopeKey,
    int? daysBefore,
    int? hoursBefore,
    String? label,
    bool? enabled,
  }) =>
      PersonalShiftAlarm(
        id: id,
        scopeKey: scopeKey ?? this.scopeKey,
        daysBefore: daysBefore ?? this.daysBefore,
        hoursBefore: hoursBefore ?? this.hoursBefore,
        label: label ?? this.label,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'scopeKey': scopeKey,
        'daysBefore': daysBefore,
        'hoursBefore': hoursBefore,
        'label': label,
        'enabled': enabled,
      };

  factory PersonalShiftAlarm.fromJson(Map<String, dynamic> j) =>
      PersonalShiftAlarm(
        id: j['id'] as String? ?? 'pa_${DateTime.now().millisecondsSinceEpoch}',
        scopeKey: j['scopeKey'] as String? ?? 'all',
        daysBefore: (j['daysBefore'] as num?)?.toInt() ?? 0,
        hoursBefore: (j['hoursBefore'] as num?)?.toInt() ?? 5,
        label: j['label'] as String? ?? '',
        enabled: j['enabled'] as bool? ?? true,
      );
}

class AppUser {
  final String id;
  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final bool emailVerified;
  final bool hideEmail;
  final String phone;
  final String specialty;
  final String facility;
  final String department;
  final String? avatarId;
  final String? profileImageBase64;
  final String passwordHash;
  final bool isBlocked;
  final bool isAdmin; // Head Admin (strictly rufetmensimli196@gmail.com)
  final bool isSubAdmin; // Customizable Assistant Admin
  final SubAdminPermissions subAdminPermissions;
  final MessagePrivacy messagePrivacy;
  final List<String> blockedUserIds; // Personal block list for DMs & interactions
  final bool isOnline;
  final DateTime? lastSeen;
  final Map<String, int> roomColorOverrides;
  final Map<String, int> personalShiftAlarms; // legacy single-alarm map kept for compatibility
  final List<PersonalShiftAlarm> personalAlarms; // multiple independent alarms per room
  final bool personalAlarmsEnabled;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.emailVerified,
    this.hideEmail = false,
    required this.phone,
    required this.specialty,
    required this.facility,
    this.department = '',
    this.avatarId,
    this.profileImageBase64,
    required this.passwordHash,
    this.isBlocked = false,
    this.isAdmin = false,
    this.isSubAdmin = false,
    this.subAdminPermissions = const SubAdminPermissions(),
    this.messagePrivacy = MessagePrivacy.everyone,
    this.blockedUserIds = const [],
    this.isOnline = false,
    this.lastSeen,
    this.roomColorOverrides = const {},
    this.personalShiftAlarms = const {},
    this.personalAlarms = const [],
    this.personalAlarmsEnabled = true,
    required this.createdAt,
  });

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final a = firstName.isNotEmpty ? firstName[0].toUpperCase() : '';
    final b = lastName.isNotEmpty ? lastName[0].toUpperCase() : '';
    final out = '$a$b';
    return out.isEmpty ? 'İ' : out;
  }

  bool get hasAnyAdminAccess => isAdmin || (isSubAdmin && subAdminPermissions.hasAny);

  AppUser copyWith({
    String? firstName,
    String? lastName,
    String? username,
    String? email,
    bool? emailVerified,
    bool? hideEmail,
    String? phone,
    String? specialty,
    String? facility,
    String? department,
    String? avatarId,
    bool clearAvatar = false,
    String? profileImageBase64,
    bool clearProfileImage = false,
    String? passwordHash,
    bool? isBlocked,
    bool? isAdmin,
    bool? isSubAdmin,
    SubAdminPermissions? subAdminPermissions,
    MessagePrivacy? messagePrivacy,
    List<String>? blockedUserIds,
    bool? isOnline,
    DateTime? lastSeen,
    Map<String, int>? roomColorOverrides,
    Map<String, int>? personalShiftAlarms,
    List<PersonalShiftAlarm>? personalAlarms,
    bool? personalAlarmsEnabled,
  }) {
    return AppUser(
      id: id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      username: username ?? this.username,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      hideEmail: hideEmail ?? this.hideEmail,
      phone: phone ?? this.phone,
      specialty: specialty ?? this.specialty,
      facility: facility ?? this.facility,
      department: department ?? this.department,
      avatarId: clearAvatar ? null : (avatarId ?? this.avatarId),
      profileImageBase64: clearProfileImage
          ? null
          : (profileImageBase64 ?? this.profileImageBase64),
      passwordHash: passwordHash ?? this.passwordHash,
      isBlocked: isBlocked ?? this.isBlocked,
      isAdmin: isAdmin ?? this.isAdmin,
      isSubAdmin: isSubAdmin ?? this.isSubAdmin,
      subAdminPermissions: subAdminPermissions ?? this.subAdminPermissions,
      messagePrivacy: messagePrivacy ?? this.messagePrivacy,
      blockedUserIds: blockedUserIds ?? this.blockedUserIds,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
      roomColorOverrides: roomColorOverrides ?? this.roomColorOverrides,
      personalShiftAlarms: personalShiftAlarms ?? this.personalShiftAlarms,
      personalAlarms: personalAlarms ?? this.personalAlarms,
      personalAlarmsEnabled:
          personalAlarmsEnabled ?? this.personalAlarmsEnabled,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'firstName': firstName,
        'lastName': lastName,
        'username': username,
        'email': email,
        'emailVerified': emailVerified,
        'hideEmail': hideEmail,
        'phone': phone,
        'specialty': specialty,
        'facility': facility,
        'department': department,
        'avatarId': avatarId,
        'profileImageBase64': profileImageBase64,
        'passwordHash': passwordHash,
        'isBlocked': isBlocked,
        'isAdmin': isAdmin,
        'isSubAdmin': isSubAdmin,
        'subAdminPermissions': subAdminPermissions.toJson(),
        'messagePrivacy': messagePrivacy.name,
        'blockedUserIds': blockedUserIds,
        'isOnline': isOnline,
        'lastSeen': lastSeen?.toIso8601String(),
        'roomColorOverrides': roomColorOverrides,
        'personalShiftAlarms': personalShiftAlarms,
        'personalAlarms': personalAlarms.map((e) => e.toJson()).toList(),
        'personalAlarmsEnabled': personalAlarmsEnabled,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AppUser.fromJson(Map<String, dynamic> j) {
    final legacyMap = (j['personalShiftAlarms'] as Map? ?? {})
        .map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    List<PersonalShiftAlarm> alarms;
    if (j['personalAlarms'] is List) {
      alarms = (j['personalAlarms'] as List)
          .whereType<Map>()
          .map((e) => PersonalShiftAlarm.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } else if (legacyMap.isNotEmpty) {
      alarms = legacyMap.entries
          .map((e) => PersonalShiftAlarm(
                id: 'pa_legacy_${e.key}',
                scopeKey: e.key,
                daysBefore: e.value ~/ 24,
                hoursBefore: e.value % 24,
                enabled: true,
              ))
          .toList();
    } else {
      alarms = const [];
    }
    return AppUser(
      id: j['id'] as String,
      firstName: j['firstName'] as String? ?? '',
      lastName: j['lastName'] as String? ?? '',
      username: j['username'] as String? ?? '',
      email: j['email'] as String? ?? '',
      emailVerified: j['emailVerified'] as bool? ?? false,
      hideEmail: j['hideEmail'] as bool? ?? false,
      phone: j['phone'] as String? ?? '',
      specialty: j['specialty'] as String? ?? '',
      facility: j['facility'] as String? ?? '',
      department: j['department'] as String? ?? '',
      avatarId: j['avatarId'] as String?,
      profileImageBase64: j['profileImageBase64'] as String?,
      passwordHash: j['passwordHash'] as String? ?? '',
      isBlocked: j['isBlocked'] as bool? ?? false,
      isAdmin: j['isAdmin'] as bool? ?? false,
      isSubAdmin: j['isSubAdmin'] as bool? ?? false,
      subAdminPermissions: SubAdminPermissions.fromJson(
        j['subAdminPermissions'] as Map<String, dynamic>?,
      ),
      messagePrivacy:
          MessagePrivacyX.fromString(j['messagePrivacy'] as String?),
      blockedUserIds: List<String>.from(j['blockedUserIds'] as List? ?? []),
      isOnline: j['isOnline'] as bool? ?? false,
      lastSeen: j['lastSeen'] != null
          ? DateTime.tryParse(j['lastSeen'] as String)
          : null,
      roomColorOverrides: (j['roomColorOverrides'] as Map? ?? {})
          .map((k, v) => MapEntry(k.toString(), (v as num).toInt())),
      personalShiftAlarms: legacyMap,
      personalAlarms: alarms,
      personalAlarmsEnabled: j['personalAlarmsEnabled'] as bool? ?? true,
      createdAt:
          DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Individual reminder rule exclusively managed by the room owner.
class RoomReminderRule {
  final String id;
  final String label;
  final int daysBefore;
  final int hoursBefore;
  final DateTime? exactAt;

  const RoomReminderRule({
    required this.id,
    this.label = '',
    this.daysBefore = 0,
    this.hoursBefore = 2,
    this.exactAt,
  });

  int get totalHoursBefore => daysBefore * 24 + hoursBefore;

  String get displayLabel {
    if (exactAt != null) {
      final hh = exactAt!.hour.toString().padLeft(2, '0');
      final mm = exactAt!.minute.toString().padLeft(2, '0');
      return '${exactAt!.day.toString().padLeft(2, '0')}.${exactAt!.month.toString().padLeft(2, '0')}.${exactAt!.year} $hh:$mm';
    }
    if (label.isNotEmpty) return label;
    final parts = <String>[];
    if (daysBefore > 0) parts.add('$daysBefore gün');
    if (hoursBefore > 0 || parts.isEmpty) parts.add('$hoursBefore saat');
    return '${parts.join(' ')} əvvəl';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'daysBefore': daysBefore,
        'hoursBefore': hoursBefore,
        'exactAt': exactAt?.toIso8601String(),
      };

  factory RoomReminderRule.fromJson(Map<String, dynamic> j) => RoomReminderRule(
        id: j['id'] as String? ?? 'rr_${DateTime.now().millisecondsSinceEpoch}',
        label: j['label'] as String? ?? '',
        daysBefore: (j['daysBefore'] as num?)?.toInt() ?? 0,
        hoursBefore: (j['hoursBefore'] as num?)?.toInt() ?? 2,
        exactAt: j['exactAt'] != null
            ? DateTime.tryParse(j['exactAt'] as String)
            : null,
      );
}

/// Specific special-day date/time entry in the Room Shift Hours public panel.
class SpecialShiftHourEntry {
  final String id;
  final String dateIso; // e.g. "2027-02-14"
  final String startTime; // "09:00"
  final String endTime; // "18:00"
  final String label;

  const SpecialShiftHourEntry({
    required this.id,
    required this.dateIso,
    required this.startTime,
    required this.endTime,
    this.label = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'dateIso': dateIso,
        'startTime': startTime,
        'endTime': endTime,
        'label': label,
      };

  factory SpecialShiftHourEntry.fromJson(Map<String, dynamic> j) =>
      SpecialShiftHourEntry(
        id: j['id'] as String? ?? 'sh_${DateTime.now().millisecondsSinceEpoch}',
        dateIso: j['dateIso'] as String? ?? '',
        startTime: j['startTime'] as String? ?? '09:00',
        endTime: j['endTime'] as String? ?? '18:00',
        label: j['label'] as String? ?? '',
      );
}

/// Owner-configured public "Növbə saatları" panel shown inside a room.
class RoomShiftHoursConfig {
  final String panelTitle;
  final String weekdayStart;
  final String weekdayEnd;
  final String weekdayDateRange;
  final String saturdayStart;
  final String saturdayEnd;
  final String saturdayDateRange;
  final String sundayStart;
  final String sundayEnd;
  final String sundayDateRange;
  final List<SpecialShiftHourEntry> specialEntries;

  const RoomShiftHoursConfig({
    this.panelTitle = 'Növbə saatları',
    this.weekdayStart = '09:00',
    this.weekdayEnd = '18:00',
    this.weekdayDateRange = '',
    this.saturdayStart = '09:00',
    this.saturdayEnd = '18:00',
    this.saturdayDateRange = '',
    this.sundayStart = '09:00',
    this.sundayEnd = '18:00',
    this.sundayDateRange = '',
    this.specialEntries = const [],
  });

  Map<String, dynamic> toJson() => {
        'panelTitle': panelTitle,
        'weekdayStart': weekdayStart,
        'weekdayEnd': weekdayEnd,
        'weekdayDateRange': weekdayDateRange,
        'saturdayStart': saturdayStart,
        'saturdayEnd': saturdayEnd,
        'saturdayDateRange': saturdayDateRange,
        'sundayStart': sundayStart,
        'sundayEnd': sundayEnd,
        'sundayDateRange': sundayDateRange,
        'specialEntries': specialEntries.map((e) => e.toJson()).toList(),
      };

  factory RoomShiftHoursConfig.fromJson(Map<String, dynamic> j) =>
      RoomShiftHoursConfig(
        panelTitle: j['panelTitle'] as String? ?? 'Növbə saatları',
        weekdayStart: j['weekdayStart'] as String? ?? '09:00',
        weekdayEnd: j['weekdayEnd'] as String? ?? '18:00',
        weekdayDateRange: j['weekdayDateRange'] as String? ?? '',
        saturdayStart: j['saturdayStart'] as String? ?? '09:00',
        saturdayEnd: j['saturdayEnd'] as String? ?? '18:00',
        saturdayDateRange: j['saturdayDateRange'] as String? ?? '',
        sundayStart: j['sundayStart'] as String? ?? '09:00',
        sundayEnd: j['sundayEnd'] as String? ?? '18:00',
        sundayDateRange: j['sundayDateRange'] as String? ?? '',
        specialEntries: (j['specialEntries'] as List? ?? [])
            .map((e) =>
                SpecialShiftHourEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class Room {
  final String id;
  final String name;
  final ShiftKind shiftKind;
  final String cityDistrict;
  final String hospitalName;
  final String category;
  final String rolePosition;
  final String note;
  final RoomType roomType;
  final String? passwordHash;
  final bool postToAnnouncements;
  final String iconKey;
  final String? avatarId;
  final String? roomImageBase64;
  final int colorValue;
  final String ownerId;
  final List<String> memberIds;
  final List<String> moderatorIds;
  final List<String> blockedUserIds;
  final bool reminderEnabled;
  final int reminderHoursBefore;
  final DateTime? reminderExactAt;
  final List<RoomReminderRule> reminderRules;
  final RoomShiftHoursConfig? shiftHoursConfig;
  final DateTime createdAt;

  const Room({
    required this.id,
    required this.name,
    required this.shiftKind,
    required this.cityDistrict,
    required this.hospitalName,
    required this.category,
    required this.rolePosition,
    required this.note,
    required this.roomType,
    this.passwordHash,
    this.postToAnnouncements = true,
    this.iconKey = 'medical',
    this.avatarId,
    this.roomImageBase64,
    this.colorValue = 0xFF2F80ED,
    required this.ownerId,
    required this.memberIds,
    this.moderatorIds = const [],
    this.blockedUserIds = const [],
    this.reminderEnabled = false,
    this.reminderHoursBefore = 2,
    this.reminderExactAt,
    this.reminderRules = const [],
    this.shiftHoursConfig,
    required this.createdAt,
  });

  bool isOwnerOrModerator(String userId) =>
      ownerId == userId || moderatorIds.contains(userId);

  Room copyWith({
    String? name,
    ShiftKind? shiftKind,
    String? cityDistrict,
    String? hospitalName,
    String? category,
    String? rolePosition,
    String? note,
    RoomType? roomType,
    String? passwordHash,
    bool clearPassword = false,
    bool? postToAnnouncements,
    String? iconKey,
    String? avatarId,
    String? roomImageBase64,
    bool clearRoomImage = false,
    int? colorValue,
    List<String>? memberIds,
    List<String>? moderatorIds,
    List<String>? blockedUserIds,
    bool? reminderEnabled,
    int? reminderHoursBefore,
    DateTime? reminderExactAt,
    bool clearReminderExactAt = false,
    List<RoomReminderRule>? reminderRules,
    RoomShiftHoursConfig? shiftHoursConfig,
  }) {
    return Room(
      id: id,
      name: name ?? this.name,
      shiftKind: shiftKind ?? this.shiftKind,
      cityDistrict: cityDistrict ?? this.cityDistrict,
      hospitalName: hospitalName ?? this.hospitalName,
      category: category ?? this.category,
      rolePosition: rolePosition ?? this.rolePosition,
      note: note ?? this.note,
      roomType: roomType ?? this.roomType,
      passwordHash: clearPassword ? null : (passwordHash ?? this.passwordHash),
      postToAnnouncements: postToAnnouncements ?? this.postToAnnouncements,
      iconKey: iconKey ?? this.iconKey,
      avatarId: avatarId ?? this.avatarId,
      roomImageBase64:
          clearRoomImage ? null : (roomImageBase64 ?? this.roomImageBase64),
      colorValue: colorValue ?? this.colorValue,
      ownerId: ownerId,
      memberIds: memberIds ?? this.memberIds,
      moderatorIds: moderatorIds ?? this.moderatorIds,
      blockedUserIds: blockedUserIds ?? this.blockedUserIds,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHoursBefore: reminderHoursBefore ?? this.reminderHoursBefore,
      reminderExactAt: clearReminderExactAt
          ? null
          : (reminderExactAt ?? this.reminderExactAt),
      reminderRules: reminderRules ?? this.reminderRules,
      shiftHoursConfig: shiftHoursConfig ?? this.shiftHoursConfig,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'shiftKind': shiftKind.name,
        'cityDistrict': cityDistrict,
        'hospitalName': hospitalName,
        'category': category,
        'rolePosition': rolePosition,
        'note': note,
        'roomType': roomType.name,
        'passwordHash': passwordHash,
        'postToAnnouncements': postToAnnouncements,
        'iconKey': iconKey,
        'avatarId': avatarId,
        'roomImageBase64': roomImageBase64,
        'colorValue': colorValue,
        'ownerId': ownerId,
        'memberIds': memberIds,
        'moderatorIds': moderatorIds,
        'blockedUserIds': blockedUserIds,
        'reminderEnabled': reminderEnabled,
        'reminderHoursBefore': reminderHoursBefore,
        'reminderExactAt': reminderExactAt?.toIso8601String(),
        'reminderRules': reminderRules.map((e) => e.toJson()).toList(),
        'shiftHoursConfig': shiftHoursConfig?.toJson(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory Room.fromJson(Map<String, dynamic> j) => Room(
        id: j['id'] as String,
        name: j['name'] as String,
        shiftKind: ShiftKindX.fromString(j['shiftKind'] as String?),
        cityDistrict: j['cityDistrict'] as String? ?? '',
        hospitalName: j['hospitalName'] as String? ?? '',
        category: j['category'] as String? ?? 'Digər',
        rolePosition: j['rolePosition'] as String? ?? 'Həkim',
        note: j['note'] as String? ?? '',
        roomType: RoomTypeX.fromString(j['roomType'] as String?),
        passwordHash: j['passwordHash'] as String?,
        postToAnnouncements: j['postToAnnouncements'] as bool? ?? true,
        iconKey: j['iconKey'] as String? ?? 'medical',
        avatarId: j['avatarId'] as String?,
        roomImageBase64: j['roomImageBase64'] as String?,
        colorValue: j['colorValue'] as int? ?? 0xFF2F80ED,
        ownerId: j['ownerId'] as String,
        memberIds: List<String>.from(j['memberIds'] as List? ?? []),
        moderatorIds: List<String>.from(j['moderatorIds'] as List? ?? []),
        blockedUserIds: List<String>.from(j['blockedUserIds'] as List? ?? []),
        reminderEnabled: j['reminderEnabled'] as bool? ?? false,
        reminderHoursBefore: (j['reminderHoursBefore'] as num?)?.toInt() ?? 2,
        reminderExactAt: j['reminderExactAt'] != null
            ? DateTime.tryParse(j['reminderExactAt'] as String)
            : null,
        reminderRules: (j['reminderRules'] as List? ?? [])
            .map((e) => RoomReminderRule.fromJson(e as Map<String, dynamic>))
            .toList(),
        shiftHoursConfig: j['shiftHoursConfig'] is Map
            ? RoomShiftHoursConfig.fromJson(
                Map<String, dynamic>.from(j['shiftHoursConfig'] as Map),
              )
            : null,
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class AnnouncementComment {
  final String id;
  final String authorId;
  final String body;
  final String? replyToId;
  final String? replyToAuthorName;
  final String? replyToPreview;
  final DateTime createdAt;

  const AnnouncementComment({
    required this.id,
    required this.authorId,
    required this.body,
    this.replyToId,
    this.replyToAuthorName,
    this.replyToPreview,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'authorId': authorId,
        'body': body,
        'replyToId': replyToId,
        'replyToAuthorName': replyToAuthorName,
        'replyToPreview': replyToPreview,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AnnouncementComment.fromJson(Map<String, dynamic> j) =>
      AnnouncementComment(
        id: j['id'] as String,
        authorId: j['authorId'] as String,
        body: j['body'] as String,
        replyToId: j['replyToId'] as String?,
        replyToAuthorName: j['replyToAuthorName'] as String?,
        replyToPreview: j['replyToPreview'] as String?,
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class Announcement {
  final String id;
  final String roomId;
  final String authorId;
  final String title;
  final String body;
  final bool isPinned;
  final bool isMonthlySchedule;
  final bool isStaffSearch;
  final String? staffRole;
  final ShiftKind? staffShiftKind;
  final bool staffNeededGenerally;
  final List<int> staffDays;
  final int? targetYear;
  final int? targetMonth;
  final int? durationDays; // 1..31 days (null if permanent)
  final bool isPermanent; // true for permanent room notes
  final DateTime? expiresAt;
  /// 'singleRoom', 'multiRoom', 'allRooms', or 'publicEveryone'
  final String audienceMode;
  final List<String> targetRoomIds;
  final List<String> acknowledgedUserIds; // '+' read confirmation receipts
  final DateTime createdAt;
  final DateTime? updatedAt;
  final List<AnnouncementComment> comments;

  const Announcement({
    required this.id,
    required this.roomId,
    required this.authorId,
    required this.title,
    required this.body,
    this.isPinned = false,
    this.isMonthlySchedule = false,
    this.isStaffSearch = false,
    this.staffRole,
    this.staffShiftKind,
    this.staffNeededGenerally = false,
    this.staffDays = const [],
    this.targetYear,
    this.targetMonth,
    this.durationDays,
    this.isPermanent = false,
    this.expiresAt,
    this.audienceMode = 'singleRoom',
    this.targetRoomIds = const [],
    this.acknowledgedUserIds = const [],
    required this.createdAt,
    this.updatedAt,
    this.comments = const [],
  });

  bool get isExpired =>
      !isPermanent && expiresAt != null && DateTime.now().isAfter(expiresAt!);

  Announcement copyWith({
    String? title,
    String? body,
    bool? isPinned,
    int? durationDays,
    bool? isPermanent,
    DateTime? expiresAt,
    bool clearExpiresAt = false,
    String? audienceMode,
    List<String>? targetRoomIds,
    List<String>? acknowledgedUserIds,
    DateTime? updatedAt,
    List<AnnouncementComment>? comments,
  }) =>
      Announcement(
        id: id,
        roomId: roomId,
        authorId: authorId,
        title: title ?? this.title,
        body: body ?? this.body,
        isPinned: isPinned ?? this.isPinned,
        isMonthlySchedule: isMonthlySchedule,
        isStaffSearch: isStaffSearch,
        staffRole: staffRole,
        staffShiftKind: staffShiftKind,
        staffNeededGenerally: staffNeededGenerally,
        staffDays: staffDays,
        targetYear: targetYear,
        targetMonth: targetMonth,
        durationDays: durationDays ?? this.durationDays,
        isPermanent: isPermanent ?? this.isPermanent,
        expiresAt: clearExpiresAt ? null : (expiresAt ?? this.expiresAt),
        audienceMode: audienceMode ?? this.audienceMode,
        targetRoomIds: targetRoomIds ?? this.targetRoomIds,
        acknowledgedUserIds: acknowledgedUserIds ?? this.acknowledgedUserIds,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        comments: comments ?? this.comments,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'authorId': authorId,
        'title': title,
        'body': body,
        'isPinned': isPinned,
        'isMonthlySchedule': isMonthlySchedule,
        'isStaffSearch': isStaffSearch,
        'staffRole': staffRole,
        'staffShiftKind': staffShiftKind?.name,
        'staffNeededGenerally': staffNeededGenerally,
        'staffDays': staffDays,
        'targetYear': targetYear,
        'targetMonth': targetMonth,
        'durationDays': durationDays,
        'isPermanent': isPermanent,
        'expiresAt': expiresAt?.toIso8601String(),
        'audienceMode': audienceMode,
        'targetRoomIds': targetRoomIds,
        'acknowledgedUserIds': acknowledgedUserIds,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'comments': comments.map((e) => e.toJson()).toList(),
      };

  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
        id: j['id'] as String,
        roomId: j['roomId'] as String? ?? '',
        authorId: j['authorId'] as String,
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        isPinned: j['isPinned'] as bool? ?? false,
        isMonthlySchedule: j['isMonthlySchedule'] as bool? ?? false,
        isStaffSearch: j['isStaffSearch'] as bool? ?? false,
        staffRole: j['staffRole'] as String?,
        staffShiftKind: j['staffShiftKind'] != null
            ? ShiftKindX.fromString(j['staffShiftKind'] as String?)
            : null,
        staffNeededGenerally: j['staffNeededGenerally'] as bool? ?? false,
        staffDays: List<int>.from(j['staffDays'] as List? ?? []),
        targetYear: j['targetYear'] as int?,
        targetMonth: j['targetMonth'] as int?,
        durationDays: (j['durationDays'] as num?)?.toInt(),
        isPermanent: j['isPermanent'] as bool? ?? false,
        expiresAt: j['expiresAt'] != null
            ? DateTime.tryParse(j['expiresAt'] as String)
            : null,
        audienceMode: j['audienceMode'] as String? ?? 'singleRoom',
        targetRoomIds: List<String>.from(j['targetRoomIds'] as List? ?? []),
        acknowledgedUserIds:
            List<String>.from(j['acknowledgedUserIds'] as List? ?? []),
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
        updatedAt: j['updatedAt'] != null
            ? DateTime.tryParse(j['updatedAt'] as String)
            : null,
        comments: (j['comments'] as List? ?? [])
            .map((e) => AnnouncementComment.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MemberAvailability {
  final String roomId;
  final String userId;
  final int year;
  final int month;
  final Map<int, bool> dayStatuses; // true = Çıxa bilirəm, false = Çıxa bilmirəm
  final int maxShifts;
  final bool isConfirmed; // Must press "Təsdiqlə və Göndər" to become active!
  final DateTime? confirmedAt;

  const MemberAvailability({
    required this.roomId,
    required this.userId,
    required this.year,
    required this.month,
    required this.dayStatuses,
    required this.maxShifts,
    this.isConfirmed = false,
    this.confirmedAt,
  });

  String get key => '${roomId}_${userId}_${year}_$month';

  MemberAvailability copyWith({
    Map<int, bool>? dayStatuses,
    int? maxShifts,
    bool? isConfirmed,
    DateTime? confirmedAt,
    bool clearConfirmedAt = false,
  }) =>
      MemberAvailability(
        roomId: roomId,
        userId: userId,
        year: year,
        month: month,
        dayStatuses: dayStatuses ?? this.dayStatuses,
        maxShifts: maxShifts ?? this.maxShifts,
        isConfirmed: isConfirmed ?? this.isConfirmed,
        confirmedAt:
            clearConfirmedAt ? null : (confirmedAt ?? this.confirmedAt),
      );

  Map<String, dynamic> toJson() => {
        'roomId': roomId,
        'userId': userId,
        'year': year,
        'month': month,
        'dayStatuses': dayStatuses.map((k, v) => MapEntry(k.toString(), v)),
        'maxShifts': maxShifts,
        'isConfirmed': isConfirmed,
        'confirmedAt': confirmedAt?.toIso8601String(),
      };

  factory MemberAvailability.fromJson(Map<String, dynamic> j) =>
      MemberAvailability(
        roomId: j['roomId'] as String,
        userId: j['userId'] as String,
        year: j['year'] as int,
        month: j['month'] as int,
        dayStatuses: (j['dayStatuses'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(int.parse(k), v as bool)),
        maxShifts: j['maxShifts'] as int? ?? 10,
        isConfirmed: j['isConfirmed'] as bool? ?? false,
        confirmedAt: j['confirmedAt'] != null
            ? DateTime.tryParse(j['confirmedAt'] as String)
            : null,
      );
}

/// Note: "Növbə başına nəfər" field has been intentionally removed per specification.
/// Weekends (Sat/Sun) are automatically detected & populated by the system.
class MonthlyScheduleConfig {
  final String roomId;
  final int year;
  final int month;
  final bool noSpecialDays;
  final List<int> specialDays;
  final int minRestDays;
  final bool isPublished;
  final DateTime? publishedAt;

  const MonthlyScheduleConfig({
    required this.roomId,
    required this.year,
    required this.month,
    this.noSpecialDays = true,
    this.specialDays = const [],
    this.minRestDays = 1,
    this.isPublished = false,
    this.publishedAt,
  });

  String get key => '${roomId}_${year}_$month';

  MonthlyScheduleConfig copyWith({
    bool? noSpecialDays,
    List<int>? specialDays,
    int? minRestDays,
    bool? isPublished,
    DateTime? publishedAt,
  }) =>
      MonthlyScheduleConfig(
        roomId: roomId,
        year: year,
        month: month,
        noSpecialDays: noSpecialDays ?? this.noSpecialDays,
        specialDays: specialDays ?? this.specialDays,
        minRestDays: minRestDays ?? this.minRestDays,
        isPublished: isPublished ?? this.isPublished,
        publishedAt: publishedAt ?? this.publishedAt,
      );

  Map<String, dynamic> toJson() => {
        'roomId': roomId,
        'year': year,
        'month': month,
        'noSpecialDays': noSpecialDays,
        'specialDays': specialDays,
        'minRestDays': minRestDays,
        'isPublished': isPublished,
        'publishedAt': publishedAt?.toIso8601String(),
      };

  factory MonthlyScheduleConfig.fromJson(Map<String, dynamic> j) =>
      MonthlyScheduleConfig(
        roomId: j['roomId'] as String,
        year: j['year'] as int,
        month: j['month'] as int,
        noSpecialDays: j['noSpecialDays'] as bool? ?? true,
        specialDays: List<int>.from(j['specialDays'] as List? ?? []),
        minRestDays: j['minRestDays'] as int? ?? 1,
        isPublished: j['isPublished'] as bool? ?? false,
        publishedAt: j['publishedAt'] != null
            ? DateTime.tryParse(j['publishedAt'] as String)
            : null,
      );
}

class ShiftAssignment {
  final String id;
  final String roomId;
  final int year;
  final int month;
  final int day;
  final String? userId; // null => empty/unfilled slot
  final ShiftKind shiftKind;
  final String startTime;
  final String endTime;
  final bool isSpecialDay;
  final bool isWeekend;
  final bool isPublished;
  final bool markedAbsent;
  final String? absentUserId;

  const ShiftAssignment({
    required this.id,
    required this.roomId,
    required this.year,
    required this.month,
    required this.day,
    this.userId,
    required this.shiftKind,
    required this.startTime,
    required this.endTime,
    this.isSpecialDay = false,
    this.isWeekend = false,
    this.isPublished = false,
    this.markedAbsent = false,
    this.absentUserId,
  });

  DateTime get date => DateTime(year, month, day);
  bool get isSaturday => date.weekday == DateTime.saturday;
  bool get isSunday => date.weekday == DateTime.sunday;
  bool get isEmpty => userId == null;

  ShiftAssignment copyWith({
    String? userId,
    bool clearUser = false,
    bool? isSpecialDay,
    bool? isPublished,
    bool? markedAbsent,
    String? absentUserId,
  }) =>
      ShiftAssignment(
        id: id,
        roomId: roomId,
        year: year,
        month: month,
        day: day,
        userId: clearUser ? null : (userId ?? this.userId),
        shiftKind: shiftKind,
        startTime: startTime,
        endTime: endTime,
        isSpecialDay: isSpecialDay ?? this.isSpecialDay,
        isWeekend: isWeekend,
        isPublished: isPublished ?? this.isPublished,
        markedAbsent: markedAbsent ?? this.markedAbsent,
        absentUserId: absentUserId ?? this.absentUserId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'year': year,
        'month': month,
        'day': day,
        'userId': userId,
        'shiftKind': shiftKind.name,
        'startTime': startTime,
        'endTime': endTime,
        'isSpecialDay': isSpecialDay,
        'isWeekend': isWeekend,
        'isPublished': isPublished,
        'markedAbsent': markedAbsent,
        'absentUserId': absentUserId,
      };

  factory ShiftAssignment.fromJson(Map<String, dynamic> j) => ShiftAssignment(
        id: j['id'] as String,
        roomId: j['roomId'] as String,
        year: j['year'] as int,
        month: j['month'] as int,
        day: j['day'] as int,
        userId: j['userId'] as String?,
        shiftKind: ShiftKindX.fromString(j['shiftKind'] as String?),
        startTime: j['startTime'] as String? ?? '09:00',
        endTime: j['endTime'] as String? ?? '18:00',
        isSpecialDay: j['isSpecialDay'] as bool? ?? false,
        isWeekend: j['isWeekend'] as bool? ?? false,
        isPublished: j['isPublished'] as bool? ?? false,
        markedAbsent: j['markedAbsent'] as bool? ?? false,
        absentUserId: j['absentUserId'] as String?,
      );
}

class AbsenceAlert {
  final String id;
  final String roomId;
  final String assignmentId;
  final int year;
  final int month;
  final int day;
  final String absentUserId;
  final List<String> comingUserIds;
  final List<String> notComingUserIds;
  final Map<String, String> userResponses;
  final String? filledByUserId;
  final DateTime createdAt;

  const AbsenceAlert({
    required this.id,
    required this.roomId,
    required this.assignmentId,
    required this.year,
    required this.month,
    required this.day,
    required this.absentUserId,
    required this.comingUserIds,
    required this.notComingUserIds,
    this.userResponses = const {},
    this.filledByUserId,
    required this.createdAt,
  });

  DateTime get date => DateTime(year, month, day);

  AbsenceAlert copyWith({
    List<String>? comingUserIds,
    List<String>? notComingUserIds,
    Map<String, String>? userResponses,
    String? filledByUserId,
  }) =>
      AbsenceAlert(
        id: id,
        roomId: roomId,
        assignmentId: assignmentId,
        year: year,
        month: month,
        day: day,
        absentUserId: absentUserId,
        comingUserIds: comingUserIds ?? this.comingUserIds,
        notComingUserIds: notComingUserIds ?? this.notComingUserIds,
        userResponses: userResponses ?? this.userResponses,
        filledByUserId: filledByUserId ?? this.filledByUserId,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'assignmentId': assignmentId,
        'year': year,
        'month': month,
        'day': day,
        'absentUserId': absentUserId,
        'comingUserIds': comingUserIds,
        'notComingUserIds': notComingUserIds,
        'userResponses': userResponses,
        'filledByUserId': filledByUserId,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AbsenceAlert.fromJson(Map<String, dynamic> j) => AbsenceAlert(
        id: j['id'] as String,
        roomId: j['roomId'] as String,
        assignmentId: j['assignmentId'] as String,
        year: j['year'] as int,
        month: j['month'] as int,
        day: j['day'] as int,
        absentUserId: j['absentUserId'] as String,
        comingUserIds: List<String>.from(j['comingUserIds'] as List? ?? []),
        notComingUserIds: List<String>.from(j['notComingUserIds'] as List? ?? []),
        userResponses: Map<String, String>.from(j['userResponses'] as Map? ?? {}),
        filledByUserId: j['filledByUserId'] as String?,
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

enum SwapStatus { pending, approved, rejected }

class SwapRequest {
  final String id;
  final String roomId;
  final String assignmentId;
  final String fromUserId;
  final String? toUserId;
  final String note;
  final SwapStatus status;
  final DateTime createdAt;

  const SwapRequest({
    required this.id,
    required this.roomId,
    required this.assignmentId,
    required this.fromUserId,
    this.toUserId,
    required this.note,
    this.status = SwapStatus.pending,
    required this.createdAt,
  });

  SwapRequest copyWith({SwapStatus? status}) => SwapRequest(
        id: id,
        roomId: roomId,
        assignmentId: assignmentId,
        fromUserId: fromUserId,
        toUserId: toUserId,
        note: note,
        status: status ?? this.status,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'assignmentId': assignmentId,
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'note': note,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SwapRequest.fromJson(Map<String, dynamic> j) => SwapRequest(
        id: j['id'] as String,
        roomId: j['roomId'] as String,
        assignmentId: j['assignmentId'] as String,
        fromUserId: j['fromUserId'] as String,
        toUserId: j['toUserId'] as String?,
        note: j['note'] as String? ?? '',
        status: SwapStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => SwapStatus.pending,
        ),
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

enum InviteStatus { pending, accepted, declined }

class RoomInvite {
  final String id;
  final String roomId;
  final String fromUserId;
  final String toUserId;
  final InviteStatus status;
  final DateTime createdAt;

  const RoomInvite({
    required this.id,
    required this.roomId,
    required this.fromUserId,
    required this.toUserId,
    this.status = InviteStatus.pending,
    required this.createdAt,
  });

  RoomInvite copyWith({InviteStatus? status}) => RoomInvite(
        id: id,
        roomId: roomId,
        fromUserId: fromUserId,
        toUserId: toUserId,
        status: status ?? this.status,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory RoomInvite.fromJson(Map<String, dynamic> j) => RoomInvite(
        id: j['id'] as String,
        roomId: j['roomId'] as String,
        fromUserId: j['fromUserId'] as String,
        toUserId: j['toUserId'] as String,
        status: InviteStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => InviteStatus.pending,
        ),
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Access request sent by a user to join a room (approved by owner/sub-admin).
class RoomJoinRequest {
  final String id;
  final String roomId;
  final String userId;
  final String note;
  final InviteStatus status;
  final DateTime createdAt;

  const RoomJoinRequest({
    required this.id,
    required this.roomId,
    required this.userId,
    this.note = '',
    this.status = InviteStatus.pending,
    required this.createdAt,
  });

  RoomJoinRequest copyWith({InviteStatus? status}) => RoomJoinRequest(
        id: id,
        roomId: roomId,
        userId: userId,
        note: note,
        status: status ?? this.status,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'userId': userId,
        'note': note,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory RoomJoinRequest.fromJson(Map<String, dynamic> j) => RoomJoinRequest(
        id: j['id'] as String,
        roomId: j['roomId'] as String,
        userId: j['userId'] as String,
        note: j['note'] as String? ?? '',
        status: InviteStatus.values.firstWhere(
          (e) => e.name == j['status'],
          orElse: () => InviteStatus.pending,
        ),
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Private 1-on-1 direct message between users with real-time delivery status & quote reply support.
class DirectMessage {
  final String id;
  final String fromUserId;
  final String toUserId;
  final String body;
  final bool isRead;
  final DateTime? deliveredAt;
  final DateTime? readAt;
  final String? replyToId;
  final String? replyToAuthorName;
  final String? replyToPreview;
  final DateTime createdAt;

  const DirectMessage({
    required this.id,
    required this.fromUserId,
    required this.toUserId,
    required this.body,
    this.isRead = false,
    this.deliveredAt,
    this.readAt,
    this.replyToId,
    this.replyToAuthorName,
    this.replyToPreview,
    required this.createdAt,
  });

  /// Returns `'read'` (green double check), `'delivered'` (grey double check), or `'sent'` (grey single check).
  String get deliveryStatus {
    if (isRead || readAt != null) return 'read';
    if (deliveredAt != null) return 'delivered';
    return 'sent';
  }

  DirectMessage copyWith({
    bool? isRead,
    DateTime? deliveredAt,
    DateTime? readAt,
  }) =>
      DirectMessage(
        id: id,
        fromUserId: fromUserId,
        toUserId: toUserId,
        body: body,
        isRead: isRead ?? this.isRead,
        deliveredAt: deliveredAt ?? this.deliveredAt,
        readAt: readAt ?? this.readAt,
        replyToId: replyToId,
        replyToAuthorName: replyToAuthorName,
        replyToPreview: replyToPreview,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'fromUserId': fromUserId,
        'toUserId': toUserId,
        'body': body,
        'isRead': isRead,
        'deliveredAt': deliveredAt?.toIso8601String(),
        'readAt': readAt?.toIso8601String(),
        'replyToId': replyToId,
        'replyToAuthorName': replyToAuthorName,
        'replyToPreview': replyToPreview,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DirectMessage.fromJson(Map<String, dynamic> j) => DirectMessage(
        id: j['id'] as String,
        fromUserId: j['fromUserId'] as String,
        toUserId: j['toUserId'] as String,
        body: j['body'] as String? ?? '',
        isRead: j['isRead'] as bool? ?? false,
        deliveredAt: j['deliveredAt'] != null
            ? DateTime.tryParse(j['deliveredAt'] as String)
            : null,
        readAt: j['readAt'] != null
            ? DateTime.tryParse(j['readAt'] as String)
            : null,
        replyToId: j['replyToId'] as String?,
        replyToAuthorName: j['replyToAuthorName'] as String?,
        replyToPreview: j['replyToPreview'] as String?,
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Admin-configurable Room Detail tab name and display order.
class RoomTabConfig {
  final String key; // 'announcements', 'schedule', 'info_shifts', 'members', 'special'
  final String title;
  final int order;

  const RoomTabConfig({
    required this.key,
    required this.title,
    required this.order,
  });

  static const List<RoomTabConfig> defaults = [
    RoomTabConfig(key: 'announcements', title: 'Otaq Elanları', order: 0),
    RoomTabConfig(key: 'schedule', title: 'Cədvəl', order: 1),
    RoomTabConfig(key: 'info_shifts', title: 'Məlumat və Növbələr', order: 2),
    RoomTabConfig(key: 'members', title: 'İştirakçılar', order: 3),
    RoomTabConfig(key: 'special', title: 'Xüsusi bölmə', order: 4),
  ];

  RoomTabConfig copyWith({String? title, int? order}) => RoomTabConfig(
        key: key,
        title: title ?? this.title,
        order: order ?? this.order,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'order': order,
      };

  factory RoomTabConfig.fromJson(Map<String, dynamic> j) => RoomTabConfig(
        key: j['key'] as String? ?? 'announcements',
        title: j['title'] as String? ?? '',
        order: (j['order'] as num?)?.toInt() ?? 0,
      );
}

/// Secure immutable activity journal entry recording Admin edits, config changes, and verifications.
class AuditLogEntry {
  final String id;
  final String actorId;
  final String actorName;
  final String action;
  final String targetType;
  final String targetId;
  final String details;
  final DateTime createdAt;

  const AuditLogEntry({
    required this.id,
    required this.actorId,
    required this.actorName,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.details,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'actorId': actorId,
        'actorName': actorName,
        'action': action,
        'targetType': targetType,
        'targetId': targetId,
        'details': details,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AuditLogEntry.fromJson(Map<String, dynamic> j) => AuditLogEntry(
        id: j['id'] as String? ?? '',
        actorId: j['actorId'] as String? ?? '',
        actorName: j['actorName'] as String? ?? 'Sistem',
        action: j['action'] as String? ?? '',
        targetType: j['targetType'] as String? ?? '',
        targetId: j['targetId'] as String? ?? '',
        details: j['details'] as String? ?? '',
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

/// Real-time tracking record for Room "Növbəni xatırlat" alerts and member-initiated replacement requests.
class ShiftReminderRecord {
  final String id;
  final String roomId;
  final String assignmentId;
  final int year;
  final int month;
  final int day;
  final String shiftLabel;
  final String originalUserId;
  /// `'reminder'` (owner scheduled) or `'replacement'` (member initiated at any time)
  final String kind;
  /// `'pending'`, `'confirmed'`, `'cant_come'`, `'shared'`, `'replaced'`
  final String status;
  final bool sharedWithOthers;
  final String? acceptedByUserId;
  /// Maps userId -> `'coming'` | `'cant_come'`
  final Map<String, String> responses;
  /// Maps userId -> ISO timestamp string
  final Map<String, String> responseTimes;
  final DateTime? scheduledAt;
  final DateTime createdAt;

  const ShiftReminderRecord({
    required this.id,
    required this.roomId,
    required this.assignmentId,
    required this.year,
    required this.month,
    required this.day,
    required this.shiftLabel,
    required this.originalUserId,
    this.kind = 'reminder',
    this.status = 'pending',
    this.sharedWithOthers = false,
    this.acceptedByUserId,
    this.responses = const {},
    this.responseTimes = const {},
    this.scheduledAt,
    required this.createdAt,
  });

  DateTime get shiftDate => DateTime(year, month, day);

  ShiftReminderRecord copyWith({
    String? status,
    bool? sharedWithOthers,
    String? acceptedByUserId,
    Map<String, String>? responses,
    Map<String, String>? responseTimes,
  }) =>
      ShiftReminderRecord(
        id: id,
        roomId: roomId,
        assignmentId: assignmentId,
        year: year,
        month: month,
        day: day,
        shiftLabel: shiftLabel,
        originalUserId: originalUserId,
        kind: kind,
        status: status ?? this.status,
        sharedWithOthers: sharedWithOthers ?? this.sharedWithOthers,
        acceptedByUserId: acceptedByUserId ?? this.acceptedByUserId,
        responses: responses ?? this.responses,
        responseTimes: responseTimes ?? this.responseTimes,
        scheduledAt: scheduledAt,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'roomId': roomId,
        'assignmentId': assignmentId,
        'year': year,
        'month': month,
        'day': day,
        'shiftLabel': shiftLabel,
        'originalUserId': originalUserId,
        'kind': kind,
        'status': status,
        'sharedWithOthers': sharedWithOthers,
        'acceptedByUserId': acceptedByUserId,
        'responses': responses,
        'responseTimes': responseTimes,
        'scheduledAt': scheduledAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory ShiftReminderRecord.fromJson(Map<String, dynamic> j) =>
      ShiftReminderRecord(
        id: j['id'] as String,
        roomId: j['roomId'] as String,
        assignmentId: j['assignmentId'] as String? ?? '',
        year: (j['year'] as num?)?.toInt() ?? DateTime.now().year,
        month: (j['month'] as num?)?.toInt() ?? DateTime.now().month,
        day: (j['day'] as num?)?.toInt() ?? DateTime.now().day,
        shiftLabel: j['shiftLabel'] as String? ?? '',
        originalUserId: j['originalUserId'] as String? ?? '',
        kind: j['kind'] as String? ?? 'reminder',
        status: j['status'] as String? ?? 'pending',
        sharedWithOthers: j['sharedWithOthers'] as bool? ?? false,
        acceptedByUserId: j['acceptedByUserId'] as String?,
        responses: (j['responses'] as Map? ?? {})
            .map((k, v) => MapEntry(k.toString(), v.toString())),
        responseTimes: (j['responseTimes'] as Map? ?? {})
            .map((k, v) => MapEntry(k.toString(), v.toString())),
        scheduledAt: j['scheduledAt'] != null
            ? DateTime.tryParse(j['scheduledAt'] as String)
            : null,
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

enum NotificationType {
  absenceAlert,
  vacantOffer,
  newAnnouncement,
  monthlySchedule,
  emptySlot,
  conflict,
  invite,
  joinRequest,
  swapRequest,
  scheduleChange,
  reminder,
  directMessage,
  shiftReminder,
  shiftReminderOwnerAlert,
  shiftReplacementOffer,
}

class AppNotification {
  final String id;
  final NotificationType type;
  final String recipientId;
  final String title;
  final String body;
  final String? roomId;
  final String? relatedId;
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.recipientId,
    required this.title,
    required this.body,
    this.roomId,
    this.relatedId,
    this.isRead = false,
    required this.createdAt,
  });

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        type: type,
        recipientId: recipientId,
        title: title,
        body: body,
        roomId: roomId,
        relatedId: relatedId,
        isRead: isRead ?? this.isRead,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'recipientId': recipientId,
        'title': title,
        'body': body,
        'roomId': roomId,
        'relatedId': relatedId,
        'isRead': isRead,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        type: NotificationType.values.firstWhere(
          (e) => e.name == j['type'],
          orElse: () => NotificationType.newAnnouncement,
        ),
        recipientId: j['recipientId'] as String,
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        roomId: j['roomId'] as String?,
        relatedId: j['relatedId'] as String?,
        isRead: j['isRead'] as bool? ?? false,
        createdAt:
            DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class NotificationPrefs {
  final bool newAnnouncement;
  final bool schedulePublished;
  final bool emptySlots;
  final bool conflicts;
  final bool invites;
  final bool absences;
  final bool directMessages;

  const NotificationPrefs({
    this.newAnnouncement = true,
    this.schedulePublished = true,
    this.emptySlots = true,
    this.conflicts = true,
    this.invites = true,
    this.absences = true,
    this.directMessages = true,
  });

  NotificationPrefs copyWith({
    bool? newAnnouncement,
    bool? schedulePublished,
    bool? emptySlots,
    bool? conflicts,
    bool? invites,
    bool? absences,
    bool? directMessages,
  }) =>
      NotificationPrefs(
        newAnnouncement: newAnnouncement ?? this.newAnnouncement,
        schedulePublished: schedulePublished ?? this.schedulePublished,
        emptySlots: emptySlots ?? this.emptySlots,
        conflicts: conflicts ?? this.conflicts,
        invites: invites ?? this.invites,
        absences: absences ?? this.absences,
        directMessages: directMessages ?? this.directMessages,
      );

  bool allows(NotificationType type) {
    switch (type) {
      case NotificationType.newAnnouncement:
      case NotificationType.reminder:
        return newAnnouncement;
      case NotificationType.monthlySchedule:
      case NotificationType.swapRequest:
      case NotificationType.scheduleChange:
      case NotificationType.shiftReminder:
      case NotificationType.shiftReminderOwnerAlert:
        return schedulePublished;
      case NotificationType.emptySlot:
        return emptySlots;
      case NotificationType.conflict:
        return conflicts;
      case NotificationType.invite:
      case NotificationType.joinRequest:
        return invites;
      case NotificationType.absenceAlert:
      case NotificationType.vacantOffer:
      case NotificationType.shiftReplacementOffer:
        return absences;
      case NotificationType.directMessage:
        return directMessages;
    }
  }

  Map<String, dynamic> toJson() => {
        'newAnnouncement': newAnnouncement,
        'schedulePublished': schedulePublished,
        'emptySlots': emptySlots,
        'conflicts': conflicts,
        'invites': invites,
        'absences': absences,
        'directMessages': directMessages,
      };

  factory NotificationPrefs.fromJson(Map<String, dynamic> j) =>
      NotificationPrefs(
        newAnnouncement: j['newAnnouncement'] as bool? ?? true,
        schedulePublished: j['schedulePublished'] as bool? ?? true,
        emptySlots: j['emptySlots'] as bool? ?? true,
        conflicts: j['conflicts'] as bool? ?? true,
        invites: j['invites'] as bool? ?? true,
        absences: j['absences'] as bool? ?? true,
        directMessages: j['directMessages'] as bool? ?? true,
      );
}

/// Detailed 5-metric statistics per participant + historical special day count.
class MemberFairnessStats {
  final String userId;
  final int total;
  final int weekday;
  final int saturday;
  final int sunday;
  final int specialDays;
  final int historicalSpecialDays;

  int get weekend => saturday + sunday;

  const MemberFairnessStats({
    required this.userId,
    required this.total,
    required this.weekday,
    required this.saturday,
    required this.sunday,
    required this.specialDays,
    this.historicalSpecialDays = 0,
  });
}
