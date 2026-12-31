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

  String get keyName => name;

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

class AppUser {
  final String id;
  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final bool emailVerified;
  final String phone;
  final String specialty;
  final String facility;
  final String passwordHash;
  final bool isBlocked;
  final bool isAdmin;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.emailVerified,
    required this.phone,
    required this.specialty,
    required this.facility,
    required this.passwordHash,
    this.isBlocked = false,
    this.isAdmin = false,
    required this.createdAt,
  });

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final a = firstName.isNotEmpty ? firstName[0].toUpperCase() : '';
    final b = lastName.isNotEmpty ? lastName[0].toUpperCase() : '';
    final out = '$a$b';
    return out.isEmpty ? 'İ' : out;
  }

  AppUser copyWith({
    String? firstName,
    String? lastName,
    String? username,
    String? email,
    bool? emailVerified,
    String? phone,
    String? specialty,
    String? facility,
    String? passwordHash,
    bool? isBlocked,
    bool? isAdmin,
  }) {
    return AppUser(
      id: id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      username: username ?? this.username,
      email: email ?? this.email,
      emailVerified: emailVerified ?? this.emailVerified,
      phone: phone ?? this.phone,
      specialty: specialty ?? this.specialty,
      facility: facility ?? this.facility,
      passwordHash: passwordHash ?? this.passwordHash,
      isBlocked: isBlocked ?? this.isBlocked,
      isAdmin: isAdmin ?? this.isAdmin,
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
        'phone': phone,
        'specialty': specialty,
        'facility': facility,
        'passwordHash': passwordHash,
        'isBlocked': isBlocked,
        'isAdmin': isAdmin,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        firstName: j['firstName'] as String? ?? '',
        lastName: j['lastName'] as String? ?? '',
        username: j['username'] as String? ?? '',
        email: j['email'] as String? ?? '',
        emailVerified: j['emailVerified'] as bool? ?? false,
        phone: j['phone'] as String? ?? '',
        specialty: j['specialty'] as String? ?? 'Digər',
        facility: j['facility'] as String? ?? '',
        passwordHash: j['passwordHash'] as String? ?? '',
        isBlocked: j['isBlocked'] as bool? ?? false,
        isAdmin: j['isAdmin'] as bool? ?? false,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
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
  final String ownerId;
  final List<String> memberIds;
  final List<String> moderatorIds;
  final List<String> blockedUserIds;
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
    required this.ownerId,
    required this.memberIds,
    this.moderatorIds = const [],
    this.blockedUserIds = const [],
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
    List<String>? memberIds,
    List<String>? moderatorIds,
    List<String>? blockedUserIds,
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
      ownerId: ownerId,
      memberIds: memberIds ?? this.memberIds,
      moderatorIds: moderatorIds ?? this.moderatorIds,
      blockedUserIds: blockedUserIds ?? this.blockedUserIds,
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
        'ownerId': ownerId,
        'memberIds': memberIds,
        'moderatorIds': moderatorIds,
        'blockedUserIds': blockedUserIds,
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
        ownerId: j['ownerId'] as String,
        memberIds: List<String>.from(j['memberIds'] as List? ?? []),
        moderatorIds: List<String>.from(j['moderatorIds'] as List? ?? []),
        blockedUserIds: List<String>.from(j['blockedUserIds'] as List? ?? []),
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class AnnouncementComment {
  final String id;
  final String authorId;
  final String body;
  final DateTime createdAt;

  const AnnouncementComment({
    required this.id,
    required this.authorId,
    required this.body,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'authorId': authorId,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AnnouncementComment.fromJson(Map<String, dynamic> j) =>
      AnnouncementComment(
        id: j['id'] as String,
        authorId: j['authorId'] as String,
        body: j['body'] as String,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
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
  final int? targetYear;
  final int? targetMonth;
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
    this.targetYear,
    this.targetMonth,
    required this.createdAt,
    this.updatedAt,
    this.comments = const [],
  });

  Announcement copyWith({
    String? title,
    String? body,
    bool? isPinned,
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
        targetYear: targetYear,
        targetMonth: targetMonth,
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
        'targetYear': targetYear,
        'targetMonth': targetMonth,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'comments': comments.map((e) => e.toJson()).toList(),
      };

  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
        id: j['id'] as String,
        roomId: j['roomId'] as String,
        authorId: j['authorId'] as String,
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        isPinned: j['isPinned'] as bool? ?? false,
        isMonthlySchedule: j['isMonthlySchedule'] as bool? ?? false,
        targetYear: j['targetYear'] as int?,
        targetMonth: j['targetMonth'] as int?,
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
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

  const MemberAvailability({
    required this.roomId,
    required this.userId,
    required this.year,
    required this.month,
    required this.dayStatuses,
    required this.maxShifts,
  });

  String get key => '${roomId}_${userId}_${year}_$month';

  MemberAvailability copyWith({
    Map<int, bool>? dayStatuses,
    int? maxShifts,
  }) =>
      MemberAvailability(
        roomId: roomId,
        userId: userId,
        year: year,
        month: month,
        dayStatuses: dayStatuses ?? this.dayStatuses,
        maxShifts: maxShifts ?? this.maxShifts,
      );

  Map<String, dynamic> toJson() => {
        'roomId': roomId,
        'userId': userId,
        'year': year,
        'month': month,
        'dayStatuses': dayStatuses.map((k, v) => MapEntry(k.toString(), v)),
        'maxShifts': maxShifts,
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
      );
}

class MonthlyScheduleConfig {
  final String roomId;
  final int year;
  final int month;
  final bool noSpecialDays;
  final List<int> specialDays;
  final int staffPerShift;
  final int minRestDays;
  final bool isPublished;
  final DateTime? publishedAt;

  const MonthlyScheduleConfig({
    required this.roomId,
    required this.year,
    required this.month,
    this.noSpecialDays = true,
    this.specialDays = const [],
    this.staffPerShift = 1,
    this.minRestDays = 1,
    this.isPublished = false,
    this.publishedAt,
  });

  String get key => '${roomId}_${year}_$month';

  MonthlyScheduleConfig copyWith({
    bool? noSpecialDays,
    List<int>? specialDays,
    int? staffPerShift,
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
        staffPerShift: staffPerShift ?? this.staffPerShift,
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
        'staffPerShift': staffPerShift,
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
        staffPerShift: j['staffPerShift'] as int? ?? 1,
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
  final Map<String, String> userResponses; // userId -> 'accepted' | 'declined'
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
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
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
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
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
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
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
  swapRequest,
  reminder,
}

class AppNotification {
  final String id;
  final NotificationType type;
  final String recipientId;
  final String title;
  final String body;
  final String? roomId;
  final String? relatedId; // e.g., absenceAlertId, inviteId, announcementId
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
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class NotificationPrefs {
  final bool newAnnouncement;
  final bool schedulePublished;
  final bool emptySlots;
  final bool conflicts;
  final bool invites;
  final bool absences;

  const NotificationPrefs({
    this.newAnnouncement = true,
    this.schedulePublished = true,
    this.emptySlots = true,
    this.conflicts = true,
    this.invites = true,
    this.absences = true,
  });

  NotificationPrefs copyWith({
    bool? newAnnouncement,
    bool? schedulePublished,
    bool? emptySlots,
    bool? conflicts,
    bool? invites,
    bool? absences,
  }) =>
      NotificationPrefs(
        newAnnouncement: newAnnouncement ?? this.newAnnouncement,
        schedulePublished: schedulePublished ?? this.schedulePublished,
        emptySlots: emptySlots ?? this.emptySlots,
        conflicts: conflicts ?? this.conflicts,
        invites: invites ?? this.invites,
        absences: absences ?? this.absences,
      );

  bool allows(NotificationType type) {
    switch (type) {
      case NotificationType.newAnnouncement:
      case NotificationType.reminder:
        return newAnnouncement;
      case NotificationType.monthlySchedule:
      case NotificationType.swapRequest:
        return schedulePublished;
      case NotificationType.emptySlot:
        return emptySlots;
      case NotificationType.conflict:
        return conflicts;
      case NotificationType.invite:
        return invites;
      case NotificationType.absenceAlert:
      case NotificationType.vacantOffer:
        return absences;
    }
  }

  Map<String, dynamic> toJson() => {
        'newAnnouncement': newAnnouncement,
        'schedulePublished': schedulePublished,
        'emptySlots': emptySlots,
        'conflicts': conflicts,
        'invites': invites,
        'absences': absences,
      };

  factory NotificationPrefs.fromJson(Map<String, dynamic> j) =>
      NotificationPrefs(
        newAnnouncement: j['newAnnouncement'] as bool? ?? true,
        schedulePublished: j['schedulePublished'] as bool? ?? true,
        emptySlots: j['emptySlots'] as bool? ?? true,
        conflicts: j['conflicts'] as bool? ?? true,
        invites: j['invites'] as bool? ?? true,
        absences: j['absences'] as bool? ?? true,
      );
}

class MemberFairnessStats {
  final String userId;
  final int total;
  final int weekday;
  final int weekend;
  final int specialDays;

  const MemberFairnessStats({
    required this.userId,
    required this.total,
    required this.weekday,
    required this.weekend,
    required this.specialDays,
  });
}
