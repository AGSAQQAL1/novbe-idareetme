import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/avatar_picker.dart';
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

  void _openGmailVerificationFlow() {
    final state = context.read<AppState>();
    final emailCtrl = TextEditingController(
      text: state.currentUser?.email ?? '',
    );
    final codeCtrl = TextEditingController();
    var step = 0;
    var busy = false;
    var smtpMissing = false;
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
              Row(
                children: [
                  _stepDot(1, step >= 0),
                  Expanded(
                      child: Divider(
                          color: step >= 1
                              ? AppColors.teal
                              : Colors.grey.shade300)),
                  _stepDot(2, step >= 1),
                  Expanded(
                      child: Divider(
                          color: step >= 2
                              ? AppColors.green
                              : Colors.grey.shade300)),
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
                  smtpMissing
                      ? 'Addım 2: "${state.pendingGmailEmail}" üçün OTP kodu yaradıldı. Real poçt göndərişi üçün serverə SMTP ayarları qoşulmalıdır.'
                      : 'Addım 2: "${state.pendingGmailEmail}" ünvanına 6 rəqəmli real təsdiq kodu göndərildi. Poçt qutunuzu (və Spam qovluğunu) yoxlayın.',
                  style: const TextStyle(fontSize: 13),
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
                    Icon(Icons.verified_rounded,
                        color: AppColors.green, size: 28),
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
                onPressed: busy
                    ? null
                    : () {
                        state.clearGmailVerificationSession();
                        Navigator.pop(ctx);
                      },
                child: const Text('Ləğv et'),
              ),
            if (step == 0)
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        setDlg(() {
                          busy = true;
                          error = null;
                        });
                        final res =
                            await state.sendEmailOtpAsync(emailCtrl.text);
                        if (!ctx.mounted) return;
                        if (res['ok'] != true) {
                          setDlg(() {
                            busy = false;
                            error = res['error'] as String?;
                          });
                        } else {
                          setDlg(() {
                            busy = false;
                            smtpMissing = res['smtpMissing'] == true;
                            error = null;
                            step = 1;
                          });
                        }
                      },
                style:
                    ElevatedButton.styleFrom(minimumSize: const Size(120, 42)),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Kod göndər'),
              )
            else if (step == 1)
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        setDlg(() {
                          busy = true;
                          error = null;
                        });
                        final err = await state.verifyEmailOtpAsync(
                          state.pendingGmailEmail ?? emailCtrl.text,
                          codeCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setDlg(() {
                            busy = false;
                            error = err;
                          });
                        } else {
                          setDlg(() {
                            busy = false;
                            error = null;
                            step = 2;
                          });
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  minimumSize: const Size(120, 42),
                ),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Doğrula'),
              )
            else
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style:
                    ElevatedButton.styleFrom(minimumSize: const Size(100, 42)),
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
            onPressed: () {
              onSave('');
              Navigator.pop(ctx);
            },
            child: const Text('Boşalt / Sil',
                style: TextStyle(color: AppColors.red)),
          ),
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
              onPressed: () async {
                final res = await context.read<AppState>().changePasswordAsync(
                      oldPassword: oldCtrl.text,
                      newPassword: newCtrl.text,
                    );
                if (!ctx.mounted) return;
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
        title: Text(state.tr('nav_profile'),
            style: const TextStyle(color: Colors.white)),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
        children: [
          // Medical Avatar with tap-to-change picker!
          Center(
            child: GestureDetector(
              onTap: () async {
                final picked = await showMedicalAvatarOrGalleryPicker(
                  context,
                  selectedAvatarId:
                      user.profileImageBase64 == null ? user.avatarId : null,
                  forProfile: true,
                );
                if (picked == null) return;
                if (picked.hasGalleryImage) {
                  state.updateProfile(
                    profileImageBase64: picked.galleryImageBase64,
                  );
                } else if (picked.avatar != null) {
                  state.updateProfile(
                    avatarId: picked.avatar!.id,
                    clearProfileImage: true,
                  );
                }
              },
              child: Stack(
                children: [
                  AvatarBadge(
                    initials: user.initials,
                    size: 88,
                    avatar: state.avatarById(user.avatarId),
                    imageBase64: user.profileImageBase64,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: AppColors.navyDark,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.edit_rounded,
                          size: 14, color: Colors.white),
                    ),
                  ),
                ],
              ),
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

          // Gmail Verification button between Name and Specialty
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
              text:
                  'İxtisas: ${user.specialty.isEmpty ? 'Qeyd edilməyib' : user.specialty}',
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

          if (state.hasAnyAdminAccess) ...[
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
              ),
              icon: const Icon(Icons.admin_panel_settings_rounded),
              label: Text(
                state.isCurrentAdmin
                    ? state.tr('admin_panel')
                    : state.tr('sub_admin_panel'),
              ),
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
                    leading: AvatarBadge(
                      initials: fu.initials,
                      size: 36,
                      avatar: state.avatarById(fu.avatarId),
                      imageBase64: fu.profileImageBase64,
                      isOnline: fu.isOnline,
                    ),
                    title: Text(fu.fullName,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      '${fu.isOnline ? 'Onlayn • ' : ''}${fu.specialty} • ${fu.facility}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => UserProfileScreen(userId: fu.id),
                      ),
                    ),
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
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => RoomDetailScreen(roomId: r.id),
                          ),
                        ),
                        child: Container(
                          width: 175,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: context.cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Color(r.colorValue).withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  RoomIconTile(
                                    iconKey: r.iconKey,
                                    size: 28,
                                    avatar: state.avatarById(r.avatarId),
                                    imageBase64: r.roomImageBase64,
                                    borderColorValue: r.colorValue,
                                  ),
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

          // Message Privacy Card (3 categories!)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.tr('message_privacy'),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: context.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                ...MessagePrivacy.values.map(
                  (p) => RadioListTile<MessagePrivacy>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: p,
                    groupValue: user.messagePrivacy,
                    title: Text(p.label, style: const TextStyle(fontSize: 13.5)),
                    onChanged: (v) {
                      if (v != null) state.setMessagePrivacy(v);
                    },
                  ),
                ),
                const Divider(height: 14),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: user.hideEmail,
                  activeTrackColor: AppColors.teal,
                  title: const Text(
                    'Gmail ünvanımı digərlərindən gizlət',
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Adminlər bütün profilləri və Gmail ünvanlarını görməyə davam edir.',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  onChanged: (v) => state.setHideEmail(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Personal Blocked Users
          if (user.blockedUserIds.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.softBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.tr('blocked_users'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.red,
                    ),
                  ),
                  ...user.blockedUserIds.map((bid) {
                    final bu = state.userById(bid);
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: AvatarBadge(initials: bu?.initials ?? 'İ', size: 32),
                      title: Text(bu?.fullName ?? bid),
                      trailing: TextButton(
                        onPressed: () => state.togglePersonalBlock(bid),
                        child: Text(state.tr('unblock')),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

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
                  leading: const Icon(Icons.local_hospital_outlined),
                  title: const Text('Müəssisə adı (opsional)'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          user.facility.isEmpty ? 'Qeyd edilməyib' : user.facility,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.mutedText),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () => _editFieldDialog(
                    title: 'Müəssisə adı (boş saxlaya bilərsiniz)',
                    initialValue: user.facility,
                    onSave: (v) => state.updateProfile(facility: v.trim()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('İxtisas / Vəzifə *'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          user.specialty.isEmpty
                              ? 'Seçilməyib (məcburi)'
                              : user.specialty,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: user.specialty.isEmpty
                                ? AppColors.red
                                : context.mutedText,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  onTap: () {
                    final roleList = List<String>.from(state.roles);
                    if (!roleList.contains('Digər')) roleList.add('Digər');
                    final isPreset = roleList.contains(user.specialty);
                    String? chosen =
                        isPreset ? user.specialty : (user.specialty.isNotEmpty ? 'Digər' : roleList.first);
                    final customCtrl = TextEditingController(
                      text: isPreset ? '' : user.specialty,
                    );
                    String? errText;
                    showDialog(
                      context: context,
                      builder: (ctx) => StatefulBuilder(
                        builder: (ctx, setDlg) => AlertDialog(
                          title: const Text('Vəzifə / İxtisas seçin'),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: chosen,
                                decoration: const InputDecoration(
                                  labelText: 'Vəzifə (məcburi)',
                                ),
                                items: roleList
                                    .map((r) => DropdownMenuItem(
                                          value: r,
                                          child: Text(r),
                                        ))
                                    .toList(),
                                onChanged: (v) => setDlg(() {
                                  chosen = v;
                                  errText = null;
                                }),
                              ),
                              if (chosen == 'Digər') ...[
                                const SizedBox(height: 10),
                                TextField(
                                  controller: customCtrl,
                                  decoration: InputDecoration(
                                    labelText: 'Vəzifənizi yazın',
                                    errorText: errText,
                                  ),
                                ),
                              ] else if (errText != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  errText!,
                                  style: const TextStyle(
                                      color: AppColors.red, fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('Ləğv et'),
                            ),
                            ElevatedButton(
                              onPressed: () {
                                final value = chosen == 'Digər'
                                    ? customCtrl.text.trim()
                                    : (chosen ?? '').trim();
                                if (value.isEmpty) {
                                  setDlg(() => errText =
                                      'Vəzifə sahəsi boş qala bilməz!');
                                  return;
                                }
                                state.updateProfile(specialty: value);
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Vəzifə yeniləndi.'),
                                  ),
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(110, 42)),
                              child: const Text('Yadda saxla'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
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
                  title: Text(state.tr('rules')),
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
            child: Text(state.tr('logout'),
                style: const TextStyle(
                    fontSize: 15.5, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
