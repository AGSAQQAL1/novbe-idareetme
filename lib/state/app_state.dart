import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/az_dates.dart';
import '../core/i18n.dart';
import '../models/models.dart';
import '../services/local_notification_service.dart';
import '../services/remote_api.dart';
import '../services/scheduler.dart';
import 'seed_data.dart';

class AppState extends ChangeNotifier with WidgetsBindingObserver {
  static const String _storageKey = 'novbe_app_state_v5';
  static const _uuid = Uuid();

  final RemoteApi _api = RemoteApi();
  Timer? _syncDebounce;

  bool _initialized = false;
  bool get initialized => _initialized;

  bool _isServerConnected = false;
  bool get isServerConnected => _isServerConnected;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  String? _sessionToken;
  String? get sessionToken => _sessionToken;

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  String _languageCode = 'az';
  String get languageCode => _languageCode;
  String tr(String key) {
    final ov = _uiTextOverrides[key];
    if (ov != null && ov.trim().isNotEmpty) return ov;
    return AppStrings.tr(_languageCode, key);
  }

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
  List<RoomJoinRequest> _joinRequests = [];
  List<SwapRequest> _swaps = [];
  List<DirectMessage> _directMessages = [];
  List<AppNotification> _notifications = [];
  List<ShiftReminderRecord> _shiftReminders = [];
  List<String> _departments = [];
  List<String> _roles = ['Həkim', 'Tibb bacısı', 'Porter', 'Sanitar', 'Digər'];
  List<MedicalAvatar> _avatarLibrary = [];
  List<RoomTabConfig> _roomTabsConfig =
      List<RoomTabConfig>.from(RoomTabConfig.defaults);
  Map<String, String> _uiTextOverrides = {};
  List<AuditLogEntry> _auditLogs = [];
  bool _isOffline = false;
  List<Map<String, dynamic>> _pendingSyncOps = [];

  List<RoomTabConfig> get roomTabsConfig {
    final copy = List<RoomTabConfig>.from(_roomTabsConfig)
      ..sort((a, b) => a.order.compareTo(b.order));
    return copy;
  }

  Map<String, String> get uiTextOverrides => Map.unmodifiable(_uiTextOverrides);
  List<AuditLogEntry> get auditLogs => List.unmodifiable(_auditLogs);
  bool get isOffline => _isOffline;
  int get pendingSyncCount => _pendingSyncOps.length;

  final Set<String> _knownNotifIds = {};
  final Set<String> _knownMsgIds = {};
  bool _baselineLoaded = false;

  String? _pendingGmailEmail;
  String? _pendingGmailCode;
  String? get pendingGmailEmail => _pendingGmailEmail;
  String? get pendingGmailCode => _pendingGmailCode;

  AppUser? get currentUser {
    if (_currentUserId == null) return null;
    return userById(_currentUserId!);
  }

  bool get isCurrentAdmin => currentUser?.isAdmin ?? false;
  bool get hasAnyAdminAccess => currentUser?.hasAnyAdminAccess ?? false;

  bool get canManageRooms =>
      isCurrentAdmin ||
      ((currentUser?.isSubAdmin ?? false) &&
          (currentUser?.subAdminPermissions.manageRooms ?? false));
  bool get canManageAnnouncements =>
      isCurrentAdmin ||
      ((currentUser?.isSubAdmin ?? false) &&
          (currentUser?.subAdminPermissions.manageAnnouncements ?? false));
  bool get canManageSchedules =>
      isCurrentAdmin ||
      ((currentUser?.isSubAdmin ?? false) &&
          (currentUser?.subAdminPermissions.manageSchedules ?? false));
  bool get canManageMembers =>
      isCurrentAdmin ||
      ((currentUser?.isSubAdmin ?? false) &&
          (currentUser?.subAdminPermissions.manageMembers ?? false));
  bool get canManageDepartments =>
      isCurrentAdmin ||
      ((currentUser?.isSubAdmin ?? false) &&
          (currentUser?.subAdminPermissions.manageDepartments ?? false));
  bool get canManageAvatars =>
      isCurrentAdmin ||
      ((currentUser?.isSubAdmin ?? false) &&
          (currentUser?.subAdminPermissions.manageAvatars ?? false));
  bool get canBlockUsers =>
      isCurrentAdmin ||
      ((currentUser?.isSubAdmin ?? false) &&
          (currentUser?.subAdminPermissions.blockUsers ?? false));

  int get onlineUsersCount => _users.where((u) => u.isOnline).length;

  List<AppUser> get allUsers => List.unmodifiable(_users);
  List<Room> get allRooms => List.unmodifiable(_rooms);
  List<Announcement> get allAnnouncements {
    final copy = List<Announcement>.from(_announcements)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return copy;
  }

