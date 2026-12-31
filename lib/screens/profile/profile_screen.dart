import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../admin/admin_panel_screen.dart';
import '../rooms/room_detail_screen.dart';
import '../settings/rules_screen.dart';
import '../settings/settings_screen.dart';
import 'user_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _userSearchCtrl = TextEditingController();

  @override
  void dispose() {
    _userSearchCtrl.dispose();
    super.dispose();
  }

  /// Step-by-step Gmail verification dialog (required by prompt)
  void _openGmailVerificationFlow() {
    final state = context.read<AppState>();
    final emailCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    var step = 0; // 0: enter gmail, 1: enter 6-digit code, 2: verified
    String? error;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Gmail Doğrulama'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Step progress indicator
              Row(
                children: [
                  _stepDot(1, step >= 0),
                  Expanded(child: Divider(color: step >= 1 ? AppColors.teal : Colors.grey.shade300)),
                  _stepDot(2, step >= 1),
                  Expanded(child: Divider(color: step >= 2 ? AppColors.green : Colors.grey.shade300)),
                  _stepDot(3, step >= 2),
                ],
              ),
              const SizedBox(height: 14),
              if (step == 0) ...[
                const Text('Addım 1: Gmail ünvanınızı daxil edin.'),
                const SizedBox(height: 10),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.mail_outline_rounded),
                    hintText: 'ad@gmail.com',
                    errorText: error,
                  ),
                ),
              ] else if (step == 1) ...[
                Text(
                  'Addım 2: "${state.pendingGmailEmail}" ünvanına 6 rəqəmli təsdiq kodu göndərildi.',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.amberSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Demo təsdiq kodu: ${state.pendingGmailCode}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.amberCard,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: codeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    hintText: '6 rəqəmli kod',
                    errorText: error,
                  ),
                ),
              ] else ...[
                const Row(
                  children: [
                    Icon(Icons.verified_rounded, color: AppColors.green, size: 28),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Gmail ünvanınız uğurla doğrulandı!',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.green,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          actions: [
            if (step < 2)
              TextButton(
                onPressed: () {
                  state.clearGmailVerificationSession();
                  Navigator.pop(ctx);
                },
                child: const Text('Ləğv et'),
              ),
            if (step == 0)
              ElevatedButton(
                onPressed: () {
                  final err = state.startGmailVerification(emailCtrl.text);
                  if (err != null) {
                    setDlg(() => error = err);
                  } else {
                    setDlg(() {
                      error = null;
                      step = 1;
                    });
                  }
                },
                style: ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
                child: const Text('Kod göndər'),
              )
            else if (step == 1)
              ElevatedButton(
                onPressed: () {
                  final err = state.confirmGmailVerification(codeCtrl.text);
                  if (err != null) {
                    setDlg(() => error = err);
                  } else {
                    setDlg(() {
                      error = null;
                      step = 2;
                    });
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  minimumSize: const Size(120, 42),
                ),
                child: const Text('Doğrula'),
              )
            else
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
                child: const Text('Tamam'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stepDot(int num, bool active) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? AppColors.teal : Colors.grey.shade300,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$num',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  void _editFieldDialog({
    required String title,
    required String initialValue,
    required ValueChanged<String> onSave,
  }) {
    final ctrl = TextEditingController(text: initialValue);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: ctrl),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Ləğv et'),
          ),
          ElevatedButton(
            onPressed: () {
              onSave(ctrl.text);
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
            child: const Text('Yadda saxla'),
          ),
        ],
      ),
    );
  }

  void _changePasswordDialog() {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? err;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Şifrəni dəyiş'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mövcud şifrə'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Yeni şifrə',
                  errorText: err,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Ləğv et'),
            ),
            ElevatedButton(
              onPressed: () {
                final res = context.read<AppState>().changePassword(
                      oldPassword: oldCtrl.text,
                      newPassword: newCtrl.text,
                    );
                if (res != null) {
                  setDlg(() => err = res);
                } else {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Şifrə yeniləndi.')),
                  );
                }
              },
              style: ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
              child: const Text('Yadda saxla'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final user = state.currentUser;
    if (user == null) return const SizedBox.shrink();

    final myRooms = state.myRooms();
    final query = _userSearchCtrl.text.trim();
    final foundUsers = query.isNotEmpty ? state.searchUsers(query) : [];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        title: const Text('Profil', style: TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
        children: [
          Center(
            child: Stack(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: Colors.grey.shade400,
                  child: const Icon(Icons.person_rounded,
                      size: 56, color: Colors.white70),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: AvatarBadge(
                    initials: user.initials,
                    size: 28,
                    bgColor: AppColors.navyDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              user.fullName,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: context.primaryText,
              ),
            ),
          ),

          // STRICT REQUIREMENT:
          // Between Name and Specialty: clean space + "Gmail-i doğrula" button
          // (NO static "Təsdiqlənib" badge or hardcoded email before user completes flow!)
          const SizedBox(height: 12),
          Center(
            child: user.emailVerified
                ? OutlinedButton.icon(
                    onPressed: _openGmailVerificationFlow,
                    icon: const Icon(Icons.verified_rounded,
                        color: AppColors.green, size: 17),
                    label: Text(
                      user.email,
                      style: const TextStyle(color: AppColors.green),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.green),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: _openGmailVerificationFlow,
                    icon: const Icon(Icons.mark_email_read_outlined,
                        size: 18, color: AppColors.primaryBlue),
                    label: const Text(
                      'Gmail-i doğrula',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primaryBlue),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 12),

          Center(
            child: StatusPill(
              text: 'İxtisas: ${user.specialty}',
              bgColor: context.isDark
                  ? AppColors.surfaceTintDark
                  : const Color(0xFFE7ECF6),
              textColor: context.primaryText,
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: StatusPill(
              text:
                  'Müəssisə: ${user.facility.isEmpty ? 'Qeyd edilməyib' : user.facility}',
              bgColor: context.isDark
                  ? AppColors.surfaceTintDark
                  : const Color(0xFFE7ECF6),
              textColor: context.primaryText,
            ),
          ),
          if (user.phone.isNotEmpty) ...[
            const SizedBox(height: 8),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.phone_rounded, size: 15),
                  const SizedBox(width: 5),
                  Text(user.phone, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Admin Panel shortcut (visible strictly ONLY to rufetmensimli196@gmail.com!)
          if (state.isCurrentAdmin) ...[
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
                );
              },
              icon: const Icon(Icons.admin_panel_settings_rounded),
              label: const Text('Admin Paneli'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                minimumSize: const Size(double.infinity, 48),
              ),
            ),
            const SizedBox(height: 14),
          ],

          // User / Profile Search
          TextField(
            controller: _userSearchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Şəxs və ya profil axtar',
              suffixIcon: query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _userSearchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
          if (foundUsers.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.softBorder),
              ),
              child: Column(
                children: foundUsers.map((fu) {
                  return ListTile(
                    leading: AvatarBadge(initials: fu.initials, size: 36),
                    title: Text(fu.fullName,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${fu.specialty} • ${fu.facility}'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => UserProfileScreen(userId: fu.id),
                        ),
                      );
                    },
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // My Rooms Horizontal List
          Text(
            'Mənim otaqlarım',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: context.primaryText,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 84,
            child: myRooms.isEmpty
                ? Center(
                    child: Text(
                      'Hələ heç bir otağa qoşulmamısınız.',
                      style: TextStyle(color: context.mutedText),
                    ),
                  )
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: myRooms.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, idx) {
                      final r = myRooms[idx];
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => RoomDetailScreen(roomId: r.id),
                            ),
                          );
                        },
                        child: Container(
                          width: 175,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: context.softBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  RoomIconTile(iconKey: r.iconKey, size: 28),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      r.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'İştirakçılar: ${r.memberIds.length}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 18),

          // Edit Info Card
          Container(
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text(
                    'Məlumatları redaktə et',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.primaryText,
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('Ad, Soyad'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(user.fullName,
                          style: TextStyle(color: context.mutedText)),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () => _editFieldDialog(
                    title: 'Ad, Soyad',
                    initialValue: user.fullName,
                    onSave: (val) {
                      final parts = val.trim().split(RegExp(r'\s+'));
                      state.updateProfile(
                        firstName: parts.first,
                        lastName: parts.length > 1
                            ? parts.sublist(1).join(' ')
                            : '',
                      );
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.mail_outline_rounded),
                  title: const Text('Gmail doğrulama'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        user.emailVerified ? 'Doğrulanıb' : 'Doğrula',
                        style: TextStyle(
                          color: user.emailVerified
                              ? AppColors.green
                              : AppColors.primaryBlue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: _openGmailVerificationFlow,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: const Text('Telefon nömrəsi'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(user.phone.isEmpty ? 'Əlavə et' : user.phone,
                          style: TextStyle(color: context.mutedText)),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () => _editFieldDialog(
                    title: 'Telefon nömrəsi',
                    initialValue: user.phone,
                    onSave: (v) => state.updateProfile(phone: v),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline_rounded),
                  title: const Text('Şifrəni dəyiş'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _changePasswordDialog,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Qaydalar'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RulesScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          ElevatedButton(
            onPressed: () => state.logout(),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.navy,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Hesabdan çıx',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
