import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/az_dates.dart';
import '../core/security.dart';
import '../models/models.dart';
import '../services/scheduler.dart';
import 'seed_data.dart';

class AppState extends ChangeNotifier {
  static const String _storageKey = 'novbe_app_state_v1';
  static const _uuid = Uuid();

  bool _initialized = false;
  bool get initialized => _initialized;

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  bool _rememberMe = true;
  bool get rememberMe => _rememberMe;

  String? _currentUserId;
  String? get currentUserId => _currentUserId;

  String _platformRules = '';
  String get platformRules => _platformRules;

  NotificationPrefs _notifPrefs = const NotificationPrefs();
  NotificationPrefs get notifPrefs => _notifPrefs;

  List<AppUser> _users = [];
  List<Room> _rooms = [];
  List<Announcement> _announcements = [];
  List<MemberAvailability> _availabilities = [];
  List<MonthlyScheduleConfig> _configs = [];
  List<ShiftAssignment> _assignments = [];
  List<AbsenceAlert> _absenceAlerts = [];
  List<RoomInvite> _invites = [];
  List<SwapRequest> _swaps = [];
  List<AppNotification> _notifications = [];

  // Pending Gmail verification session state
  String? _pendingGmailEmail;
  String? _pendingGmailCode;
  String? get pendingGmailEmail => _pendingGmailEmail;
  String? get pendingGmailCode => _pendingGmailCode;

  AppUser? get currentUser {
    if (_currentUserId == null) return null;
    return userById(_currentUserId!);
  }

  bool get isCurrentAdmin => currentUser?.isAdmin ?? false;