  List<AbsenceAlert> get allAbsenceAlerts => List.unmodifiable(_absenceAlerts);
  List<RoomInvite> get allInvites => List.unmodifiable(_invites);
  List<RoomJoinRequest> get allJoinRequests => List.unmodifiable(_joinRequests);
  List<SwapRequest> get allSwaps => List.unmodifiable(_swaps);
  List<ShiftReminderRecord> get allShiftReminders =>
      List.unmodifiable(_shiftReminders);
  List<String> get departments => List.unmodifiable(_departments);
  List<String> get roles => List.unmodifiable(_roles);
  List<MedicalAvatar> get avatarLibrary => List.unmodifiable(_avatarLibrary);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _syncDebounce?.cancel();
    _api.disconnectSocket();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_sessionToken == null) return;
    if (state == AppLifecycleState.resumed) {
      _api.connectSocket();
      _api.sendPresence(true);
      refreshFromServer();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _api.sendPresence(false);
    }
  }

  Future<void> init() async {
    WidgetsBinding.instance.addObserver(this);
    _api.onConnectionChanged = (connected) {
      if (_isServerConnected != connected) {
        _isServerConnected = connected;
        notifyListeners();
      }
    };
    _api.onEvent = _handleRealtimeEvent;

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _loadFromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }

    if (_departments.isEmpty) _departments = List.from(defaultDepartments());
    if (_avatarLibrary.isEmpty) {
      _avatarLibrary = List.from(defaultMedicalAvatars());
    }

    _initialized = true;
    notifyListeners();
    await LocalNotificationService.instance.init();

    if (_sessionToken != null && _sessionToken!.isNotEmpty) {
      _api.setToken(_sessionToken);
      await refreshFromServer();
      _api.connectSocket();
    }
  }

  void _handleRealtimeEvent(Map<String, dynamic> event) {
    final type = event['type'] as String?;
    if (type == 'presence') {
      final uid = event['userId'] as String?;
      final online = event['isOnline'] as bool? ?? false;
      final lastSeen = event['lastSeen'] != null
          ? DateTime.tryParse(event['lastSeen'] as String)
          : DateTime.now();
      if (uid != null) {
        final idx = _users.indexWhere((u) => u.id == uid);
        if (idx >= 0) {
          _users[idx] = _users[idx].copyWith(
            isOnline: online,
            lastSeen: lastSeen,
          );
          notifyListeners();
        }
      }
    } else if (type == 'sync') {
      _scheduleRefresh();
    }
  }

  void _scheduleRefresh() {
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 220), () {
      refreshFromServer();
    });
  }

  Future<void> refreshFromServer() async {
    if (_sessionToken == null || _sessionToken!.isEmpty) return;
    _isSyncing = true;
    notifyListeners();

    await _flushPendingSyncQueue();
    final res = await _api.get('/api/bootstrap');
    _isSyncing = false;

    if (res.statusCode == 401 || res.statusCode == 403) {
      await logout();
      return;
    }

    if (res.ok) {
      _isOffline = false;
      _applyServerSnapshot(res.body, fromServer: true);
      await _persist();
    } else {
      _isOffline = true;
    }
    notifyListeners();
  }

  Future<void> _flushPendingSyncQueue() async {
    if (_pendingSyncOps.isEmpty ||
        _sessionToken == null ||
        _sessionToken!.isEmpty) {
      return;
    }
    final remaining = <Map<String, dynamic>>[];
    for (final op in List<Map<String, dynamic>>.from(_pendingSyncOps)) {
      final action = op['action'] as String? ?? '';
      final payload = (op['payload'] as Map?)?.cast<String, dynamic>() ?? {};
      final res = await _api.syncAction(action, payload);
      if (!res.ok) {
        remaining.add(op);
        break; // Stop flushing if still offline
      }
    }
    _pendingSyncOps = remaining;
    if (remaining.isEmpty) {
      _isOffline = false;
    }
    await _persist();
  }

  void _applyServerSnapshot(
    Map<String, dynamic> d, {
    bool fromServer = false,
  }) {
    _platformRules = d['platformRules'] as String? ?? '';
    if (d['departments'] is List) {
      _departments = List<String>.from(d['departments'] as List);
    }
    if (d['roles'] is List) {
      final parsedRoles = List<String>.from(d['roles'] as List)
          .where((e) => e.trim().isNotEmpty)
          .toList();
      if (parsedRoles.isNotEmpty) _roles = parsedRoles;
    }
    if (d['roomTabsConfig'] is List) {
      final parsedTabs = (d['roomTabsConfig'] as List)
          .whereType<Map>()
          .map((e) => RoomTabConfig.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (parsedTabs.isNotEmpty) {
        _roomTabsConfig = parsedTabs;
      }
    }
    if (d['uiTextOverrides'] is Map) {
      _uiTextOverrides = (d['uiTextOverrides'] as Map)
          .map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    if (d['auditLogs'] is List) {
      _auditLogs = (d['auditLogs'] as List)
          .whereType<Map>()
          .map((e) => AuditLogEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    if (!fromServer && d['pendingSyncOps'] is List) {
      _pendingSyncOps = (d['pendingSyncOps'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (d['avatarLibrary'] is List) {
      _avatarLibrary = (d['avatarLibrary'] as List)
          .map((e) => MedicalAvatar.fromJson(e as Map<String, dynamic>))
          .toList();
    }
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
    _joinRequests = (d['joinRequests'] as List? ?? [])
        .map((e) => RoomJoinRequest.fromJson(e as Map<String, dynamic>))
        .toList();
    _swaps = (d['swaps'] as List? ?? [])
        .map((e) => SwapRequest.fromJson(e as Map<String, dynamic>))
        .toList();
    _directMessages = (d['directMessages'] as List? ?? [])
        .map((e) => DirectMessage.fromJson(e as Map<String, dynamic>))
        .toList();
    _notifications = (d['notifications'] as List? ?? [])
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
    _shiftReminders = (d['shiftReminders'] as List? ?? [])
        .map((e) => ShiftReminderRecord.fromJson(e as Map<String, dynamic>))
        .toList();

    final uid = _currentUserId;
    if (fromServer && uid != null) {
      // Mark any newly received incoming messages as DELIVERED (double grey tick for sender)
      final hasUndelivered = _directMessages
          .any((m) => m.toUserId == uid && m.deliveredAt == null);
      if (hasUndelivered) {
        _api.post('/api/messages/delivered', {});
      }

      if (_baselineLoaded) {
        for (final n in _notifications) {
          if (n.recipientId == uid &&
              !n.isRead &&
              n.type != NotificationType.directMessage &&
              !_knownNotifIds.contains(n.id) &&
              _notifPrefs.allows(n.type)) {
            LocalNotificationService.instance.showAlert(
              id: n.id.hashCode,
              title: n.title,
              body: n.body,
              isReminder: n.type == NotificationType.shiftReminder ||
                  n.type == NotificationType.shiftReplacementOffer ||
                  n.type == NotificationType.shiftReminderOwnerAlert,
            );
          }
        }
        for (final m in _directMessages) {
          if (m.toUserId == uid &&
              !m.isRead &&
              !_knownMsgIds.contains(m.id) &&
              _notifPrefs.directMessages) {
            final sender = userById(m.fromUserId)?.fullName ?? 'İstifadəçi';
            LocalNotificationService.instance.showMessage(
              id: m.id.hashCode,
              senderName: sender,
              text: m.body,
            );
          }
        }
      }
      _knownNotifIds
        ..clear()
        ..addAll(_notifications.map((n) => n.id));
      _knownMsgIds
        ..clear()
        ..addAll(_directMessages.map((m) => m.id));
      _baselineLoaded = true;

      // Sync exact locked-screen OS alarms for all upcoming published shifts!
      LocalNotificationService.instance.syncScheduledShiftReminders(
        userId: uid,
        rooms: _rooms,
        assignments: _assignments,
        currentUser: userById(uid),
      );
    }
  }

  void _loadFromJson(Map<String, dynamic> d) {
    _themeMode = d['themeMode'] == 'dark' ? ThemeMode.dark : ThemeMode.light;
    _languageCode = d['languageCode'] as String? ?? 'az';
    _rememberMe = d['rememberMe'] as bool? ?? true;
    _sessionToken = _rememberMe ? d['sessionToken'] as String? : null;
    _currentUserId = _rememberMe ? d['currentUserId'] as String? : null;
    _notifPrefs = NotificationPrefs.fromJson(
      (d['notifPrefs'] as Map<String, dynamic>?) ?? {},
    );
    _applyServerSnapshot(d, fromServer: false);
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = {
        'themeMode': _themeMode == ThemeMode.dark ? 'dark' : 'light',
        'languageCode': _languageCode,
        'rememberMe': _rememberMe,
        'sessionToken': _rememberMe ? _sessionToken : null,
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
        'joinRequests': _joinRequests.map((e) => e.toJson()).toList(),
        'swaps': _swaps.map((e) => e.toJson()).toList(),
        'directMessages': _directMessages.map((e) => e.toJson()).toList(),
        'notifications': _notifications.map((e) => e.toJson()).toList(),
        'shiftReminders': _shiftReminders.map((e) => e.toJson()).toList(),
        'departments': _departments,
        'roles': _roles,
        'roomTabsConfig': _roomTabsConfig.map((e) => e.toJson()).toList(),
        'uiTextOverrides': _uiTextOverrides,
        'pendingSyncOps': _pendingSyncOps,
        'avatarLibrary': _avatarLibrary.map((e) => e.toJson()).toList(),
      };
      await prefs.setString(_storageKey, jsonEncode(data));
    } catch (_) {}
  }

  void _commit() {
    notifyListeners();
    _persist();
  }

  void _syncRemote(String action, Map<String, dynamic> payload) {
    if (_sessionToken == null || _sessionToken!.isEmpty) return;
    _api.syncAction(action, payload).then((res) {
      if (!res.ok) {
        _isOffline = true;
        _pendingSyncOps.add({'action': action, 'payload': payload});
        _persist();
        notifyListeners();
      } else if (_isOffline) {
        _isOffline = false;
        _flushPendingSyncQueue();
        notifyListeners();
      }
    });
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

  MedicalAvatar? avatarById(String? id) {
    if (id == null) return null;
    for (final a in _avatarLibrary) {
      if (a.id == id) return a;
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

  RoomJoinRequest? joinRequestById(String id) {
    for (final j in _joinRequests) {
      if (j.id == id) return j;
    }
    return null;
  }

  // ---------------- THEME, LANGUAGE & PREFS ----------------

  void toggleTheme(bool dark) {
    _themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    _commit();
  }

  void setLanguage(String code) {
    if (code != 'az' && code != 'en' && code != 'ru') return;
    _languageCode = code;
    _commit();
  }

  void updateNotifPrefs(NotificationPrefs prefs) {
    _notifPrefs = prefs;
    _commit();
  }

  // ---------------- CENTRAL SERVER AUTH ----------------

  Future<String?> loginAsync({
    required String identifier,
    required String password,
    required bool rememberMe,
  }) async {
    final res = await _api.post('/api/auth/login', {
      'identifier': identifier.trim(),
      'password': password,
    });
    if (!res.ok) return res.error ?? 'Giriş alınmadı.';

    _rememberMe = rememberMe;
    _sessionToken = res.body['token'] as String?;
    final userJson = res.body['user'] as Map<String, dynamic>?;
    if (_sessionToken == null || userJson == null) {
      return 'Server cavabı natamamdır.';
    }
    final user = AppUser.fromJson(userJson);
    _currentUserId = user.id;
    _api.setToken(_sessionToken);

    await refreshFromServer();
    _api.connectSocket();
    return null;
  }

  Future<String?> registerAsync({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
    required String confirmPassword,
    required String specialty,
    String facility = '',
    String department = '',
    String phone = '',
    String? avatarId,
  }) async {
    if (password != confirmPassword) return 'Parollar uyğun gəlmir.';
    final res = await _api.post('/api/auth/register', {
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'email': email.trim().toLowerCase(),
      'password': password,
      'specialty': specialty.trim(),
      'facility': facility.trim(),
      'department': department.trim(),
      'phone': phone.trim(),
      'avatarId': avatarId ?? 'av_doctor',
    });
    if (!res.ok) return res.error ?? 'Qeydiyyat alınmadı.';

    _rememberMe = true;
    _sessionToken = res.body['token'] as String?;
    final userJson = res.body['user'] as Map<String, dynamic>?;
    if (_sessionToken == null || userJson == null) {
      return 'Server cavabı natamamdır.';
    }
    final user = AppUser.fromJson(userJson);
    _currentUserId = user.id;
    _api.setToken(_sessionToken);

    await refreshFromServer();
    _api.connectSocket();
    return null;
  }

  Future<void> logout() async {
    if (_sessionToken != null) {
      await _api.post('/api/auth/logout', {});
    }
    _api.disconnectSocket();
    _api.setToken(null);
    _sessionToken = null;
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
    String? department,
    String? avatarId,
    bool clearAvatar = false,
    String? profileImageBase64,
    bool clearProfileImage = false,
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
      department: department?.trim(),
      avatarId: avatarId,
      clearAvatar: clearAvatar,
      profileImageBase64: profileImageBase64,
      clearProfileImage: clearProfileImage,
    );
    _commit();
    _api.patch('/api/me', {
      if (firstName != null) 'firstName': firstName.trim(),
      if (lastName != null) 'lastName': lastName.trim(),
      if (phone != null) 'phone': phone.trim(),
      if (specialty != null) 'specialty': specialty.trim(),
      if (facility != null) 'facility': facility.trim(),
      if (department != null) 'department': department.trim(),
      if (avatarId != null) 'avatarId': avatarId,
      if (clearProfileImage)
        'profileImageBase64': null
      else if (profileImageBase64 != null)
        'profileImageBase64': profileImageBase64,
    });
  }

  void setMessagePrivacy(MessagePrivacy privacy) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((e) => e.id == u.id);
    if (idx < 0) return;
    _users[idx] = u.copyWith(messagePrivacy: privacy);
    _commit();
    _api.patch('/api/me', {'messagePrivacy': privacy.name});
  }

  void togglePersonalBlock(String targetUserId) {
    final u = currentUser;
    if (u == null || targetUserId == u.id) return;
    final idx = _users.indexWhere((e) => e.id == u.id);
    if (idx < 0) return;
    final list = List<String>.from(u.blockedUserIds);
    list.contains(targetUserId) ? list.remove(targetUserId) : list.add(targetUserId);
    _users[idx] = u.copyWith(blockedUserIds: list);
    _commit();
    _api.patch('/api/me', {'blockedUserIds': list});
  }

  Future<String?> changePasswordAsync({
    required String oldPassword,
    required String newPassword,
  }) async {
    final res = await _api.post('/api/me/change-password', {
      'oldPassword': oldPassword,
      'newPassword': newPassword,
    });
    return res.ok ? null : (res.error ?? 'Şifrə yenilənmədi.');
  }

  // ---------------- GMAIL STEP-BY-STEP VERIFICATION ----------------

  String? startGmailVerification(String email) {
    final clean = email.trim().toLowerCase();
    if (clean.isEmpty || !clean.contains('@') || !clean.contains('.')) {
      return 'Düzgün Gmail ünvanı daxil edin (məs: ad@gmail.com).';
    }
    _pendingGmailEmail = clean;
    _pendingGmailCode =
        (100000 + DateTime.now().millisecondsSinceEpoch % 900000).toString();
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
    final email = _pendingGmailEmail!;
    final idx = _users.indexWhere((e) => e.id == u.id);
    if (idx >= 0) {
      _users[idx] = u.copyWith(email: email, emailVerified: true);
    }
    _pendingGmailEmail = null;
    _pendingGmailCode = null;
    _commit();
    _api.post('/api/me/verify-email', {'email': email});
    return null;
  }

  void clearGmailVerificationSession() {
    _pendingGmailEmail = null;
    _pendingGmailCode = null;
    notifyListeners();
  }

  // ---------------- GLOBAL USER & ROOM SEARCH ----------------

  /// Returns users visible in default "İstifadəçilər" listings:
  /// - Admins / Sub-Admins: ALL users (Admin authority preserved 100%).
  /// - Regular users: ONLY users who share a room with them OR exchanged messages with them.
  List<AppUser> visibleConnectedUsers() {
    final me = currentUser;
    final myId = _currentUserId;
    if (me == null || myId == null) return const [];
    if (hasAnyAdminAccess) {
      return _users.where((u) => u.id != myId).toList()
        ..sort((a, b) {
          if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
          return a.fullName.compareTo(b.fullName);
        });
    }
    final connectedIds = <String>{};
    for (final r in _rooms) {
      if (r.memberIds.contains(myId)) {
        connectedIds.addAll(r.memberIds);
      }
    }
    for (final m in _directMessages) {
      if (m.fromUserId == myId) connectedIds.add(m.toUserId);
      if (m.toUserId == myId) connectedIds.add(m.fromUserId);
    }
    connectedIds.remove(myId);
    return _users.where((u) {
      if (!connectedIds.contains(u.id)) return false;
      if (u.isBlocked) return false;
      if (u.blockedUserIds.contains(myId)) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
        return a.fullName.compareTo(b.fullName);
      });
  }

  /// Profile search: when query is empty, respects visibleConnectedUsers();
  /// when searching by name/username/specialty/department/facility, discovers matching registered profiles.
  List<AppUser> searchUsers(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return visibleConnectedUsers();
    final me = currentUser;
    return _users.where((u) {
      if (u.id == _currentUserId) return false;
      if (u.isBlocked && !isCurrentAdmin) return false;
      if (me != null && !isCurrentAdmin && u.blockedUserIds.contains(me.id)) {
        return false;
      }
      return u.fullName.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q) ||
          u.specialty.toLowerCase().contains(q) ||
          u.department.toLowerCase().contains(q) ||
          u.facility.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) {
        if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
        return a.fullName.compareTo(b.fullName);
      });
  }

  List<Room> searchRooms(String query) {
    final q = query.trim().toLowerCase();
    final uid = _currentUserId;
    return _rooms.where((r) {
      final isMember = uid != null && r.memberIds.contains(uid);
      if (r.roomType == RoomType.inviteOnly && !isMember) return false;
      if (q.isEmpty) return true;
      return r.name.toLowerCase().contains(q) ||
          r.hospitalName.toLowerCase().contains(q) ||
          r.category.toLowerCase().contains(q) ||
          r.cityDistrict.toLowerCase().contains(q);
    }).toList();
  }

  bool sharesRoomWith(String userA, String userB) {
    return _rooms.any(
      (r) => r.memberIds.contains(userA) && r.memberIds.contains(userB),
    );
  }

  // ---------------- DIRECT MESSAGING ----------------

  String? canMessageUser(String targetUserId) {
    final me = currentUser;
    final target = userById(targetUserId);
    if (me == null || target == null) return 'İstifadəçi tapılmadı.';
    if (me.id == target.id) return 'Özünüzə mesaj yaza bilməzsiniz.';
    if (me.blockedUserIds.contains(target.id)) {
      return 'Siz bu istifadəçini bloklamısınız.';
    }
    if (target.blockedUserIds.contains(me.id) || target.isBlocked) {
      return 'Bu istifadəçiyə mesaj göndərə bilməzsiniz.';
    }
    switch (target.messagePrivacy) {
      case MessagePrivacy.everyone:
        return null;
      case MessagePrivacy.sharedRoomsOnly:
        return sharesRoomWith(me.id, target.id)
            ? null
            : 'Bu istifadəçi yalnız birgə otaqlarda olduğu şəxslərdən mesaj qəbul edir.';
      case MessagePrivacy.nobody:
        return 'Bu istifadəçi hazırda heç kəsdən mesaj qəbul etmir.';
    }
  }

  Future<String?> sendDirectMessageAsync(
    String toUserId,
    String body, {
    String? replyToId,
    String? replyToAuthorName,
    String? replyToPreview,
  }) async {
    final err = canMessageUser(toUserId);
    if (err != null) return err;
    final res = await _api.post('/api/messages', {
      'toUserId': toUserId,
      'body': body.trim(),
      if (replyToId != null) 'replyToId': replyToId,
      if (replyToAuthorName != null) 'replyToAuthorName': replyToAuthorName,
      if (replyToPreview != null) 'replyToPreview': replyToPreview,
    });
    if (!res.ok) return res.error ?? 'Mesaj göndərilmədi.';
    final msgJson = res.body['message'] as Map<String, dynamic>?;
    if (msgJson != null) {
      _directMessages.add(DirectMessage.fromJson(msgJson));
      _commit();
    }
    return null;
  }

  List<DirectMessage> conversationWith(String otherUserId) {
    final uid = _currentUserId;
    if (uid == null) return [];
    final list = _directMessages
        .where(
          (m) =>
              (m.fromUserId == uid && m.toUserId == otherUserId) ||
              (m.fromUserId == otherUserId && m.toUserId == uid),
        )
        .toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  List<AppUser> conversationPartners() {
    final uid = _currentUserId;
    if (uid == null) return [];
    final partnerLast = <String, DateTime>{};
    for (final m in _directMessages) {
      final other = m.fromUserId == uid
          ? m.toUserId
          : (m.toUserId == uid ? m.fromUserId : null);
      if (other == null) continue;
      final prev = partnerLast[other];
      if (prev == null || m.createdAt.isAfter(prev)) {
        partnerLast[other] = m.createdAt;
      }
    }
    final ids = partnerLast.keys.toList()
      ..sort((a, b) => partnerLast[b]!.compareTo(partnerLast[a]!));
    return ids.map(userById).whereType<AppUser>().toList();
  }

  int get unreadMessagesCount {
    final uid = _currentUserId;
    if (uid == null) return 0;
    return _directMessages
        .where((m) => m.toUserId == uid && !m.isRead)
        .length;
  }

  void markConversationRead(String otherUserId) {
    final uid = _currentUserId;
    if (uid == null) return;
    var changed = false;
    final now = DateTime.now();
    for (var i = 0; i < _directMessages.length; i++) {
      final m = _directMessages[i];
      if (m.fromUserId == otherUserId && m.toUserId == uid && !m.isRead) {
        _directMessages[i] = m.copyWith(
          isRead: true,
          deliveredAt: m.deliveredAt ?? now,
          readAt: now,
        );
        changed = true;
      }
    }
    if (changed) {
      _commit();
      _api.post('/api/messages/read', {'otherUserId': otherUserId});
    }
  }

  // ---------------- ROOMS ----------------

  List<Room> myRooms([String? userId]) {
    final uid = userId ?? _currentUserId;
    if (uid == null) return [];
    return _rooms.where((r) => r.memberIds.contains(uid)).toList();
  }

  List<Room> joinableRoomsOfUser(String userId) {
    return _rooms
        .where((r) =>
            r.memberIds.contains(userId) && r.roomType != RoomType.inviteOnly)
        .toList();
  }

  List<Room> invitableRoomsByCurrentUser() {
    final uid = _currentUserId;
    if (uid == null) return [];
    return _rooms
        .where((r) => r.isOwnerOrModerator(uid) || canManageMembers)
        .toList();
  }

  Future<Room?> createRoomAsync({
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
    String? avatarId,
    String? roomImageBase64,
    int? colorValue,
  }) async {
    const palette = [
      0xFF2F80ED,
      0xFF0D9488,
      0xFF7C3AED,
      0xFFE53935,
      0xFFD97706,
      0xFF2F855A,
      0xFFD93850,
      0xFF1E3A70,
      0xFF0891B2,
      0xFF9333EA,
    ];
    final assignedColor =
        colorValue ?? palette[_rooms.length % palette.length];
    final res = await _api.post('/api/rooms', {
      'name': name.trim(),
      'shiftKind': shiftKind.name,
      'cityDistrict': cityDistrict.trim(),
      'hospitalName': hospitalName.trim(),
      'category': category.trim(),
      'rolePosition': rolePosition.trim(),
      'note': note.trim(),
      'roomType': roomType.name,
      'password': password,
      'postToAnnouncements': postToAnnouncements,
      'iconKey': iconKey,
      'avatarId': avatarId,
      'roomImageBase64': roomImageBase64,
      'colorValue': assignedColor,
    });
    if (!res.ok) return null;
    await refreshFromServer();
    final roomJson = res.body['room'] as Map<String, dynamic>?;
    return roomJson != null ? Room.fromJson(roomJson) : null;
  }

  void updateRoomDetails({
    required String roomId,
    String? name,
    String? hospitalName,
    String? cityDistrict,
    String? category,
    String? rolePosition,
    String? note,
    ShiftKind? shiftKind,
    String? avatarId,
    String? roomImageBase64,
    bool clearRoomImage = false,
    int? colorValue,
  }) {
    final idx = _rooms.indexWhere((r) => r.id == roomId);
    if (idx < 0) return;
    final r = _rooms[idx];
    final av = avatarById(avatarId);
    _rooms[idx] = r.copyWith(
      name: name?.trim(),
      hospitalName: hospitalName?.trim(),
      cityDistrict: cityDistrict?.trim(),
      category: category?.trim(),
      rolePosition: rolePosition?.trim(),
      note: note?.trim(),
      shiftKind: shiftKind,
      avatarId: avatarId,
      roomImageBase64: roomImageBase64,
      clearRoomImage: clearRoomImage,
      colorValue: colorValue,
      iconKey: av?.iconKey ?? r.iconKey,
    );
    _commit();
    _syncRemote('update_room', {
      'roomId': roomId,
      if (name != null) 'name': name.trim(),
      if (hospitalName != null) 'hospitalName': hospitalName.trim(),
      if (cityDistrict != null) 'cityDistrict': cityDistrict.trim(),
      if (category != null) 'category': category.trim(),
      if (rolePosition != null) 'rolePosition': rolePosition.trim(),
      if (note != null) 'note': note.trim(),
      if (shiftKind != null) 'shiftKind': shiftKind.name,
      if (avatarId != null) 'avatarId': avatarId,
      if (clearRoomImage)
        'roomImageBase64': null
      else if (roomImageBase64 != null)
        'roomImageBase64': roomImageBase64,
      if (colorValue != null) 'colorValue': colorValue,
      'iconKey': av?.iconKey ?? r.iconKey,
    });
  }

  Future<String?> leaveRoomAsync(String roomId) async {
    final res = await _api.post('/api/rooms/$roomId/leave', {});
    if (!res.ok) return res.error ?? 'Otaqdan çıxmaq alınmadı.';
    await refreshFromServer();
    return null;
  }

  void deleteRoom(String roomId) {
    _rooms.removeWhere((r) => r.id == roomId);
    _commit();
    _syncRemote('delete_room', {'roomId': roomId});
  }

  Future<String?> joinRoomAsync(String roomId, {String? password}) async {
    final res = await _api.post('/api/rooms/$roomId/join', {
      if (password != null) 'password': password,
    });
    if (!res.ok) return res.error ?? 'Otağa qoşulmaq alınmadı.';
    await refreshFromServer();
    return null;
  }

  // ---------------- JOIN REQUESTS ----------------

  String? sendJoinRequest(String roomId, {String note = ''}) {
    final u = currentUser;
    final room = roomById(roomId);
    if (u == null || room == null) return 'Otaq tapılmadı.';
    if (room.memberIds.contains(u.id)) return 'Artıq bu otağın üzvüsünüz.';
    final req = RoomJoinRequest(
      id: 'jr_${_uuid.v4().substring(0, 8)}',
      roomId: roomId,
      userId: u.id,
      note: note.trim(),
      createdAt: DateTime.now(),
    );
    _joinRequests.insert(0, req);
    _syncRemote('set_doc', {
      'collection': 'joinRequests',
      'id': req.id,
      'data': req.toJson(),
    });
    final approvers = {room.ownerId, ...room.moderatorIds};
    for (final aid in approvers) {
      _pushNotification(
        type: NotificationType.joinRequest,
        recipientId: aid,
        title: 'Giriş sorğusu: ${u.fullName}',
        body: '${u.fullName} "${room.name}" otağına qoşulmaq istəyir.',
        roomId: room.id,
        relatedId: req.id,
      );
    }
    _commit();
    return null;
  }

  List<RoomJoinRequest> pendingJoinRequestsForRoom(String roomId) =>
      _joinRequests
          .where((j) => j.roomId == roomId && j.status == InviteStatus.pending)
          .toList();

  void respondToJoinRequest(String requestId, {required bool approve}) {
    final idx = _joinRequests.indexWhere((j) => j.id == requestId);
    if (idx < 0) return;
    final req = _joinRequests[idx].copyWith(
      status: approve ? InviteStatus.accepted : InviteStatus.declined,
    );
    _joinRequests[idx] = req;
    _syncRemote('set_doc', {
      'collection': 'joinRequests',
      'id': req.id,
      'data': req.toJson(),
    });
    final room = roomById(req.roomId);
    if (approve && room != null && !room.memberIds.contains(req.userId)) {
      final newMembers = [...room.memberIds, req.userId];
      final newBlocked =
          room.blockedUserIds.where((id) => id != req.userId).toList();
      final rIdx = _rooms.indexWhere((r) => r.id == room.id);
      _rooms[rIdx] = room.copyWith(
        memberIds: newMembers,
        blockedUserIds: newBlocked,
      );
      _syncRemote('update_room', {
        'roomId': room.id,
        'memberIds': newMembers,
        'blockedUserIds': newBlocked,
      });
    }
    _pushNotification(
      type: NotificationType.joinRequest,
      recipientId: req.userId,
      title: approve ? 'Giriş sorğusu təsdiqləndi' : 'Giriş sorğusu rədd edildi',
      body: room?.name ?? '',
      roomId: req.roomId,
    );
    _commit();
  }

  void removeMemberFromRoom(
    String roomId,
    String targetUserId, {
    bool block = false,
  }) {
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx < 0) return;
    final room = _rooms[rIdx];
    if (targetUserId == room.ownerId) return;
    final m = room.memberIds.where((id) => id != targetUserId).toList();
    final mods = room.moderatorIds.where((id) => id != targetUserId).toList();
    final blk = block && !room.blockedUserIds.contains(targetUserId)
        ? [...room.blockedUserIds, targetUserId]
        : room.blockedUserIds;
    _rooms[rIdx] =
        room.copyWith(memberIds: m, moderatorIds: mods, blockedUserIds: blk);
    _syncRemote('update_room', {
      'roomId': roomId,
      'memberIds': m,
      'moderatorIds': mods,
      'blockedUserIds': blk,
    });
    _commit();
  }

  void toggleBlockUserInRoom(String roomId, String targetUserId) {
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx < 0) return;
    final room = _rooms[rIdx];
    final isBlocked = room.blockedUserIds.contains(targetUserId);
    final blk = isBlocked
        ? room.blockedUserIds.where((id) => id != targetUserId).toList()
        : [...room.blockedUserIds, targetUserId];
    final m = isBlocked
        ? room.memberIds
        : room.memberIds.where((id) => id != targetUserId).toList();
    _rooms[rIdx] = room.copyWith(blockedUserIds: blk, memberIds: m);
    _syncRemote('update_room', {
      'roomId': roomId,
      'memberIds': m,
      'blockedUserIds': blk,
    });
    _commit();
  }

  void toggleModeratorInRoom(String roomId, String targetUserId) {
    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx < 0) return;
    final room = _rooms[rIdx];
    if (targetUserId == room.ownerId) return;
    final mods = room.moderatorIds.contains(targetUserId)
        ? room.moderatorIds.where((id) => id != targetUserId).toList()
        : [...room.moderatorIds, targetUserId];
    _rooms[rIdx] = room.copyWith(moderatorIds: mods);
    _syncRemote('update_room', {'roomId': roomId, 'moderatorIds': mods});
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
    final post =
        roomType == RoomType.inviteOnly ? false : room.postToAnnouncements;
    _rooms[rIdx] = room.copyWith(roomType: roomType, postToAnnouncements: post);
    _syncRemote('update_room', {
      'roomId': roomId,
      'roomType': roomType.name,
      'postToAnnouncements': post,
      if (newPassword != null && newPassword.trim().isNotEmpty)
        'newPassword': newPassword.trim(),
    });
    _commit();
  }

  // ---------------- INVITES ----------------

  String? sendInvite({required String roomId, required String toUserId}) {
    final u = currentUser;
    final room = roomById(roomId);
    if (u == null || room == null) return 'Otaq tapılmadı.';
    if (room.memberIds.contains(toUserId)) {
      return 'İstifadəçi artıq bu otağın üzvüdür.';
    }
    final invite = RoomInvite(
      id: 'inv_${_uuid.v4().substring(0, 8)}',
      roomId: roomId,
      fromUserId: u.id,
      toUserId: toUserId,
      createdAt: DateTime.now(),
    );
    _invites.insert(0, invite);
    _syncRemote('set_doc', {
      'collection': 'invites',
      'id': invite.id,
      'data': invite.toJson(),
    });
    _pushNotification(
      type: NotificationType.invite,
      recipientId: toUserId,
      title: 'Otağa dəvət: ${room.name}',
      body:
          '${u.fullName} sizi "${room.name}" (${room.roomType.label}) otağına dəvət edir.',
      roomId: room.id,
      relatedId: invite.id,
    );
    _commit();
    return null;
  }

  void respondToInvite(String inviteId, {required bool accept}) {
    final idx = _invites.indexWhere((i) => i.id == inviteId);
    if (idx < 0) return;
    final inv = _invites[idx].copyWith(
      status: accept ? InviteStatus.accepted : InviteStatus.declined,
    );
    _invites[idx] = inv;

    if (accept) {
      final rIdx = _rooms.indexWhere((r) => r.id == inv.roomId);
      if (rIdx >= 0) {
        final room = _rooms[rIdx];
        final m = room.memberIds.contains(inv.toUserId)
            ? room.memberIds
            : [...room.memberIds, inv.toUserId];
        final blk =
            room.blockedUserIds.where((id) => id != inv.toUserId).toList();
        _rooms[rIdx] = room.copyWith(memberIds: m, blockedUserIds: blk);
      }
      // Atomic server-side invite acceptance so invited user stays permanently in room!
      _syncRemote('accept_invite', {'inviteId': inv.id});
      final u = currentUser;
      final room = roomById(inv.roomId);
      if (u != null && room != null) {
        _pushNotification(
          type: NotificationType.newAnnouncement,
          recipientId: room.ownerId,
          title: 'Dəvət qəbul edildi',
          body: '${u.fullName} "${room.name}" otağına qoşuldu.',
          roomId: room.id,
        );
      }
    } else {
      _syncRemote('set_doc', {
        'collection': 'invites',
        'id': inv.id,
        'data': inv.toJson(),
      });
    }
    _commit();
  }

  // ---------------- ANNOUNCEMENTS & COMMENTS ----------------

  List<Announcement> announcementsForRoom(String roomId) {
    final list = _announcements.where((a) {
      if (a.isExpired) return false;
      if (a.audienceMode == 'allRooms') return true;
      if (a.audienceMode == 'multiRoom') {
        return a.roomId == roomId || a.targetRoomIds.contains(roomId);
      }
      return a.roomId == roomId;
    }).toList();
    list.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  List<Announcement> baseAnnouncements() {
    final uid = _currentUserId;
    final list = _announcements.where((a) {
      if (a.isExpired) return false;
      if (a.audienceMode == 'publicEveryone' || a.audienceMode == 'allRooms') {
        return true;
      }
      if (a.audienceMode == 'multiRoom' && uid != null) {
        return a.authorId == uid ||
            a.targetRoomIds.any((rid) =>
                roomById(rid)?.memberIds.contains(uid) ?? false);
      }
      if (a.isStaffSearch && a.roomId.isEmpty) return true;
      final r = roomById(a.roomId);
      if (r == null) return a.isStaffSearch;
      final isMember = uid != null && r.memberIds.contains(uid);
      if (r.roomType == RoomType.inviteOnly && !isMember) return false;
      return a.isStaffSearch || r.postToAnnouncements || isMember;
    }).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  void createStaffSearchAnnouncement({
    String roomId = '',
    required String role,
    required ShiftKind shiftKind,
    required bool neededGenerally,
    required List<int> selectedDays,
    required int targetYear,
    required int targetMonth,
    required String note,
    int durationDays = 14,
  }) {
    final u = currentUser;
    if (u == null) return;
    final room = roomId.isNotEmpty ? roomById(roomId) : null;
    final now = DateTime.now();
    final daysClamped = durationDays.clamp(1, 31);
    final daysText = neededGenerally
        ? 'Ümumiyyətlə növbətçi lazımdır'
        : '${AzDates.monthYear(targetYear, targetMonth)}: ${(List<int>.from(selectedDays)..sort()).join(', ')}';
    final ann = Announcement(
      id: 'ann_${_uuid.v4().substring(0, 8)}',
      roomId: room?.id ?? '',
      authorId: u.id,
      title: 'Yeni işçi axtarıram: $role (${shiftKind.shortLabel})',
      body: note.trim().isEmpty ? daysText : '${note.trim()}\n$daysText',
      isStaffSearch: true,
      staffRole: role,
      staffShiftKind: shiftKind,
      staffNeededGenerally: neededGenerally,
      staffDays:
          neededGenerally ? const [] : (List<int>.from(selectedDays)..sort()),
      targetYear: targetYear,
      targetMonth: targetMonth,
      durationDays: daysClamped,
      isPermanent: false,
      expiresAt: now.add(Duration(days: daysClamped)),
      audienceMode: room != null ? 'singleRoom' : 'publicEveryone',
      createdAt: now,
    );
    _announcements.insert(0, ann);
    _syncRemote('set_doc', {
      'collection': 'announcements',
      'id': ann.id,
      'data': ann.toJson(),
    });
    final recipients = room != null
        ? room.memberIds
        : _users.map((usr) => usr.id).toList();
    for (final mid in recipients) {
      if (mid == u.id) continue;
      _pushNotification(
        type: NotificationType.newAnnouncement,
        recipientId: mid,
        title: room != null
            ? '${room.name} — İşçi axtarışı ($role)'
            : 'Yeni işçi axtarıram: $role',
        body: '${shiftKind.label} • $daysText',
        roomId: room?.id,
        relatedId: ann.id,
      );
    }
    _commit();
  }

  void createAnnouncement({
    required String roomId,
    required String title,
    required String body,
    bool isMonthlySchedule = false,
    int? targetYear,
    int? targetMonth,
    int? durationDays = 30,
    bool isPermanent = false,
    String audienceMode = 'singleRoom',
    List<String> targetRoomIds = const [],
  }) {
    final u = currentUser;
    if (u == null) return;
    final room = roomId.isNotEmpty ? roomById(roomId) : null;
    final now = DateTime.now();
    final clamped = (durationDays ?? 30).clamp(1, 31);
    final ann = Announcement(
      id: 'ann_${_uuid.v4().substring(0, 8)}',
      roomId: roomId,
      authorId: u.id,
      title: title.trim(),
      body: body.trim(),
      isMonthlySchedule: isMonthlySchedule,
      targetYear: targetYear,
      targetMonth: targetMonth,
      durationDays: isPermanent ? null : clamped,
      isPermanent: isPermanent,
      expiresAt: isPermanent ? null : now.add(Duration(days: clamped)),
      audienceMode: audienceMode,
      targetRoomIds: targetRoomIds,
      createdAt: now,
    );
    _announcements.insert(0, ann);
    _syncRemote('set_doc', {
      'collection': 'announcements',
      'id': ann.id,
      'data': ann.toJson(),
    });
    final Set<String> recipients = {};
    if (audienceMode == 'publicEveryone' || audienceMode == 'allRooms') {
      recipients.addAll(_users.map((usr) => usr.id));
    } else if (audienceMode == 'multiRoom') {
      for (final rid in targetRoomIds) {
        final rr = roomById(rid);
        if (rr != null) recipients.addAll(rr.memberIds);
      }
    } else if (room != null) {
      recipients.addAll(room.memberIds);
    }
    for (final mid in recipients) {
      if (mid == u.id) continue;
      _pushNotification(
        type: isMonthlySchedule
            ? NotificationType.monthlySchedule
            : NotificationType.newAnnouncement,
        recipientId: mid,
        title: isMonthlySchedule
            ? '${room?.name ?? 'Otaq'} — yeni ayın növbə elanı'
            : '${room?.name ?? 'Ümumi'}: ${ann.title}',
        body: isMonthlySchedule
            ? '${AzDates.monthYear(targetYear ?? now.year, targetMonth ?? now.month)} üçün uyğunluq seçimlərinizi qeyd edin.'
            : ann.body,
        roomId: room?.id,
        relatedId: ann.id,
      );
    }
    _commit();
  }

  /// Only the announcement author or Admin / Sub-Admin (with manageAnnouncements) can edit or delete.
  bool canEditOrDeleteAnnouncement(Announcement ann) {
    return ann.authorId == _currentUserId ||
        isCurrentAdmin ||
        canManageAnnouncements;
  }

  void updateAnnouncement(
    String id, {
    required String title,
    required String body,
    int? durationDays,
    bool? isPermanent,
    String? audienceMode,
    List<String>? targetRoomIds,
  }) {
    final idx = _announcements.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    final current = _announcements[idx];
    if (!canEditOrDeleteAnnouncement(current)) return;
    final nextPerm = isPermanent ?? current.isPermanent;
    final nextDur = nextPerm ? null : (durationDays ?? current.durationDays ?? 30).clamp(1, 31);
    final ann = current.copyWith(
      title: title.trim(),
      body: body.trim(),
      isPermanent: nextPerm,
      durationDays: nextDur,
      expiresAt: nextPerm ? null : current.createdAt.add(Duration(days: nextDur!)),
      clearExpiresAt: nextPerm,
      audienceMode: audienceMode,
      targetRoomIds: targetRoomIds,
      updatedAt: DateTime.now(),
    );
    _announcements[idx] = ann;
    _syncRemote('set_doc', {
      'collection': 'announcements',
      'id': ann.id,
      'data': ann.toJson(),
    });
    _commit();
  }

  void deleteAnnouncement(String id) {
    final idx = _announcements.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    if (!canEditOrDeleteAnnouncement(_announcements[idx])) return;
    _announcements.removeAt(idx);
    _syncRemote('delete_doc', {'collection': 'announcements', 'id': id});
    _commit();
  }

  void togglePinAnnouncement(String id) {
    final idx = _announcements.indexWhere((a) => a.id == id);
    if (idx < 0) return;
    final ann =
        _announcements[idx].copyWith(isPinned: !_announcements[idx].isPinned);
    _announcements[idx] = ann;
    _syncRemote('set_doc', {
      'collection': 'announcements',
      'id': ann.id,
      'data': ann.toJson(),
    });
    _commit();
  }

  void addComment(
    String announcementId,
    String body, {
    String? replyToId,
    String? replyToAuthorName,
    String? replyToPreview,
  }) {
    final u = currentUser;
    if (u == null || body.trim().isEmpty) return;
    final idx = _announcements.indexWhere((a) => a.id == announcementId);
    if (idx < 0) return;
    final ann = _announcements[idx].copyWith(
      comments: [
        ..._announcements[idx].comments,
        AnnouncementComment(
          id: 'c_${_uuid.v4().substring(0, 8)}',
          authorId: u.id,
          body: body.trim(),
          replyToId: replyToId,
          replyToAuthorName: replyToAuthorName,
          replyToPreview: replyToPreview,
          createdAt: DateTime.now(),
        ),
      ],
    );
    _announcements[idx] = ann;
    _syncRemote('set_doc', {
      'collection': 'announcements',
      'id': ann.id,
      'data': ann.toJson(),
    });
    _commit();
  }

  /// Toggles '+' read confirmation receipt for a text announcement.
  /// Authors do not need to acknowledge their own post.
  void toggleAcknowledgeAnnouncement(String announcementId) {
    final u = currentUser;
    if (u == null) return;
    final idx = _announcements.indexWhere((a) => a.id == announcementId);
    if (idx < 0) return;
    final current = _announcements[idx];
    if (current.authorId == u.id) return;
    final acks = List<String>.from(current.acknowledgedUserIds);
    if (acks.contains(u.id)) {
      acks.remove(u.id);
    } else {
      acks.add(u.id);
    }
    final updated = current.copyWith(acknowledgedUserIds: acks);
    _announcements[idx] = updated;
    _syncRemote('set_doc', {
      'collection': 'announcements',
      'id': updated.id,
      'data': updated.toJson(),
    });
    _commit();
  }

  // ---------------- AVAILABILITY & SCHEDULING ----------------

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
    final cfg = scheduleConfigFor(roomId, year, month);
    if (cfg.isPublished) return;
    final idx = _availabilities.indexWhere((a) =>
        a.roomId == roomId &&
        a.userId == userId &&
        a.year == year &&
        a.month == month);
    MemberAvailability updated;
    if (idx >= 0) {
      if (_availabilities[idx].isConfirmed) return;
      final map = Map<int, bool>.from(_availabilities[idx].dayStatuses)
        ..[day] = canWork;
      updated = _availabilities[idx].copyWith(dayStatuses: map);
      _availabilities[idx] = updated;
    } else {
      updated = MemberAvailability(
        roomId: roomId,
        userId: userId,
        year: year,
        month: month,
        dayStatuses: {day: canWork},
        maxShifts: 10,
      );
      _availabilities.add(updated);
    }
    _syncRemote('set_doc', {
      'collection': 'availabilities',
      'id': updated.key,
      'data': updated.toJson(),
    });
    _commit();
  }

  /// Instant 3-state tap cycle:
  /// empty (null) -> Green (true: Gəlirəm) -> Red (false: Gələ bilmirəm) -> empty (null)
  void cycleDayAvailability({
    required String roomId,
    required String userId,
    required int year,
    required int month,
    required int day,
  }) {
    final cfg = scheduleConfigFor(roomId, year, month);
    if (cfg.isPublished) return;
    final idx = _availabilities.indexWhere((a) =>
        a.roomId == roomId &&
        a.userId == userId &&
        a.year == year &&
        a.month == month);
    MemberAvailability updated;
    if (idx >= 0) {
      if (_availabilities[idx].isConfirmed) return;
      final map = Map<int, bool>.from(_availabilities[idx].dayStatuses);
      final current = map[day];
      if (current == null) {
        map[day] = true; // 1st tap: Green
      } else if (current == true) {
        map[day] = false; // 2nd tap: Red
      } else {
        map.remove(day); // 3rd tap: Empty
      }
      updated = _availabilities[idx].copyWith(dayStatuses: map);
      _availabilities[idx] = updated;
    } else {
      updated = MemberAvailability(
        roomId: roomId,
        userId: userId,
        year: year,
        month: month,
        dayStatuses: {day: true},
        maxShifts: 10,
      );
      _availabilities.add(updated);
    }
    notifyListeners();
    _persist();
    _syncRemote('set_doc', {
      'collection': 'availabilities',
      'id': updated.key,
      'data': updated.toJson(),
    });
  }

  void setMaxShifts({
    required String roomId,
    required String userId,
    required int year,
    required int month,
    required int maxShifts,
  }) {
    final cfg = scheduleConfigFor(roomId, year, month);
    if (cfg.isPublished) return;
    final idx = _availabilities.indexWhere((a) =>
        a.roomId == roomId &&
        a.userId == userId &&
        a.year == year &&
        a.month == month);
    MemberAvailability updated;
    if (idx >= 0) {
      if (_availabilities[idx].isConfirmed) return;
      updated = _availabilities[idx].copyWith(maxShifts: maxShifts);
      _availabilities[idx] = updated;
    } else {
      updated = MemberAvailability(
        roomId: roomId,
        userId: userId,
        year: year,
        month: month,
        dayStatuses: {},
        maxShifts: maxShifts,
      );
      _availabilities.add(updated);
    }
    _syncRemote('set_doc', {
      'collection': 'availabilities',
      'id': updated.key,
      'data': updated.toJson(),
    });
    _commit();
  }

  bool hasConfirmedAvailability(
    String roomId,
    String userId,
    int year,
    int month,
  ) =>
      _availabilities.any((a) =>
          a.roomId == roomId &&
          a.userId == userId &&
          a.year == year &&
          a.month == month &&
          a.isConfirmed);

  bool hasRespondedAvailability(
    String roomId,
    String userId,
    int year,
    int month,
  ) =>
      hasConfirmedAvailability(roomId, userId, year, month);

  int confirmedCountForRoom(String roomId, int year, int month) {
    final room = roomById(roomId);
    if (room == null) return 0;
    return room.memberIds
        .where((mid) => hasConfirmedAvailability(roomId, mid, year, month))
        .length;
  }

  void confirmAvailability(String roomId, int year, int month) {
    final u = currentUser;
    final room = roomById(roomId);
    if (u == null || room == null) return;
    final cfg = scheduleConfigFor(roomId, year, month);
    if (cfg.isPublished) return;

    final idx = _availabilities.indexWhere((a) =>
        a.roomId == roomId &&
        a.userId == u.id &&
        a.year == year &&
        a.month == month);
    MemberAvailability updated;
    final now = DateTime.now();
    if (idx >= 0) {
      updated = _availabilities[idx].copyWith(
        isConfirmed: true,
        confirmedAt: now,
      );
      _availabilities[idx] = updated;
    } else {
      updated = MemberAvailability(
        roomId: roomId,
        userId: u.id,
        year: year,
        month: month,
        dayStatuses: {},
        maxShifts: 10,
        isConfirmed: true,
        confirmedAt: now,
      );
      _availabilities.add(updated);
    }
    _syncRemote('set_doc', {
      'collection': 'availabilities',
      'id': updated.key,
      'data': updated.toJson(),
    });

    // Immediately populate this member's confirmed days into the room's working schedule ("Xüsusi bölmə")
    _syncConfirmedMemberDaysToDraft(roomId, year, month, u.id, updated.dayStatuses);

    _pushNotification(
      type: NotificationType.monthlySchedule,
      recipientId: room.ownerId,
      title: 'Uyğunluq təsdiqləndi (${room.name})',
      body: '${u.fullName} öz növbələrini təsdiqlədi və Xüsusi bölməyə əlavə olundu.',
      roomId: roomId,
    );

    final allConfirmed = room.memberIds.isNotEmpty &&
        room.memberIds
            .every((mid) => hasConfirmedAvailability(roomId, mid, year, month));
    if (allConfirmed) {
      _pushNotification(
        type: NotificationType.monthlySchedule,
        recipientId: room.ownerId,
        title: 'Bütün səsvermələr başa çatdı',
        body:
            '${room.name} (${AzDates.monthYear(year, month)}) üzrə bütün iştirakçılar təsdiqlədi. "Xüsusi bölmə"dən yoxlayıb dərc edə bilərsiniz.',
        roomId: roomId,
      );
    }
    _commit();
  }

  bool withdrawAvailabilityConfirmation(String roomId, int year, int month) {
    final u = currentUser;
    if (u == null) return false;
    final cfg = scheduleConfigFor(roomId, year, month);
    if (cfg.isPublished) return false;
    final idx = _availabilities.indexWhere((a) =>
        a.roomId == roomId &&
        a.userId == u.id &&
        a.year == year &&
        a.month == month);
    if (idx < 0) return false;
    final updated = _availabilities[idx].copyWith(
      isConfirmed: false,
      clearConfirmedAt: true,
    );
    _availabilities[idx] = updated;
    _syncRemote('set_doc', {
      'collection': 'availabilities',
      'id': updated.key,
      'data': updated.toJson(),
    });

    // Clear this user's unclaimed draft entries in Xüsusi bölmə so withdrawn days become free again
    final changedMonth = <ShiftAssignment>[];
    var touched = false;
    for (var i = 0; i < _assignments.length; i++) {
      final a = _assignments[i];
      if (a.roomId == roomId &&
          a.year == year &&
          a.month == month &&
          !a.isPublished) {
        if (a.userId == u.id) {
          final cleared = a.copyWith(clearUser: true, markedAbsent: false);
          _assignments[i] = cleared;
          changedMonth.add(cleared);
          touched = true;
        } else {
          changedMonth.add(a);
        }
      }
    }
    if (touched) {
      _syncRemote('replace_room_month_assignments', {
        'roomId': roomId,
        'year': year,
        'month': month,
        'assignments': changedMonth.map((e) => e.toJson()).toList(),
      });
    }
    _commit();
    return true;
  }

  ScheduleGenerationResult finalizeVotingAndBuildSchedule({
    required String roomId,
    required int year,
    required int month,
  }) {
    final room = roomById(roomId)!;
    final confirmedCount = confirmedCountForRoom(roomId, year, month);
    _pushNotification(
      type: NotificationType.monthlySchedule,
      recipientId: room.ownerId,
      title: 'Bütün səsvermələr başa çatdı',
      body:
          '${room.name} (${AzDates.monthYear(year, month)}) üzrə səsvermə yekunlaşdırıldı ($confirmedCount/${room.memberIds.length} təsdiqləyib).',
      roomId: roomId,
    );
    return generateFairSchedule(roomId: roomId, year: year, month: month);
  }

  int remindNonRespondingMembers(String roomId, int year, int month) {
    final room = roomById(roomId);
    if (room == null) return 0;
    var count = 0;
    for (final mid in room.memberIds) {
      if (!hasConfirmedAvailability(roomId, mid, year, month)) {
        _pushNotification(
          type: NotificationType.reminder,
          recipientId: mid,
          title: 'Xatırlatma: ${room.name}',
          body:
              '${AzDates.monthYear(year, month)} ayı üçün uyğunluq seçimlərinizi təsdiqləməmisiniz.',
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
      if (c.roomId == roomId && c.year == year && c.month == month) return c;
    }
    return MonthlyScheduleConfig(roomId: roomId, year: year, month: month);
  }

  void updateScheduleConfig(MonthlyScheduleConfig config) {
    final idx = _configs.indexWhere((c) =>
        c.roomId == config.roomId &&
        c.year == config.year &&
        c.month == config.month);
    if (idx >= 0) {
      _configs[idx] = config;
    } else {
      _configs.add(config);
    }
    _syncRemote('set_doc', {
      'collection': 'configs',
      'id': config.key,
      'data': config.toJson(),
    });
    _commit();
  }

  Map<String, int> historicalSpecialDaysForRoom(
    String roomId,
    int excludeYear,
    int excludeMonth,
  ) {
    final map = <String, int>{};
    for (final a in _assignments) {
      if (a.roomId != roomId || !a.isSpecialDay || a.userId == null) continue;
      if (a.year == excludeYear && a.month == excludeMonth) continue;
      map[a.userId!] = (map[a.userId!] ?? 0) + 1;
    }
    return map;
  }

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
    final confirmedOnly =
        _availabilities.where((a) => a.isConfirmed).toList();
    final res = FairScheduler.generate(
      room: room,
      config: config,
      availabilities: confirmedOnly,
      allExistingAssignments: _assignments,
    );
    _assignments.removeWhere(
      (a) => a.roomId == roomId && a.year == year && a.month == month,
    );
    _assignments.addAll(res.assignments);
    _syncRemote('replace_room_month_assignments', {
      'roomId': roomId,
      'year': year,
      'month': month,
      'assignments': res.assignments.map((e) => e.toJson()).toList(),
    });
    updateScheduleConfig(config.copyWith(isPublished: false));
    _commit();
    return res;
  }

  void deleteScheduleForMonth(String roomId, int year, int month) {
    _assignments.removeWhere(
      (a) => a.roomId == roomId && a.year == year && a.month == month,
    );
    _syncRemote('replace_room_month_assignments', {
      'roomId': roomId,
      'year': year,
      'month': month,
      'assignments': [],
    });
    updateScheduleConfig(
      scheduleConfigFor(roomId, year, month).copyWith(isPublished: false),
    );
    _commit();
  }

  void toggleSpecialDayOnAssignment(String assignmentId) {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) return;
    final a = _assignments[idx];
    final nextVal = !a.isSpecialDay;
    final updated = a.copyWith(isSpecialDay: nextVal);
    _assignments[idx] = updated;
    _syncRemote('set_doc', {
      'collection': 'assignments',
      'id': updated.id,
      'data': updated.toJson(),
    });
    final cfg = scheduleConfigFor(a.roomId, a.year, a.month);
    final list = List<int>.from(cfg.specialDays);
    if (nextVal && !list.contains(a.day)) list.add(a.day);
    if (!nextVal) list.remove(a.day);
    updateScheduleConfig(
      cfg.copyWith(noSpecialDays: list.isEmpty, specialDays: list),
    );
  }

  void manuallyAssignShift(String assignmentId, String? newUserId) {
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) return;
    final current = _assignments[idx];
    final oldUserId = current.userId;
    if (oldUserId == newUserId) return;
    final room = roomById(current.roomId);
    final dateStr = AzDates.fullNumeric(current.date);

    final updated = current.copyWith(
      userId: newUserId,
      clearUser: newUserId == null,
      markedAbsent: false,
    );
    _assignments[idx] = updated;
    _syncRemote('set_doc', {
      'collection': 'assignments',
      'id': updated.id,
      'data': updated.toJson(),
    });

    if (oldUserId != null) {
      _pushNotification(
        type: NotificationType.scheduleChange,
        recipientId: oldUserId,
        title: 'Növbədən çıxarıldınız (${room?.name ?? ''})',
        body: 'Sənin $dateStr tarixindəki növbən ləğv edildi / çıxarıldın.',
        roomId: current.roomId,
      );
    }
    if (newUserId != null) {
      _pushNotification(
        type: NotificationType.scheduleChange,
        recipientId: newUserId,
        title: 'Yeni növbəyə yazıldınız (${room?.name ?? ''})',
        body: 'Sən $dateStr tarixində növbəyə yazıldın.',
        roomId: current.roomId,
      );
      if (current.isPublished) {
        _detectAndNotifyConflict(
          newUserId,
          current.year,
          current.month,
          current.day,
        );
      }
    }
    _commit();
  }

  void swapTwoAssignments(String assignmentIdA, String assignmentIdB) {
    final idxA = _assignments.indexWhere((a) => a.id == assignmentIdA);
    final idxB = _assignments.indexWhere((a) => a.id == assignmentIdB);
    if (idxA < 0 || idxB < 0 || idxA == idxB) return;
    final a = _assignments[idxA];
    final b = _assignments[idxB];
    final userA = a.userId;
    final userB = b.userId;
    final dateA = AzDates.fullNumeric(a.date);
    final dateB = AzDates.fullNumeric(b.date);
    final roomName = roomById(a.roomId)?.name ?? '';

    final upA = a.copyWith(
        userId: userB, clearUser: userB == null, markedAbsent: false);
    final upB = b.copyWith(
        userId: userA, clearUser: userA == null, markedAbsent: false);
    _assignments[idxA] = upA;
    _assignments[idxB] = upB;
    _syncRemote('set_doc',
        {'collection': 'assignments', 'id': upA.id, 'data': upA.toJson()});
    _syncRemote('set_doc',
        {'collection': 'assignments', 'id': upB.id, 'data': upB.toJson()});

    if (userA != null) {
      _pushNotification(
        type: NotificationType.scheduleChange,
        recipientId: userA,
        title: 'Növbə tarixi dəyişdirildi ($roomName)',
        body:
            'Sənin $dateA tarixindəki növbən $dateB tarixi ilə dəyişdirildi.',
        roomId: a.roomId,
      );
    }
    if (userB != null) {
      _pushNotification(
        type: NotificationType.scheduleChange,
        recipientId: userB,
        title: 'Növbə tarixi dəyişdirildi ($roomName)',
        body:
            'Sənin $dateB tarixindəki növbən $dateA tarixi ilə dəyişdirildi.',
        roomId: b.roomId,
      );
    }
    _commit();
  }

  void volunteerForEmptyShift(String assignmentId) {
    final u = currentUser;
    if (u == null) return;
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0 || _assignments[idx].userId != null) return;
    final updated = _assignments[idx].copyWith(userId: u.id, markedAbsent: false);
    _assignments[idx] = updated;
    _syncRemote('set_doc', {
      'collection': 'assignments',
      'id': updated.id,
      'data': updated.toJson(),
    });
    _detectAndNotifyConflict(u.id, updated.year, updated.month, updated.day);
    _commit();
  }

  List<String> _shiftTimesForDay(
    Room room,
    int year,
    int month,
    int day,
    bool isSpecial,
  ) {
    final hrs = room.shiftHoursConfig;
    if (hrs != null) {
      if (isSpecial) {
        final dateIso =
            '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
        for (final sp in hrs.specialEntries) {
          if (sp.dateIso == dateIso) return [sp.startTime, sp.endTime];
        }
      }
      final wd = DateTime(year, month, day).weekday;
      if (wd == DateTime.saturday) return [hrs.saturdayStart, hrs.saturdayEnd];
      if (wd == DateTime.sunday) return [hrs.sundayStart, hrs.sundayEnd];
      return [hrs.weekdayStart, hrs.weekdayEnd];
    }
    return [room.shiftKind.defaultStart, room.shiftKind.defaultEnd];
  }

  /// Ensures all days 1..daysInMonth exist in _assignments for (roomId, year, month)
  /// without overwriting any existing assignments.
  List<ShiftAssignment> ensureMonthAssignmentsExist(
    String roomId,
    int year,
    int month, {
    bool persistIfCreated = false,
  }) {
    final room = roomById(roomId);
    if (room == null) return [];
    final cfg = scheduleConfigFor(roomId, year, month);
    final daysCount = AzDates.daysInMonth(year, month);
    final existingByDay = <int, ShiftAssignment>{};
    for (final a in _assignments) {
      if (a.roomId == roomId && a.year == year && a.month == month) {
        existingByDay[a.day] = a;
      }
    }
    var created = false;
    final seedFromConfirmed = existingByDay.isEmpty && !cfg.isPublished;
    final full = <ShiftAssignment>[];
    for (var day = 1; day <= daysCount; day++) {
      final ex = existingByDay[day];
      if (ex != null) {
        full.add(ex);
        continue;
      }
      final wd = DateTime(year, month, day).weekday;
      final isWeekend = wd == DateTime.saturday || wd == DateTime.sunday;
      final isSpecial = cfg.specialDays.contains(day);
      final times = _shiftTimesForDay(room, year, month, day, isSpecial);
      final seededUserId = seedFromConfirmed
          ? confirmedClaimerForDay(roomId, year, month, day)
          : null;
      final slot = ShiftAssignment(
        id: 'sa_${roomId}_${year}_${month}_$day',
        roomId: roomId,
        year: year,
        month: month,
        day: day,
        userId: seededUserId,
        shiftKind: room.shiftKind,
        startTime: times[0],
        endTime: times[1],
        isSpecialDay: isSpecial,
        isWeekend: isWeekend,
        isPublished: cfg.isPublished,
      );
      _assignments.add(slot);
      full.add(slot);
      created = true;
    }
    full.sort((a, b) => a.day.compareTo(b.day));
    if (created && persistIfCreated) {
      _syncRemote('replace_room_month_assignments', {
        'roomId': roomId,
        'year': year,
        'month': month,
        'assignments': full.map((e) => e.toJson()).toList(),
      });
    }
    return full;
  }

  /// Automatically copies a member's confirmed days into the room's working schedule ("Xüsusi bölmə").
  void _syncConfirmedMemberDaysToDraft(
    String roomId,
    int year,
    int month,
    String userId,
    Map<int, bool> dayStatuses,
  ) {
    final cfg = scheduleConfigFor(roomId, year, month);
    if (cfg.isPublished) return;
    ensureMonthAssignmentsExist(roomId, year, month);
    final updatedMonth = <ShiftAssignment>[];
    for (var i = 0; i < _assignments.length; i++) {
      final a = _assignments[i];
      if (a.roomId != roomId || a.year != year || a.month != month) continue;
      if (dayStatuses[a.day] == true && a.userId == null) {
        final filled = a.copyWith(userId: userId, markedAbsent: false);
        _assignments[i] = filled;
        updatedMonth.add(filled);
      } else {
        updatedMonth.add(a);
      }
    }
    updatedMonth.sort((a, b) => a.day.compareTo(b.day));
    _syncRemote('replace_room_month_assignments', {
      'roomId': roomId,
      'year': year,
      'month': month,
      'assignments': updatedMonth.map((e) => e.toJson()).toList(),
    });
  }

  /// Assigns, reassigns, or clears a specific day in a room's month (works both before and after publishing).
  void manuallyAssignDay({
    required String roomId,
    required int year,
    required int month,
    required int day,
    required String? newUserId,
  }) {
    final full = ensureMonthAssignmentsExist(
      roomId,
      year,
      month,
      persistIfCreated: true,
    );
    final target = full.firstWhere((a) => a.day == day);
    manuallyAssignShift(target.id, newUserId);
  }

  /// Swaps the assignees of two days in a room's month (works both before and after publishing).
  void swapRoomDays({
    required String roomId,
    required int year,
    required int month,
    required int dayA,
    required int dayB,
  }) {
    if (dayA == dayB) return;
    final full = ensureMonthAssignmentsExist(
      roomId,
      year,
      month,
      persistIfCreated: true,
    );
    final a = full.firstWhere((x) => x.day == dayA);
    final b = full.firstWhere((x) => x.day == dayB);
    swapTwoAssignments(a.id, b.id);
  }

  /// Toggles special-day marker on a day in a room's month (creates slot if missing).
  void toggleSpecialDayForDate({
    required String roomId,
    required int year,
    required int month,
    required int day,
  }) {
    final full = ensureMonthAssignmentsExist(
      roomId,
      year,
      month,
      persistIfCreated: true,
    );
    final target = full.firstWhere((a) => a.day == day);
    toggleSpecialDayOnAssignment(target.id);
  }

  void publishRoomSchedule(String roomId, int year, int month) {
    final room = roomById(roomId);
    if (room == null) return;
    ensureMonthAssignmentsExist(roomId, year, month);
    final updatedMonth = <ShiftAssignment>[];
    for (var i = 0; i < _assignments.length; i++) {
      final a = _assignments[i];
      if (a.roomId == roomId && a.year == year && a.month == month) {
        final pub = a.copyWith(isPublished: true);
        _assignments[i] = pub;
        updatedMonth.add(pub);
      }
    }
    updatedMonth.sort((a, b) => a.day.compareTo(b.day));
    _syncRemote('replace_room_month_assignments', {
      'roomId': roomId,
      'year': year,
      'month': month,
      'assignments': updatedMonth.map((e) => e.toJson()).toList(),
    });
    updateScheduleConfig(scheduleConfigFor(roomId, year, month)
        .copyWith(isPublished: true, publishedAt: DateTime.now()));
    for (final mid in room.memberIds) {
      _pushNotification(
        type: NotificationType.monthlySchedule,
        recipientId: mid,
        title: '${room.name} — cədvəl dərc edildi',
        body: '${AzDates.monthYear(year, month)} növbə cədvəli təsdiqləndi.',
        roomId: roomId,
      );
    }
    _commit();
  }

  List<ShiftAssignment> myShiftsForMonth(int year, int month, [String? userId]) {
    final uid = userId ?? _currentUserId;
    if (uid == null) return [];
    final myRoomIds = myRooms(uid).map((r) => r.id).toSet();
    final list = _assignments
        .where((a) =>
            a.userId == uid &&
            a.isPublished &&
            a.year == year &&
            a.month == month &&
            myRoomIds.contains(a.roomId))
        .toList();
    list.sort((a, b) => a.day.compareTo(b.day));
    return list;
  }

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
    byDay.removeWhere((_, list) => list.length < 2);
    return byDay;
  }

  void _detectAndNotifyConflict(String userId, int year, int month, int day) {
    final sameDay = _assignments
        .where((a) =>
            a.userId == userId &&
            a.isPublished &&
            a.year == year &&
            a.month == month &&
            a.day == day)
        .toList();
    if (sameDay.length < 2) return;
    final roomNames = sameDay
        .map((a) =>
            '${roomById(a.roomId)?.name ?? 'Otaq'} (${a.startTime}-${a.endTime})')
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

  // ---------------- ABSENCE ALERTS & SWAPS ----------------

  void reportAbsence(String assignmentId) {
    final u = currentUser;
    if (u == null) return;
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) return;
    final a = _assignments[idx].copyWith(markedAbsent: true, absentUserId: u.id);
    _assignments[idx] = a;
    _syncRemote('set_doc',
        {'collection': 'assignments', 'id': a.id, 'data': a.toJson()});
    final room = roomById(a.roomId);
    if (room == null) return;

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
    _syncRemote('set_doc', {
      'collection': 'absenceAlerts',
      'id': alert.id,
      'data': alert.toJson(),
    });

    final dateStr = AzDates.fullNumeric(a.date);
    _pushNotification(
      type: NotificationType.absenceAlert,
      recipientId: room.ownerId,
      title: 'Otaq sahibi üçün: ${u.fullName} növbəyə gələ bilmir',
      body: '$dateStr tarixində ${room.name} (${room.hospitalName}) növbəsinə gələ bilməyəcək.',
      roomId: room.id,
      relatedId: alert.id,
    );
    for (final mid in room.memberIds) {
      if (mid == u.id) continue;
      _pushNotification(
        type: NotificationType.vacantOffer,
        recipientId: mid,
        title:
            'Digər iştirakçılara: $dateStr tarixində ${room.name} növbəsi boşaldı.',
        body: 'Doldurmaq istəyirsiniz?',
        roomId: room.id,
        relatedId: alert.id,
      );
    }
    _commit();
  }

  void respondToVacantOffer(String alertId, {required bool accept}) {
    final u = currentUser;
    if (u == null) return;
    final idx = _absenceAlerts.indexWhere((a) => a.id == alertId);
    if (idx < 0) return;
    final alert = _absenceAlerts[idx];
    final responses = Map<String, String>.from(alert.userResponses)
      ..[u.id] = accept ? 'accepted' : 'declined';
    final coming = List<String>.from(alert.comingUserIds)..remove(u.id);
    final notComing = List<String>.from(alert.notComingUserIds)..remove(u.id);
    if (accept) {
      coming.add(u.id);
      final sIdx = _assignments.indexWhere((s) => s.id == alert.assignmentId);
      if (sIdx >= 0) {
        final s =
            _assignments[sIdx].copyWith(userId: u.id, markedAbsent: false);
        _assignments[sIdx] = s;
        _syncRemote('set_doc',
            {'collection': 'assignments', 'id': s.id, 'data': s.toJson()});
      }
    } else {
      notComing.add(u.id);
    }
    final upAlert = alert.copyWith(
      comingUserIds: coming,
      notComingUserIds: notComing,
      userResponses: responses,
      filledByUserId: accept ? u.id : alert.filledByUserId,
    );
    _absenceAlerts[idx] = upAlert;
    _syncRemote('set_doc', {
      'collection': 'absenceAlerts',
      'id': upAlert.id,
      'data': upAlert.toJson(),
    });
    _commit();
  }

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
    _syncRemote('set_doc',
        {'collection': 'swaps', 'id': req.id, 'data': req.toJson()});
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
    final req = _swaps[idx].copyWith(
      status: approve ? SwapStatus.approved : SwapStatus.rejected,
    );
    _swaps[idx] = req;
    _syncRemote('set_doc',
        {'collection': 'swaps', 'id': req.id, 'data': req.toJson()});
    if (approve && req.toUserId != null) {
      final sIdx = _assignments.indexWhere((a) => a.id == req.assignmentId);
      if (sIdx >= 0) {
        final s = _assignments[sIdx]
            .copyWith(userId: req.toUserId, markedAbsent: false);
        _assignments[sIdx] = s;
        _syncRemote('set_doc',
            {'collection': 'assignments', 'id': s.id, 'data': s.toJson()});
      }
    }
    _commit();
  }

  // ---------------- NOTIFICATIONS ----------------

  List<AppNotification> notificationsForCurrentUser() {
    final uid = _currentUserId;
    if (uid == null) return [];
    final list = _notifications
        .where((n) =>
            n.recipientId == uid &&
            n.type != NotificationType.directMessage &&
            _notifPrefs.allows(n.type))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  int get unreadNotificationCount =>
      notificationsForCurrentUser().where((n) => !n.isRead).length;

  void markNotificationRead(String id) {
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx < 0 || _notifications[idx].isRead) return;
    final n = _notifications[idx].copyWith(isRead: true);
    _notifications[idx] = n;
    _syncRemote('set_doc',
        {'collection': 'notifications', 'id': n.id, 'data': n.toJson()});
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
    _syncRemote('mark_all_notifs_read', {});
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
    final n = AppNotification(
      id: 'n_${_uuid.v4().substring(0, 8)}',
      type: type,
      recipientId: recipientId,
      title: title,
      body: body,
      roomId: roomId,
      relatedId: relatedId,
      createdAt: DateTime.now(),
    );
    _notifications.insert(0, n);
    _syncRemote('set_doc',
        {'collection': 'notifications', 'id': n.id, 'data': n.toJson()});
  }

  // ---------------- HEAD ADMIN & ASSISTANT ADMIN ----------------

  void adminUpdatePlatformRules(String rules) {
    if (!isCurrentAdmin) return;
    _platformRules = rules;
    _syncRemote('admin_update_meta', {'platformRules': rules});
    _commit();
  }

  void adminToggleBlockUser(String userId) {
    if (!canBlockUsers) return;
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx < 0 || _users[idx].isAdmin) return;
    final next = !_users[idx].isBlocked;
    _users[idx] = _users[idx].copyWith(isBlocked: next);
    _syncRemote('admin_update_user', {'userId': userId, 'isBlocked': next});
    _commit();
  }

  void adminSetSubAdmin({
    required String userId,
    required bool enabled,
    required SubAdminPermissions permissions,
  }) {
    if (!isCurrentAdmin) return;
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx < 0 || _users[idx].isAdmin) return;
    final p = enabled ? permissions : const SubAdminPermissions();
    _users[idx] =
        _users[idx].copyWith(isSubAdmin: enabled, subAdminPermissions: p);
    _syncRemote('admin_update_user', {
      'userId': userId,
      'isSubAdmin': enabled,
      'subAdminPermissions': p.toJson(),
    });
    _commit();
  }

  void adminAddDepartment(String name) {
    if (!canManageDepartments) return;
    final clean = name.trim();
    if (clean.isEmpty || _departments.contains(clean)) return;
    _departments.add(clean);
    _syncRemote('admin_update_meta', {'departments': _departments});
    _commit();
  }

  void adminRenameDepartment(String oldName, String newName) {
    if (!canManageDepartments) return;
    final clean = newName.trim();
    final idx = _departments.indexOf(oldName);
    if (idx < 0 || clean.isEmpty) return;
    _departments[idx] = clean;
    _syncRemote('admin_update_meta', {'departments': _departments});
    _commit();
  }

  void adminDeleteDepartment(String name) {
    if (!canManageDepartments) return;
    _departments.remove(name);
    _syncRemote('admin_update_meta', {'departments': _departments});
    _commit();
  }

  void adminAddAvatar(MedicalAvatar avatar) {
    if (!canManageAvatars) return;
    _avatarLibrary.add(avatar);
    _syncRemote('admin_update_meta', {
      'avatarLibrary': _avatarLibrary.map((e) => e.toJson()).toList(),
    });
    _commit();
  }

  void adminDeleteAvatar(String avatarId) {
    if (!canManageAvatars) return;
    _avatarLibrary.removeWhere((a) => a.id == avatarId);
    _syncRemote('admin_update_meta', {
      'avatarLibrary': _avatarLibrary.map((e) => e.toJson()).toList(),
    });
    _commit();
  }

  Room? adminInspectRoomInvisibly(String roomId) {
    if (!isCurrentAdmin && !canManageRooms) return null;
    return roomById(roomId);
  }

  // ---------------- V5 SHIFT REMINDERS & REPLACEMENT FLOW ----------------

  ShiftReminderRecord? reminderById(String id) {
    for (final r in _shiftReminders) {
      if (r.id == id) return r;
    }
    return null;
  }

  List<ShiftReminderRecord> remindersForRoom(String roomId) {
    final list = _shiftReminders.where((r) => r.roomId == roomId).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  Future<String?> updateRoomReminderSettings({
    required String roomId,
    required bool enabled,
    required int hoursBefore,
    DateTime? exactAt,
  }) async {
    final res = await _api.post('/api/rooms/$roomId/reminder-settings', {
      'reminderEnabled': enabled,
      'reminderHoursBefore': hoursBefore,
      'reminderExactAt': exactAt?.toIso8601String(),
    });
    if (!res.ok) return res.error ?? 'Xatırlatma ayarları saxlanılmadı.';
    await refreshFromServer();
    return null;
  }

  Future<String?> sendRoomRemindersNow(String roomId) async {
    final res = await _api.post('/api/rooms/$roomId/send-reminders-now', {});
    if (!res.ok) return res.error ?? 'Xatırlatma göndərilmədi.';
    await refreshFromServer();
    final cnt = res.body['count'] ?? 0;
    return 'Sent:$cnt';
  }

  Future<String?> respondToShiftReminder(
    String reminderId, {
    required bool coming,
  }) async {
    final res = await _api.post('/api/reminders/$reminderId/respond', {
      'response': coming ? 'coming' : 'cant_come',
    });
    if (!res.ok) return res.error ?? 'Cavab göndərilmədi.';
    await refreshFromServer();
    return null;
  }

  Future<String?> shareReminderWithOthers(String reminderId) async {
    final res = await _api.post('/api/reminders/$reminderId/share', {});
    if (!res.ok) return res.error ?? 'Paylaşım alınmadı.';
    await refreshFromServer();
    return null;
  }

  Future<String?> requestShiftReplacement(String assignmentId) async {
    final res = await _api
        .post('/api/shifts/$assignmentId/request-replacement', {});
    if (!res.ok) return res.error ?? 'Əvəzetmə sorğusu göndərilmədi.';
    await refreshFromServer();
    return null;
  }

  Future<String?> acceptShiftReplacement(String reminderId) async {
    final res =
        await _api.post('/api/reminders/$reminderId/accept-replacement', {});
    if (!res.ok) return res.error ?? 'Növbə qəbul edilmədi.';
    await refreshFromServer();
    return null;
  }

  // ---------------- V6: NOTIF DELETE, USER DELETE, ROLES, PERSONAL COLORS & ALARMS, ROOM HOURS ----------------

  void deleteNotification(String id) {
    _notifications.removeWhere((n) => n.id == id);
    _commit();
    _api.delete('/api/notifications/$id');
  }

  Future<String?> adminDeleteUserAsync(String userId) async {
    if (!isCurrentAdmin) return 'Yalnız Baş Admin istifadəçini silə bilər.';
    final res = await _api.delete('/api/admin/users/$userId');
    if (!res.ok) return res.error ?? 'İstifadəçi silinmədi.';
    await refreshFromServer();
    return null;
  }

  void adminAddRole(String name) {
    if (!isCurrentAdmin) return;
    final clean = name.trim();
    if (clean.isEmpty || _roles.contains(clean)) return;
    _roles.add(clean);
    _syncRemote('admin_update_meta', {'roles': _roles});
    _commit();
  }

  void adminRenameRole(String oldName, String newName) {
    if (!isCurrentAdmin) return;
    final clean = newName.trim();
    final idx = _roles.indexOf(oldName);
    if (idx < 0 || clean.isEmpty) return;
    _roles[idx] = clean;
    _syncRemote('admin_update_meta', {'roles': _roles});
    _commit();
  }

  void adminDeleteRole(String name) {
    if (!isCurrentAdmin || _roles.length <= 1) return;
    _roles.remove(name);
    _syncRemote('admin_update_meta', {'roles': _roles});
    _commit();
  }

  /// Personal room color used ONLY inside THIS user's "Mənim növbələrim" screen.
  int roomColorForCurrentUser(Room room) {
    final override = currentUser?.roomColorOverrides[room.id];
    return override ?? room.colorValue;
  }

  void setUserRoomColor(String roomId, int colorValue) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    final nextMap = Map<String, int>.from(u.roomColorOverrides)
      ..[roomId] = colorValue;
    _users[idx] = u.copyWith(roomColorOverrides: nextMap);
    _commit();
    _api.patch('/api/me', {'roomColorOverrides': nextMap});
  }

  void togglePersonalAlarmsEnabled(bool enabled) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    _users[idx] = u.copyWith(personalAlarmsEnabled: enabled);
    _commit();
    _api.patch('/api/me', {'personalAlarmsEnabled': enabled});
    LocalNotificationService.instance.syncScheduledShiftReminders(
      userId: u.id,
      rooms: _rooms,
      assignments: _assignments,
      currentUser: _users[idx],
    );
  }

  void setPersonalShiftAlarm({
    required String scopeKey, // 'all' or specific roomId
    required int totalHoursBefore,
  }) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    final nextMap = Map<String, int>.from(u.personalShiftAlarms)
      ..[scopeKey] = totalHoursBefore;
    _users[idx] = u.copyWith(personalShiftAlarms: nextMap);
    _commit();
    _api.patch('/api/me', {'personalShiftAlarms': nextMap});
    LocalNotificationService.instance.syncScheduledShiftReminders(
      userId: u.id,
      rooms: _rooms,
      assignments: _assignments,
      currentUser: _users[idx],
    );
  }

  void removePersonalShiftAlarm(String scopeKey) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    final nextMap = Map<String, int>.from(u.personalShiftAlarms)
      ..remove(scopeKey);
    final nextList = u.personalAlarms
        .where((a) => a.scopeKey != scopeKey)
        .toList();
    _users[idx] = u.copyWith(
      personalShiftAlarms: nextMap,
      personalAlarms: nextList,
    );
    _commit();
    _api.patch('/api/me', {
      'personalShiftAlarms': nextMap,
      'personalAlarms': nextList.map((e) => e.toJson()).toList(),
    });
    LocalNotificationService.instance.syncScheduledShiftReminders(
      userId: u.id,
      rooms: _rooms,
      assignments: _assignments,
      currentUser: _users[idx],
    );
  }

  void upsertPersonalAlarm(PersonalShiftAlarm alarm) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    final nextList = List<PersonalShiftAlarm>.from(u.personalAlarms);
    final ai = nextList.indexWhere((x) => x.id == alarm.id);
    if (ai >= 0) {
      nextList[ai] = alarm;
    } else {
      nextList.add(alarm);
    }
    _users[idx] = u.copyWith(personalAlarms: nextList);
    _commit();
    _api.patch('/api/me', {
      'personalAlarms': nextList.map((e) => e.toJson()).toList(),
    });
    LocalNotificationService.instance.syncScheduledShiftReminders(
      userId: u.id,
      rooms: _rooms,
      assignments: _assignments,
      currentUser: _users[idx],
    );
  }

  void togglePersonalAlarm(String alarmId, bool enabled) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    final nextList = u.personalAlarms
        .map((a) => a.id == alarmId ? a.copyWith(enabled: enabled) : a)
        .toList();
    _users[idx] = u.copyWith(personalAlarms: nextList);
    _commit();
    _api.patch('/api/me', {
      'personalAlarms': nextList.map((e) => e.toJson()).toList(),
    });
    LocalNotificationService.instance.syncScheduledShiftReminders(
      userId: u.id,
      rooms: _rooms,
      assignments: _assignments,
      currentUser: _users[idx],
    );
  }

  void deletePersonalAlarm(String alarmId) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    final nextList = u.personalAlarms.where((a) => a.id != alarmId).toList();
    _users[idx] = u.copyWith(personalAlarms: nextList);
    _commit();
    _api.patch('/api/me', {
      'personalAlarms': nextList.map((e) => e.toJson()).toList(),
    });
    LocalNotificationService.instance.syncScheduledShiftReminders(
      userId: u.id,
      rooms: _rooms,
      assignments: _assignments,
      currentUser: _users[idx],
    );
  }

  void updateRoomReminderRules(String roomId, List<RoomReminderRule> rules) {
    final idx = _rooms.indexWhere((r) => r.id == roomId);
    if (idx < 0) return;
    final updated = _rooms[idx].copyWith(
      reminderRules: rules,
      reminderEnabled: rules.isNotEmpty,
    );
    _rooms[idx] = updated;
    _commit();
    _syncRemote('update_room', {
      'roomId': roomId,
      'reminderEnabled': rules.isNotEmpty,
      'reminderRules': rules.map((e) => e.toJson()).toList(),
    });
    if (_currentUserId != null) {
      LocalNotificationService.instance.syncScheduledShiftReminders(
        userId: _currentUserId!,
        rooms: _rooms,
        assignments: _assignments,
        currentUser: currentUser,
      );
    }
  }

  void updateRoomShiftHoursConfig(String roomId, RoomShiftHoursConfig cfg) {
    final idx = _rooms.indexWhere((r) => r.id == roomId);
    if (idx < 0) return;
    _rooms[idx] = _rooms[idx].copyWith(shiftHoursConfig: cfg);
    _commit();
    _syncRemote('update_room', {
      'roomId': roomId,
      'shiftHoursConfig': cfg.toJson(),
    });
  }

  // ---------------- v8 FEATURES ----------------

  /// Returns user's email respecting email privacy (`hideEmail`).
  /// Admins / Sub-Admins and the user themselves ALWAYS see the email.
  String displayEmailFor(AppUser u) {
    if (u.id == _currentUserId || hasAnyAdminAccess || !u.hideEmail) {
      return u.email;
    }
    return '';
  }

  void setHideEmail(bool hide) {
    final u = currentUser;
    if (u == null) return;
    final idx = _users.indexWhere((x) => x.id == u.id);
    if (idx < 0) return;
    _users[idx] = u.copyWith(hideEmail: hide);
    _commit();
    _api.patch('/api/me', {'hideEmail': hide});
  }

  /// Sends a real 6-digit OTP to the given Gmail via server nodemailer SMTP.
  /// Returns a map: `{ 'ok': bool, 'sent': bool, 'smtpMissing': bool, 'error': String? }`.
  Future<Map<String, dynamic>> sendEmailOtpAsync(String email) async {
    final clean = email.trim().toLowerCase();
    if (!clean.contains('@') || !clean.contains('.')) {
      return {'ok': false, 'error': 'Düzgün Gmail ünvanı daxil edin.'};
    }
    final res = await _api.post('/api/me/email-otp/send', {'email': clean});
    if (!res.ok) {
      return {'ok': false, 'error': res.error ?? 'Kod göndərilmədi.'};
    }
    _pendingGmailEmail = clean;
    notifyListeners();
    return {
      'ok': true,
      'sent': res.body['sent'] == true,
      'smtpMissing': res.body['smtpMissing'] == true,
      'message': res.body['message'],
    };
  }

  Future<String?> verifyEmailOtpAsync(String email, String code) async {
    final clean = email.trim().toLowerCase();
    final res = await _api.post('/api/me/email-otp/verify', {
      'email': clean,
      'code': code.trim(),
    });
    if (!res.ok) return res.error ?? 'Təsdiq kodu yanlışdır.';
    final u = currentUser;
    if (u != null) {
      final idx = _users.indexWhere((x) => x.id == u.id);
      if (idx >= 0) {
        _users[idx] = u.copyWith(email: clean, emailVerified: true);
      }
    }
    _pendingGmailEmail = null;
    _pendingGmailCode = null;
    _commit();
    return null;
  }

  /// Deletes ALL notifications for the current user locally and on server.
  void deleteAllNotifications() {
    final uid = _currentUserId;
    if (uid == null) return;
    _notifications.removeWhere((n) => n.recipientId == uid);
    _commit();
    _api.delete('/api/notifications');
  }

  /// Allows a room owner / supervisor to enroll or unenroll themselves as a shift participant ("Özüm də növbəyə çıxacağam").
  void toggleOwnerParticipatingInRoom(String roomId) {
    final idx = _rooms.indexWhere((r) => r.id == roomId);
    final uid = _currentUserId;
    if (idx < 0 || uid == null) return;
    final room = _rooms[idx];
    if (room.ownerId != uid && !isCurrentAdmin) return;
    final members = List<String>.from(room.memberIds);
    final targetId = room.ownerId;
    if (members.contains(targetId)) {
      members.remove(targetId);
    } else {
      members.add(targetId);
    }
    _rooms[idx] = room.copyWith(memberIds: members);
    _commit();
    _syncRemote('update_room', {'roomId': roomId, 'memberIds': members});
  }

  /// Returns userId of another participant who has ALREADY selected AND confirmed this day.
  /// Used by the new "Cədvəl" tab to lock claimed slots in RED.
  String? confirmedClaimerForDay(
    String roomId,
    int year,
    int month,
    int day, {
    String? excludeUserId,
  }) {
    for (final a in _availabilities) {
      if (a.roomId != roomId || a.year != year || a.month != month) continue;
      if (!a.isConfirmed) continue;
      if (excludeUserId != null && a.userId == excludeUserId) continue;
      if (a.dayStatuses[day] == true) return a.userId;
    }
    return null;
  }

  /// 2-tap mechanism for the new "Cədvəl" tab:
  /// 1st tap: activates "Bu gün növbəyə çıxa bilirəm" (true)
  /// 2nd tap: clears selection (empty)
  /// Returns an error string if another member already confirmed this day.
  String? toggleAvailableDay({
    required String roomId,
    required String userId,
    required int year,
    required int month,
    required int day,
  }) {
    final cfg = scheduleConfigFor(roomId, year, month);
    if (cfg.isPublished) return 'Cədvəl artıq dərc edilib.';
    final claimer = confirmedClaimerForDay(
      roomId,
      year,
      month,
      day,
      excludeUserId: userId,
    );
    if (claimer != null) {
      final name = userById(claimer)?.fullName ?? 'Başqa iştirakçı';
      return 'Bu gün artıq $name tərəfindən seçilib və təsdiqlənib.';
    }
    final idx = _availabilities.indexWhere((a) =>
        a.roomId == roomId &&
        a.userId == userId &&
        a.year == year &&
        a.month == month);
    MemberAvailability updated;
    if (idx >= 0) {
      if (_availabilities[idx].isConfirmed) {
        return 'Seçiminiz təsdiqlənib. Dəyişmək üçün əvvəlcə təsdiqi geri götürün.';
      }
      final map = Map<int, bool>.from(_availabilities[idx].dayStatuses);
      if (map[day] == true) {
        map.remove(day); // 2nd tap: clear
      } else {
        map[day] = true; // 1st tap: I can work today
      }
      updated = _availabilities[idx].copyWith(dayStatuses: map);
      _availabilities[idx] = updated;
    } else {
      updated = MemberAvailability(
        roomId: roomId,
        userId: userId,
        year: year,
        month: month,
        dayStatuses: {day: true},
        maxShifts: 31,
      );
      _availabilities.add(updated);
    }
    _commit();
    _syncRemote('set_doc', {
      'collection': 'availabilities',
      'id': updated.key,
      'data': updated.toJson(),
    });
    return null;
  }

  /// Head Admin: rename and/or reorder room tabs globally.
  void adminUpdateRoomTabs(List<RoomTabConfig> tabs) {
    if (!isCurrentAdmin) return;
    final normalized = <RoomTabConfig>[];
    for (var i = 0; i < tabs.length; i++) {
      normalized.add(tabs[i].copyWith(order: i));
    }
    _roomTabsConfig = normalized;
    _commit();
    _syncRemote('admin_update_meta', {
      'roomTabsConfig': normalized.map((e) => e.toJson()).toList(),
    });
  }

  /// Head Admin: override any app text/label dynamically.
  void adminSetUiTextOverride(String key, String value) {
    if (!isCurrentAdmin) return;
    final cleanKey = key.trim();
    final cleanVal = value.trim();
    if (cleanKey.isEmpty) return;
    if (cleanVal.isEmpty) {
      _uiTextOverrides.remove(cleanKey);
    } else {
      _uiTextOverrides[cleanKey] = cleanVal;
    }
    _commit();
    _syncRemote('admin_update_meta', {'uiTextOverrides': _uiTextOverrides});
  }

  void adminResetUiTextOverride(String key) {
    if (!isCurrentAdmin) return;
    _uiTextOverrides.remove(key);
    _commit();
    _syncRemote('admin_update_meta', {'uiTextOverrides': _uiTextOverrides});
  }
}