  List<AppUser> get allUsers => List.unmodifiable(_users);
  List<Room> get allRooms => List.unmodifiable(_rooms);
  List<AbsenceAlert> get allAbsenceAlerts => List.unmodifiable(_absenceAlerts);
  List<RoomInvite> get allInvites => List.unmodifiable(_invites);
  List<SwapRequest> get allSwaps => List.unmodifiable(_swaps);

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _loadFromJson(data);
      } catch (_) {
        _applySeed();
      }
    } else {
      _applySeed();
    }
    _initialized = true;
    notifyListeners();
    await _persist();
  }

  void _applySeed() {
    final seed = buildInitialSeed();
    _users = seed.users;
    _rooms = seed.rooms;
    _announcements = seed.announcements;
    _availabilities = seed.availabilities;
    _configs = seed.configs;
    _assignments = seed.assignments;
    _absenceAlerts = seed.absenceAlerts;
    _invites = seed.invites;
    _swaps = seed.swaps;
    _notifications = seed.notifications;
    _platformRules = seed.platformRules;
    _currentUserId = null; // Show Login screen first matching mockups
    _themeMode = ThemeMode.light;
  }

  void _loadFromJson(Map<String, dynamic> d) {
    _themeMode = d['themeMode'] == 'dark' ? ThemeMode.dark : ThemeMode.light;
    _rememberMe = d['rememberMe'] as bool? ?? true;
    _currentUserId = _rememberMe ? d['currentUserId'] as String? : null;
    _platformRules = d['platformRules'] as String? ?? '';
    _notifPrefs = NotificationPrefs.fromJson(
      (d['notifPrefs'] as Map<String, dynamic>?) ?? {},
    );
    _users = (d['users'] as List? ?? [])
        .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
        .toList();
    _rooms = (d['rooms'] as List? ?? [])
        .map((e) => Room.fromJson(e as Map<String, dynamic>))
        .toList();
    _announcements = (d['announcements'] as List? ?? [])
        .map((e) => Announcement.fromJson(e as Map<String, dynamic>))
        .toList();
    _availabilities = (d['availabilities'] as List? ?? [])
        .map((e) => MemberAvailability.fromJson(e as Map<String, dynamic>))
        .toList();
    _configs = (d['configs'] as List? ?? [])
        .map((e) => MonthlyScheduleConfig.fromJson(e as Map<String, dynamic>))
        .toList();
    _assignments = (d['assignments'] as List? ?? [])
        .map((e) => ShiftAssignment.fromJson(e as Map<String, dynamic>))
        .toList();
    _absenceAlerts = (d['absenceAlerts'] as List? ?? [])
        .map((e) => AbsenceAlert.fromJson(e as Map<String, dynamic>))
        .toList();
    _invites = (d['invites'] as List? ?? [])
        .map((e) => RoomInvite.fromJson(e as Map<String, dynamic>))
        .toList();
    _swaps = (d['swaps'] as List? ?? [])
        .map((e) => SwapRequest.fromJson(e as Map<String, dynamic>))
        .toList();
    _notifications = (d['notifications'] as List? ?? [])
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();

    // If current user was deleted or blocked, sign out cleanly
    if (_currentUserId != null) {
      final u = userById(_currentUserId!);
      if (u == null || u.isBlocked) {
        _currentUserId = null;
      }
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = {
        'themeMode': _themeMode == ThemeMode.dark ? 'dark' : 'light',
        'rememberMe': _rememberMe,
        'currentUserId': _rememberMe ? _currentUserId : null,
        'platformRules': _platformRules,
        'notifPrefs': _notifPrefs.toJson(),
        'users': _users.map((e) => e.toJson()).toList(),
        'rooms': _rooms.map((e) => e.toJson()).toList(),
        'announcements': _announcements.map((e) => e.toJson()).toList(),
        'availabilities': _availabilities.map((e) => e.toJson()).toList(),
        'configs': _configs.map((e) => e.toJson()).toList(),
        'assignments': _assignments.map((e) => e.toJson()).toList(),
        'absenceAlerts': _absenceAlerts.map((e) => e.toJson()).toList(),
        'invites': _invites.map((e) => e.toJson()).toList(),
        'swaps': _swaps.map((e) => e.toJson()).toList(),
        'notifications': _notifications.map((e) => e.toJson()).toList(),
      };
      await prefs.setString(_storageKey, jsonEncode(data));
    } catch (_) {
      // Fail gracefully in memory if storage quota exceeded
    }
  }

  void _commit() {
    notifyListeners();
    _persist();
  }

  // ---------------- HELPERS ----------------

  AppUser? userById(String id) {
    for (final u in _users) {
      if (u.id == id) return u;
    }
    return null;
  }

  Room? roomById(String id) {
    for (final r in _rooms) {
      if (r.id == id) return r;
    }
    return null;
  }

  AbsenceAlert? absenceAlertById(String id) {
    for (final a in _absenceAlerts) {
      if (a.id == id) return a;
    }
    return null;
  }

  RoomInvite? inviteById(String id) {
    for (final i in _invites) {
      if (i.id == id) return i;
    }
    return null;
  }

  // ---------------- THEME & PREFS ----------------

  void toggleTheme(bool dark) {
    _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    _commit();
  }

  void updateNotifPrefs(NotificationPrefs prefs) {
    _notifPrefs = prefs;
    _commit();
  }

  // ---------------- AUTH ----------------

  String? login({
    required String identifier,
    required String password,
    required bool rememberMe,
  }) {
    final key = identifier.trim().toLowerCase();
    if (key.isEmpty || password.isEmpty) {
      return 'Zəhmət olmasa ad/e-poçt və parolu daxil edin.';
    }
    AppUser? matched;
    for (final u in _users) {
      if (u.username.toLowerCase() == key ||
          u.email.toLowerCase() == key ||
          u.fullName.toLowerCase() == key) {
        matched = u;
        break;
      }
    }
    if (matched == null) {
      return 'İstifadəçi tapılmadı.';
    }
    if (matched.isBlocked) {
      return 'Bu hesab Admin tərəfindən bloklanıb.';
    }
    if (!SecurityHelper.verifyPassword(password, matched.passwordHash)) {
      return 'Parol yanlışdır.';
    }
    _rememberMe = rememberMe;
    _currentUserId = matched.id;
    _commit();
    return null;
  }

  String? register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String confirmPassword,
    required String specialty,
    String facility = 'Mərkəzi Klinika',
    String phone = '',
  }) {
    final fn = firstName.trim();
    final ln = lastName.trim();
    final em = email.trim().toLowerCase();
    if (fn.isEmpty || ln.isEmpty) {
      return 'Ad və soyad daxil edin.';
    }
    if (password.length < 4) {
      return 'Parol ən azı 4 simvol olmalıdır.';
    }
    if (password != confirmPassword) {
      return 'Parollar uyğun gəlmir.';
    }
    if (em.isNotEmpty) {
      if (!em.contains('@') || !em.contains('.')) {
        return 'Düzgün e-poçt ünvanı daxil edin.';
      }
      final dupEmail = _users.any((u) => u.email.toLowerCase() == em);
      if (dupEmail) {
        return 'Bu e-poçt ünvanı artıq qeydiyyatdan keçib.';
      }
    }

    var baseUser = fn
        .toLowerCase()
        .replaceAll('ə', 'e')
        .replaceAll('ğ', 'g')
        .replaceAll('ı', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ç', 'c')
        .replaceAll('ö', 'o')
        .replaceAll('ü', 'u')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (baseUser.isEmpty) baseUser = 'user';
    var uname = baseUser;
    var suffix = 1;
    while (_users.any((u) => u.username.toLowerCase() == uname)) {
      uname = '$baseUser$suffix';
      suffix++;
    }

    // STRICT ADMIN RULE: ONLY 'rufetmensimli196@gmail.com' becomes Admin.
    final isAdmin = SecurityHelper.isAdminEmail(em);

    final newUser = AppUser(
      id: 'u_${_uuid.v4().substring(0, 8)}',
      firstName: fn,
      lastName: ln,
      username: uname,
      email: em,
      emailVerified: false, // Gmail verification flow happens via step-by-step button in Profile
      phone: phone.trim(),
      specialty: specialty.trim().isEmpty ? 'Digər' : specialty.trim(),
      facility: facility.trim(),
      passwordHash: SecurityHelper.hashPassword(password),
      isAdmin: isAdmin,
      createdAt: DateTime.now(),
    );

    _users.add(newUser);
    _currentUserId = newUser.id;
    _rememberMe = true;
    _commit();
    return null;
  }

  void logout() {
    _currentUserId = null;
    _pendingGmailCode = null;
    _pendingGmailEmail = null;
    _commit();
  }

  void updateProfile({
    String? firstName,
    String? lastName,
    String? phone,
    String? specialty,
    String? facility,
  }) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((e) => e.id == u.id);
    if (idx < 0) return;
    _users[idx] = u.copyWith(
      firstName: firstName?.trim(),
      lastName: lastName?.trim(),
      phone: phone?.trim(),
      specialty: specialty?.trim(),
      facility: facility?.trim(),
    );
    _commit();
  }

  String? changePassword({
    required String oldPassword,
    required String newPassword,
  }) {
    final u = currentUser;
    if (u == null) return 'İstifadəçi tapılmadı.';
    if (!SecurityHelper.verifyPassword(oldPassword, u.passwordHash)) {
      return 'Mövcud parol yanlışdır.';
    }
    if (newPassword.length < 4) {
      return 'Yeni parol ən azı 4 simvol olmalıdır.';
    }
    final idx = _users.indexWhere((e) => e.id == u.id);
    _users[idx] = u.copyWith(
      passwordHash: SecurityHelper.hashPassword(newPassword),
    );
    _commit();
    return null;
  }

  // ---------------- GMAIL STEP-BY-STEP VERIFICATION ----------------

  String? startGmailVerification(String email) {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty || !clean.contains('@') || !clean.contains('.')) {
      return 'Düzgün Gmail ünvanı daxil edin (məs: ad@gmail.com).';
    }
    _pendingGmailEmail = clean;
    _pendingGmailCode = SecurityHelper.generate6DigitCode();
    notifyListeners();
    return null;
  }

  String? confirmGmailVerification(String enteredCode) {
    final u = currentUser;
    if (u == null || _pendingGmailEmail == null || _pendingGmailCode == null) {
      return 'Doğrulama sessiyası tapılmadı.';
    }
    if (enteredCode.trim() != _pendingGmailCode) {
      return 'Daxil edilən kod yanlışdır.';
    }
    final idx = _users.indexWhere((e) => e.id == u.id);
    if (idx >= 0) {
      // Keep isAdmin strictly immutable after registration
      _users[idx] = u.copyWith(
        email: _pendingGmailEmail!,
        emailVerified: true,
      );
    }
    _pendingGmailEmail = null;
    _pendingGmailCode = null;
    _commit();
    return null;
  }

  void clearGmailVerificationSession() {
    _pendingGmailEmail = null;
    _pendingGmailCode = null;
    notifyListeners();
  }

  // ---------------- USER SEARCH ----------------

  List<AppUser> searchUsers(String query) {
    final q = query.trim().toLowerCase();
    return _users.where((u) {
      if (u.id == _currentUserId) return false;
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q) ||
          u.specialty.toLowerCase().contains(q) ||
          u.facility.toLowerCase().contains(q);
    }).toList();
  }

  // ---------------- ROOMS ----------------

  /// Search rooms strictly hides `inviteOnly` (Tam gizli) rooms from non-members.
  List<Room> searchRooms(String query) {
    final q = query.trim().toLowerCase();
    final uid = _currentUserId;
    return _rooms.where((r) {
      final isMember = uid != null && r.memberIds.contains(uid);
      if (r.roomType == RoomType.inviteOnly && !isMember) {
        return false;
      }
      if (q.isEmpty) return true;
      return r.name.toLowerCase().contains(q) ||
          r.hospitalName.toLowerCase().contains(q) ||
          r.category.toLowerCase().contains(q) ||
          r.cityDistrict.toLowerCase().contains(q);
    }).toList();
  }

  List<Room> myRooms([String? userId]) {
    final uid = userId ?? _currentUserId;
    if (uid == null) return [];
    return _rooms.where((r) => r.memberIds.contains(uid)).toList();
  }

  /// For "Otağına qoşul" button on another user's profile:
  /// Shows ONLY Açıq (public) and Şifrəli (password) rooms!
  List<Room> joinableRoomsOfUser(String userId) {
    return _rooms
        .where(
          (r) =>
              r.memberIds.contains(userId) &&
              r.roomType != RoomType.inviteOnly,
        )
        .toList();
  }

  /// For "Otağıma dəvət et" button on another user's profile:
  /// Owner can pick from ALL rooms they own/moderate (Açıq, Şifrəli, Tam gizli).
  List<Room> invitableRoomsByCurrentUser() {
    final uid = _currentUserId;
    if (uid == null) return [];
    return _rooms.where((r) => r.isOwnerOrModerator(uid)).toList();
  }

  Room? createRoom({
    required String name,
    required ShiftKind shiftKind,
    required String cityDistrict,
    required String hospitalName,
    required String category,
    required String rolePosition,
    required String note,
    required RoomType roomType,
    String? password,
    required bool postToAnnouncements,
    required String iconKey,
  }) {
    final u = currentUser;
    if (u == null) return null;

    // Enforce requirement: 'Yalnız dəvətlə' automatically disables posting to announcements!
    final effectivePost =
        roomType == RoomType.inviteOnly ? false : postToAnnouncements;
    final hashedRoomPass = (roomType == RoomType.passwordRoom &&
            password != null &&
            password.trim().isNotEmpty)
        ? SecurityHelper.hashPassword(password.trim())
        : null;

    final room = Room(
      id: 'r_${_uuid.v4().substring(0, 8)}',
      name: name.trim(),
      shiftKind: shiftKind,
      cityDistrict: cityDistrict.trim(),
      hospitalName: hospitalName.trim(),
      category: category.trim(),
      rolePosition: rolePosition.trim(),
      note: note.trim(),
      roomType: roomType,
      passwordHash: hashedRoomPass,
      postToAnnouncements: effectivePost,
      iconKey: iconKey,
      ownerId: u.id,
      memberIds: [u.id],
      createdAt: DateTime.now(),
    );

    _rooms.insert(0, room);

    // Dynamically publish to Baza Elanlar when enabled
    if (effectivePost) {
      _announcements.insert(
        0,
        Announcement(
          id: 'ann_${_uuid.v4().substring(0, 8)}',
          roomId: room.id,
          authorId: u.id,
          title: 'Yeni otaq yaradıldı: ${room.name}',
          body:
              '${room.hospitalName} • ${room.shiftKind.label} • ${room.category} (${room.rolePosition})',
          isPinned: false,
          createdAt: DateTime.now(),
        ),
      );
    }

    _commit();
    return room;
  }

  /// Join room directly (public) or with password check (passwordRoom).
  String? joinRoom(String roomId, {String? password}) {
    final u = currentUser;
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (u == null || rIdx < 0) return 'Otaq tapılmadı.';
    final room = _rooms[rIdx];

    if (room.memberIds.contains(u.id)) return null;
    if (room.blockedUserIds.contains(u.id)) {
      return 'Siz bu otağa girişdən bloklanmısınız.';
    }
    if (room.roomType == RoomType.inviteOnly) {
      return 'Bu otaq tam gizlidir. Yalnız dəvətlə qoşula bilərsiniz.';
    }
    if (room.roomType == RoomType.passwordRoom) {
      if (password == null || password.trim().isEmpty) {
        return 'Otaq şifrəsini daxil edin.';
      }
      if (room.passwordHash == null ||
          !SecurityHelper.verifyPassword(password.trim(), room.passwordHash!)) {
        return 'Otaq şifrəsi yanlışdır.';
      }
    }

    _rooms[rIdx] = room.copyWith(memberIds: [...room.memberIds, u.id]);
    _pushNotification(
      type: NotificationType.newAnnouncement,
      recipientId: room.ownerId,
      title: '${u.fullName} otağa qoşuldu',
      body: '${room.name} otağında yeni iştirakçı.',
      roomId: room.id,
    );
    _commit();
    return null;
  }

  /// Owner controls
  void removeMemberFromRoom(String roomId, String targetUserId, {bool block = false}) {
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx < 0) return;
    final room = _rooms[rIdx];
    if (targetUserId == room.ownerId) return;

    final updatedMembers =
        room.memberIds.where((id) => id != targetUserId).toList();
    final updatedMods =
        room.moderatorIds.where((id) => id != targetUserId).toList();
    final updatedBlocked = block && !room.blockedUserIds.contains(targetUserId)
        ? [...room.blockedUserIds, targetUserId]
        : room.blockedUserIds;

    _rooms[rIdx] = room.copyWith(
      memberIds: updatedMembers,
      moderatorIds: updatedMods,
      blockedUserIds: updatedBlocked,
    );
    _commit();
  }

  void toggleBlockUserInRoom(String roomId, String targetUserId) {
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx < 0) return;
    final room = _rooms[rIdx];
    final isBlocked = room.blockedUserIds.contains(targetUserId);
    final updatedBlocked = isBlocked
        ? room.blockedUserIds.where((id) => id != targetUserId).toList()
        : [...room.blockedUserIds, targetUserId];
    final updatedMembers = isBlocked
        ? room.memberIds
        : room.memberIds.where((id) => id != targetUserId).toList();
    _rooms[rIdx] = room.copyWith(
      blockedUserIds: updatedBlocked,
      memberIds: updatedMembers,
    );
    _commit();
  }

  void toggleModeratorInRoom(String roomId, String targetUserId) {
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx < 0) return;
    final room = _rooms[rIdx];
    if (targetUserId == room.ownerId) return;
    final isMod = room.moderatorIds.contains(targetUserId);
    final updated = isMod
        ? room.moderatorIds.where((id) => id != targetUserId).toList()
        : [...room.moderatorIds, targetUserId];
    _rooms[rIdx] = room.copyWith(moderatorIds: updated);
    _commit();
  }

  void updateRoomPrivacyAndPassword({
    required String roomId,
    required RoomType roomType,
    String? newPassword,
  }) {
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx < 0) return;
    final room = _rooms[rIdx];
    String? passHash = room.passwordHash;
    var clearPass = false;
    if (roomType == RoomType.passwordRoom) {
      if (newPassword != null && newPassword.trim().isNotEmpty) {
        passHash = SecurityHelper.hashPassword(newPassword.trim());
      }
    } else {
      clearPass = true;
    }
    _rooms[rIdx] = room.copyWith(
      roomType: roomType,
      passwordHash: passHash,
      clearPassword: clearPass,
      postToAnnouncements:
          roomType == RoomType.inviteOnly ? false : room.postToAnnouncements,
    );
    _commit();
  }

  // ---------------- INVITES (DIRECT ACCESS BYPASSING PASSWORD) ----------------

  String? sendInvite({required String roomId, required String toUserId}) {
    final u = currentUser;
    final room = roomById(roomId);
    if (u == null || room == null) return 'Otaq tapılmadı.';
    if (room.memberIds.contains(toUserId)) {
      return 'İstifadəçi artıq bu otağın üzvüdür.';
    }
    final existing = _invites.any(
      (i) =>
          i.roomId == roomId &&
          i.toUserId == toUserId &&
          i.status == InviteStatus.pending,
    );
    if (existing) return 'Bu istifadəçiyə artıq dəvət göndərilib.';

    final invite = RoomInvite(
      id: 'inv_${_uuid.v4().substring(0, 8)}',
      roomId: roomId,
      fromUserId: u.id,
      toUserId: toUserId,
      createdAt: DateTime.now(),
    );
    _invites.insert(0, invite);

    _pushNotification(
      type: NotificationType.invite,
      recipientId: toUserId,
      title: 'Otağa dəvət: ${room.name}',
      body:
          '${u.fullName} sizi "${room.name}" (${room.roomType.label}) otağına dəvət edir. Qəbul etsəniz şifrəsiz birbaşa daxil olacaqsınız.',
      roomId: room.id,
      relatedId: invite.id,
    );
    _commit();
    return null;
  }

  /// Accepted invitations grant DIRECT ACCESS bypassing password
  /// (for both Şifrəli and Tam gizli rooms!).
  void respondToInvite(String inviteId, {required bool accept}) {
    final idx = _invites.indexWhere((i) => i.id == inviteId);
    if (idx < 0) return;
    final inv = _invites[idx];
    _invites[idx] = inv.copyWith(
      status: accept ? InviteStatus.accepted : InviteStatus.declined,
    );

    if (accept) {
      final rIdx = _rooms.indexWhere((r) => r.id == inv.roomId);
      if (rIdx >= 0) {
        final room = _rooms[rIdx];
        final newMembers = room.memberIds.contains(inv.toUserId)
            ? room.memberIds
            : [...room.memberIds, inv.toUserId];
        // Also lift room block if owner explicitly invited them
        final newBlocked =
            room.blockedUserIds.where((id) => id != inv.toUserId).toList();
        _rooms[rIdx] = room.copyWith(
          memberIds: newMembers,
          blockedUserIds: newBlocked,
        );
        final invitedUser = userById(inv.toUserId);
        _pushNotification(
          type: NotificationType.newAnnouncement,
          recipientId: room.ownerId,
          title: 'Dəvət qəbul edildi',
          body: '${invitedUser?.fullName ?? 'İstifadəçi'} "${room.name}" otağına qoşuldu.',
          roomId: room.id,
        );
      }
    }
    _commit();
  }

  // ---------------- ANNOUNCEMENTS & COMMENTS ----------------

  List<Announcement> announcementsForRoom(String roomId) {
    final list = _announcements.where((a) => a.roomId == roomId).toList();
    list.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  /// Dynamic "Baza Elanlar" feed for Home screen:
  /// Shows active announcements & newly created public/password rooms directly.
  List<Announcement> baseAnnouncements() {
    final uid = _currentUserId;
    final list = _announcements.where((a) {
      final r = roomById(a.roomId);
      if (r == null) return false;
      final isMember = uid != null && r.memberIds.contains(uid);
      if (r.roomType == RoomType.inviteOnly && !isMember) return false;
      return r.postToAnnouncements || isMember;
    }).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  void createAnnouncement({
    required String roomId,
    required String title,
    required String body,
    bool isMonthlySchedule = false,
    int? targetYear,
    int? targetMonth,
  }) {
    final u = currentUser;
    final room = roomById(roomId);
    if (u == null || room == null) return;

    final ann = Announcement(
      id: 'ann_${_uuid.v4().substring(0, 8)}',
      roomId: roomId,
      authorId: u.id,
      title: title.trim(),
      body: body.trim(),
      isMonthlySchedule: isMonthlySchedule,
      targetYear: targetYear,
      targetMonth: targetMonth,
      createdAt: DateTime.now(),
    );
    _announcements.insert(0, ann);

    // Notify all room members immediately
    for (final mid in room.memberIds) {
      if (mid == u.id) continue;
      _pushNotification(
        type: isMonthlySchedule
            ? NotificationType.monthlySchedule
            : NotificationType.newAnnouncement,
        recipientId: mid,
        title: isMonthlySchedule
            ? '${room.name} — yeni ayın növbə elanı'
            : '${room.name}: ${ann.title}',
        body: isMonthlySchedule
            ? '${AzDates.monthYear(targetYear ?? DateTime.now().year, targetMonth ?? DateTime.now().month)} üçün uyğunluq seçimlərinizi qeyd edin.'
            : ann.body,
        roomId: roomId,
        relatedId: ann.id,
      );
    }
    _commit();
  }

  void updateAnnouncement(String id, {required String title, required String body}) {
    final idx = _announcements.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    _announcements[idx] = _announcements[idx].copyWith(
      title: title.trim(),
      body: body.trim(),
      updatedAt: DateTime.now(),
    );
    _commit();
  }

  void deleteAnnouncement(String id) {
    _announcements.removeWhere((a) => a.id == id);
    _commit();
  }

  void togglePinAnnouncement(String id) {
    final idx = _announcements.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    _announcements[idx] =
        _announcements[idx].copyWith(isPinned: !_announcements[idx].isPinned);
    _commit();
  }

  void addComment(String announcementId, String body) {
    final u = currentUser;
    if (u == null || body.trim().isEmpty) return;
    final idx = _announcements.indexWhere((a) => a.id == announcementId);
    if (idx < 0) return;
    final ann = _announcements[idx];
    final comment = AnnouncementComment(
      id: 'c_${_uuid.v4().substring(0, 8)}',
      authorId: u.id,
      body: body.trim(),
      createdAt: DateTime.now(),
    );
    _announcements[idx] = ann.copyWith(comments: [...ann.comments, comment]);
    _commit();
  }

  // ---------------- AVAILABILITY & SPECIAL DAYS ----------------

  MemberAvailability availabilityFor(
    String roomId,
    String userId,
    int year,
    int month,
  ) {
    for (final a in _availabilities) {
      if (a.roomId == roomId &&
          a.userId == userId &&
          a.year == year &&
          a.month == month) {
        return a;
      }
    }
    return MemberAvailability(
      roomId: roomId,
      userId: userId,
      year: year,
      month: month,
      dayStatuses: {},
      maxShifts: 10,
    );
  }

  void setDayAvailability({
    required String roomId,
    required String userId,
    required int year,
    required int month,
    required int day,
    required bool canWork,
  }) {
    final idx = _availabilities.indexWhere(
      (a) =>
          a.roomId == roomId &&
          a.userId == userId &&
          a.year == year &&
          a.month == month,
    );
    if (idx >= 0) {
      final cur = _availabilities[idx];
      final map = Map<int, bool>.from(cur.dayStatuses)..[day] = canWork;
      _availabilities[idx] = cur.copyWith(dayStatuses: map);
    } else {
      _availabilities.add(
        MemberAvailability(
          roomId: roomId,
          userId: userId,
          year: year,
          month: month,
          dayStatuses: {day: canWork},
          maxShifts: 10,
        ),
      );
    }
    _commit();
  }

  void setMaxShifts({
    required String roomId,
    required String userId,
    required int year,
    required int month,
    required int maxShifts,
  }) {
    final idx = _availabilities.indexWhere(
      (a) =>
          a.roomId == roomId &&
          a.userId == userId &&
          a.year == year &&
          a.month == month,
    );
    if (idx >= 0) {
      _availabilities[idx] = _availabilities[idx].copyWith(maxShifts: maxShifts);
    } else {
      _availabilities.add(
        MemberAvailability(
          roomId: roomId,
          userId: userId,
          year: year,
          month: month,
          dayStatuses: {},
          maxShifts: maxShifts,
        ),
      );
    }
    _commit();
  }

  bool hasRespondedAvailability(String roomId, String userId, int year, int month) {
    return _availabilities.any(
      (a) =>
          a.roomId == roomId &&
          a.userId == userId &&
          a.year == year &&
          a.month == month &&
          a.dayStatuses.isNotEmpty,
    );
  }

  int remindNonRespondingMembers(String roomId, int year, int month) {
    final room = roomById(roomId);
    if (room == null) return 0;
    var count = 0;
    for (final mid in room.memberIds) {
      if (!hasRespondedAvailability(roomId, mid, year, month)) {
        _pushNotification(
          type: NotificationType.reminder,
          recipientId: mid,
          title: 'Xatırlatma: ${room.name}',
          body:
              '${AzDates.monthYear(year, month)} ayı üçün uyğunluq seçimlərinizi ("Çıxa bilirəm" / "Çıxa bilmirəm") hələ tamamlamamısınız.',
          roomId: roomId,
        );
        count++;
      }
    }
    if (count > 0) _commit();
    return count;
  }

  MonthlyScheduleConfig scheduleConfigFor(String roomId, int year, int month) {
    for (final c in _configs) {
      if (c.roomId == roomId && c.year == year && c.month == month) {
        return c;
      }
    }
    return MonthlyScheduleConfig(roomId: roomId, year: year, month: month);
  }

  void updateScheduleConfig(MonthlyScheduleConfig config) {
    final idx = _configs.indexWhere(
      (c) =>
          c.roomId == config.roomId &&
          c.year == config.year &&
          c.month == config.month,
    );
    if (idx >= 0) {
      _configs[idx] = config;
    } else {
      _configs.add(config);
    }
    _commit();
  }

  // ---------------- AUTOMATIC FAIR SCHEDULER & PUBLISHING ----------------

  List<ShiftAssignment> assignmentsForRoomMonth(
    String roomId,
    int year,
    int month,
  ) {
    final list = _assignments
        .where((a) => a.roomId == roomId && a.year == year && a.month == month)
        .toList();
    list.sort((a, b) => a.day.compareTo(b.day));
    return list;
  }

  ScheduleGenerationResult generateFairSchedule({
    required String roomId,
    required int year,
    required int month,
  }) {
    final room = roomById(roomId)!;
    final config = scheduleConfigFor(roomId, year, month);
    final res = FairScheduler.generate(
      room: room,
      config: config,
      availabilities: _availabilities,
      otherRoomAssignments: _assignments,
    );

    // Replace existing draft/month assignments with new fair draft
    _assignments.removeWhere(
      (a) => a.roomId == roomId && a.year == year && a.month == month,
    );
    _assignments.addAll(res.assignments);
    updateScheduleConfig(config.copyWith(isPublished: false));

    if (res.emptyDays.isNotEmpty) {
      _pushNotification(
        type: NotificationType.emptySlot,
        recipientId: room.ownerId,
        title: 'Boş günlər aşkarlandı (${room.name})',
        body:
            '${AzDates.monthYear(year, month)} qaralamasında ${res.emptyDays.length} gün boş qaldı: ${res.emptyDays.take(6).join(', ')}...',
        roomId: roomId,
      );
    }

    _commit();
    return res;
  }

  void manuallyAssignShift(String assignmentId, String? newUserId) {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) return;
    final current = _assignments[idx];
    _assignments[idx] = current.copyWith(
      userId: newUserId,
      clearUser: newUserId == null,
      markedAbsent: false,
    );
    if (current.isPublished && newUserId != null) {
      _detectAndNotifyConflict(newUserId, current.year, current.month, current.day);
    }
    _commit();
  }

  void volunteerForEmptyShift(String assignmentId) {
    final u = currentUser;
    if (u == null) return;
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) return;
    final a = _assignments[idx];
    if (a.userId != null) return;

    _assignments[idx] = a.copyWith(userId: u.id, markedAbsent: false);
    final room = roomById(a.roomId);
    if (room != null) {
      _pushNotification(
        type: NotificationType.monthlySchedule,
        recipientId: room.ownerId,
        title: 'Boş növbə dolduruldu',
        body:
            '${u.fullName} ${AzDates.fullNumeric(a.date)} tarixli ${room.name} boş növbəsini götürdü.',
        roomId: room.id,
      );
    }
    _detectAndNotifyConflict(u.id, a.year, a.month, a.day);
    _commit();
  }

  void publishRoomSchedule(String roomId, int year, int month) {
    final room = roomById(roomId);
    if (room == null) return;

    final emptyDays = <int>[];
    final touchedUsers = <String, Set<int>>{};

    for (var i = 0; i < _assignments.length; i++) {
      final a = _assignments[i];
      if (a.roomId == roomId && a.year == year && a.month == month) {
        _assignments[i] = a.copyWith(isPublished: true);
        if (a.userId == null) {
          emptyDays.add(a.day);
        } else {
          touchedUsers.putIfAbsent(a.userId!, () => <int>{}).add(a.day);
        }
      }
    }

    final cfg = scheduleConfigFor(roomId, year, month);
    updateScheduleConfig(
      cfg.copyWith(isPublished: true, publishedAt: DateTime.now()),
    );

    // Notify all members that schedule is published
    for (final mid in room.memberIds) {
      _pushNotification(
        type: NotificationType.monthlySchedule,
        recipientId: mid,
        title: '${room.name} — cədvəl dərc edildi',
        body:
            '${AzDates.monthYear(year, month)} növbə cədvəli təsdiqləndi və "Növbələrim" təqviminə əlavə olundu.',
        roomId: roomId,
      );
    }

    // Notify about empty slots so members can volunteer
    if (emptyDays.isNotEmpty) {
      final label = emptyDays.toSet().toList()..sort();
      for (final mid in room.memberIds) {
        _pushNotification(
          type: NotificationType.emptySlot,
          recipientId: mid,
          title: 'Boş növbə günləri var (${room.name})',
          body:
              '${AzDates.monthYear(year, month)} cədvəlində ${label.join(', ')} tarixləri boşdur. Könüllü qoşula bilərsiniz.',
          roomId: roomId,
        );
      }
    }

    // Real-time cross-room conflict checks
    touchedUsers.forEach((uid, days) {
      for (final d in days) {
        _detectAndNotifyConflict(uid, year, month, d);
      }
    });

    _commit();
  }

  // ---------------- UNIFIED 'NÖVBƏLƏRİM' & CONFLICT DETECTION ----------------

  List<ShiftAssignment> myShiftsForMonth(int year, int month, [String? userId]) {
    final uid = userId ?? _currentUserId;
    if (uid == null) return [];
    final myRoomIds = myRooms(uid).map((r) => r.id).toSet();
    final list = _assignments
        .where(
          (a) =>
              a.userId == uid &&
              a.isPublished &&
              a.year == year &&
              a.month == month &&
              myRoomIds.contains(a.roomId),
        )
        .toList();
    list.sort((a, b) => a.day.compareTo(b.day));
    return list;
  }

  /// Returns map of day -> list of conflicting shifts across different rooms.
  Map<int, List<ShiftAssignment>> conflictsForMonth(
    int year,
    int month, [
    String? userId,
  ]) {
    final shifts = myShiftsForMonth(year, month, userId);
    final byDay = <int, List<ShiftAssignment>>{};
    for (final s in shifts) {
      byDay.putIfAbsent(s.day, () => []).add(s);
    }
    byDay.removeWhere((_, list) {
      if (list.length < 2) return true;
      // Only conflict if across multiple rooms or overlapping
      final rooms = list.map((e) => e.roomId).toSet();
      return rooms.length < 2 && list.length < 2;
    });
    return byDay;
  }

  void _detectAndNotifyConflict(String userId, int year, int month, int day) {
    final sameDay = _assignments
        .where(
          (a) =>
              a.userId == userId &&
              a.isPublished &&
              a.year == year &&
              a.month == month &&
              a.day == day,
        )
        .toList();
    if (sameDay.length < 2) return;
    final roomNames = sameDay
        .map((a) => '${roomById(a.roomId)?.name ?? 'Otaq'} (${a.startTime}-${a.endTime})')
        .join(' və ');
    _pushNotification(
      type: NotificationType.conflict,
      recipientId: userId,
      title: 'Toqquşma aşkarlandı!',
      body:
          '${AzDates.fullNumeric(DateTime(year, month, day))} tarixində növbələriniz üst-üstə düşür: $roomNames.',
      roomId: sameDay.first.roomId,
    );
  }

  // ---------------- ABSENCE ALERTS & INTERACTIVE RESPONSES ----------------

  void reportAbsence(String assignmentId) {
    final u = currentUser;
    if (u == null) return;
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) return;
    final a = _assignments[idx];
    final room = roomById(a.roomId);
    if (room == null) return;

    _assignments[idx] = a.copyWith(markedAbsent: true, absentUserId: u.id);

    final others = room.memberIds.where((id) => id != u.id).toList();
    final alert = AbsenceAlert(
      id: 'abs_${_uuid.v4().substring(0, 8)}',
      roomId: room.id,
      assignmentId: assignmentId,
      year: a.year,
      month: a.month,
      day: a.day,
      absentUserId: u.id,
      comingUserIds: [],
      notComingUserIds: [u.id],
      userResponses: {},
      createdAt: DateTime.now(),
    );
    _absenceAlerts.insert(0, alert);

    final dateStr = AzDates.fullNumeric(a.date);

    // Detailed owner notification
    _pushNotification(
      type: NotificationType.absenceAlert,
      recipientId: room.ownerId,
      title: 'Otaq sahibi üçün: ${u.fullName} növbəyə gələ bilmir',
      body:
          '$dateStr tarixində ${room.name} (${room.hospitalName}) növbəsinə gələ bilməyəcək.',
      roomId: room.id,
      relatedId: alert.id,
    );

    // Interactive vacant offer notification to all other members
    for (final mid in others) {
      _pushNotification(
        type: NotificationType.vacantOffer,
        recipientId: mid,
        title:
            'Digər iştirakçılara: $dateStr tarixində ${room.name} (${room.hospitalName}) növbəsi boşaldı.',
        body: 'Doldurmaq istəyirsiniz?',
        roomId: room.id,
        relatedId: alert.id,
      );
    }
    _commit();
  }

  /// Responds to a vacant shift offer (`Hə, götürürəm` / `Götürə bilmərəm`).
  void respondToVacantOffer(String alertId, {required bool accept}) {
    final u = currentUser;
    if (u == null) return;
    final idx = _absenceAlerts.indexWhere((a) => a.id == alertId);
    if (idx < 0) return;
    final alert = _absenceAlerts[idx];
    final responses = Map<String, String>.from(alert.userResponses);
    responses[u.id] = accept ? 'accepted' : 'declined';

    final coming = List<String>.from(alert.comingUserIds);
    final notComing = List<String>.from(alert.notComingUserIds);
    coming.remove(u.id);
    notComing.remove(u.id);

    if (accept) {
      coming.add(u.id);
      // Reassign the shift to this volunteer and clear absence flag
      final sIdx = _assignments.indexWhere((s) => s.id == alert.assignmentId);
      if (sIdx >= 0) {
        final s = _assignments[sIdx];
        _assignments[sIdx] = s.copyWith(userId: u.id, markedAbsent: false);
        _detectAndNotifyConflict(u.id, s.year, s.month, s.day);
      }
      final room = roomById(alert.roomId);
      if (room != null) {
        _pushNotification(
          type: NotificationType.monthlySchedule,
          recipientId: room.ownerId,
          title: 'Növbə dolduruldu: ${u.fullName}',
          body:
              '${u.fullName} ${AzDates.fullNumeric(alert.date)} tarixli ${room.name} növbəsini qəbul etdi.',
          roomId: room.id,
        );
      }
    } else {
      notComing.add(u.id);
    }

    _absenceAlerts[idx] = alert.copyWith(
      comingUserIds: coming,
      notComingUserIds: notComing,
      userResponses: responses,
      filledByUserId: accept ? u.id : alert.filledByUserId,
    );
    _commit();
  }

  // ---------------- SWAP REQUESTS ----------------

  void createSwapRequest({
    required String assignmentId,
    String? toUserId,
    required String note,
  }) {
    final u = currentUser;
    if (u == null) return;
    final a = _assignments.firstWhere((e) => e.id == assignmentId);
    final room = roomById(a.roomId);
    if (room == null) return;

    final req = SwapRequest(
      id: 'sw_${_uuid.v4().substring(0, 8)}',
      roomId: room.id,
      assignmentId: assignmentId,
      fromUserId: u.id,
      toUserId: toUserId,
      note: note.trim(),
      createdAt: DateTime.now(),
    );
    _swaps.insert(0, req);

    _pushNotification(
      type: NotificationType.swapRequest,
      recipientId: room.ownerId,
      title: 'Dəyişdirmə sorğusu (${room.name})',
      body:
          '${u.fullName} ${AzDates.fullNumeric(a.date)} tarixli növbəni dəyişdirmək istəyir.',
      roomId: room.id,
      relatedId: req.id,
    );
    _commit();
  }

  void resolveSwapRequest(String swapId, {required bool approve}) {
    final idx = _swaps.indexWhere((s) => s.id == swapId);
    if (idx < 0) return;
    final req = _swaps[idx];
    _swaps[idx] =
        req.copyWith(status: approve ? SwapStatus.approved : SwapStatus.rejected);
    if (approve && req.toUserId != null) {
      final sIdx = _assignments.indexWhere((a) => a.id == req.assignmentId);
      if (sIdx >= 0) {
        final s = _assignments[sIdx];
        _assignments[sIdx] = s.copyWith(userId: req.toUserId, markedAbsent: false);
        _detectAndNotifyConflict(req.toUserId!, s.year, s.month, s.day);
      }
    }
    _pushNotification(
      type: NotificationType.swapRequest,
      recipientId: req.fromUserId,
      title: approve ? 'Dəyişdirmə təsdiqləndi' : 'Dəyişdirmə rədd edildi',
      body: roomById(req.roomId)?.name ?? '',
      roomId: req.roomId,
    );
    _commit();
  }

  // ---------------- NOTIFICATIONS ----------------

  List<AppNotification> notificationsForCurrentUser() {
    final uid = _currentUserId;
    if (uid == null) return [];
    final list = _notifications
        .where((n) => n.recipientId == uid && _notifPrefs.allows(n.type))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  int get unreadNotificationCount {
    return notificationsForCurrentUser().where((n) => !n.isRead).length;
  }

  void markNotificationRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx < 0) return;
    if (_notifications[idx].isRead) return;
    _notifications[idx] = _notifications[idx].copyWith(isRead: true);
    _commit();
  }

  void markAllNotificationsRead() {
    final uid = _currentUserId;
    if (uid == null) return;
    for (var i = 0; i < _notifications.length; i++) {
      if (_notifications[i].recipientId == uid) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
    _commit();
  }

  void _pushNotification({
    required NotificationType type,
    required String recipientId,
    required String title,
    required String body,
    String? roomId,
    String? relatedId,
  }) {
    _notifications.insert(
      0,
      AppNotification(
        id: 'n_${_uuid.v4().substring(0, 8)}',
        type: type,
        recipientId: recipientId,
        title: title,
        body: body,
        roomId: roomId,
        relatedId: relatedId,
        createdAt: DateTime.now(),
      ),
    );
  }

  // ---------------- ADMIN MODULE ----------------

  void adminUpdatePlatformRules(String rules) {
    if (!isCurrentAdmin) return;
    _platformRules = rules;
    _commit();
  }

  void adminToggleBlockUser(String userId) {
    if (!isCurrentAdmin) return;
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx < 0) return;
    if (_users[idx].isAdmin) return; // Cannot block Admin account
    _users[idx] = _users[idx].copyWith(isBlocked: !_users[idx].isBlocked);
    _commit();
  }

  /// Note: Admin invisible room entry triggers NO notifications and adds NO membership row.
  Room? adminInspectRoomInvisibly(String roomId) {
    if (!isCurrentAdmin) return null;
    return roomById(roomId);
  }
}
