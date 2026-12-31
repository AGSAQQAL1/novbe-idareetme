import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/avatar_picker.dart';
import '../../widgets/common_widgets.dart';
import 'room_detail_screen.dart';

class CreateRoomScreen extends StatefulWidget {
  const CreateRoomScreen({super.key});

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  static const List<String> _roles = [
    'Həkim',
    'Tibb bacısı',
    'Sanitar',
    'Porter',
    'Digər',
  ];

  final _nameCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _hospitalCtrl = TextEditingController();
  final _customCategoryCtrl = TextEditingController();
  final _customRoleCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _roomPassCtrl = TextEditingController();

  ShiftKind _shiftKind = ShiftKind.day;
  String? _selectedCategory;
  String _selectedRole = 'Həkim';
  RoomType _roomType = RoomType.publicRoom;
  bool _postToAnnouncements = true;
  String _iconKey = 'medical';
  String? _selectedAvatarId = 'av_hospital';
  String? _roomImageBase64;
  int _selectedColorValue = kRoomColorPalette.first;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _cityCtrl.dispose();
    _hospitalCtrl.dispose();
    _customCategoryCtrl.dispose();
    _customRoleCtrl.dispose();
    _noteCtrl.dispose();
    _roomPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picked = await showMedicalAvatarOrGalleryPicker(
      context,
      selectedAvatarId: _roomImageBase64 == null ? _selectedAvatarId : null,
      forProfile: false,
    );
    if (picked == null) return;
    if (picked.hasGalleryImage) {
      setState(() {
        _roomImageBase64 = picked.galleryImageBase64;
      });
    } else if (picked.avatar != null) {
      setState(() {
        _roomImageBase64 = null;
        _selectedAvatarId = picked.avatar!.id;
        _iconKey = picked.avatar!.iconKey;
      });
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Otaq adını daxil edin.');
      return;
    }
    if (_roomType == RoomType.passwordRoom &&
        _roomPassCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Parollu otaq üçün şifrə təyin edin.');
      return;
    }

    final catRaw = _selectedCategory ?? 'Digər';
    final cat = catRaw == 'Digər' && _customCategoryCtrl.text.trim().isNotEmpty
        ? _customCategoryCtrl.text.trim()
        : catRaw;
    final role = _selectedRole == 'Digər'
        ? (_customRoleCtrl.text.trim().isEmpty
            ? 'Digər'
            : _customRoleCtrl.text.trim())
        : _selectedRole;

    final room = await context.read<AppState>().createRoomAsync(
          name: _nameCtrl.text,
          shiftKind: _shiftKind,
          cityDistrict: _cityCtrl.text.trim().isEmpty
              ? 'Bakı'
              : _cityCtrl.text.trim(),
          hospitalName: _hospitalCtrl.text.trim().isEmpty
              ? 'Ümumi Müəssisə'
              : _hospitalCtrl.text.trim(),
          category: cat,
          rolePosition: role,
          note: _noteCtrl.text,
          roomType: _roomType,
          password: _roomPassCtrl.text,
          postToAnnouncements: _postToAnnouncements,
          iconKey: _iconKey,
          avatarId: _selectedAvatarId,
          roomImageBase64: _roomImageBase64,
          colorValue: _selectedColorValue,
        );

    if (room != null && mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => RoomDetailScreen(roomId: room.id)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final categories = state.departments;
    final effectiveCat = (_selectedCategory != null &&
            categories.contains(_selectedCategory))
        ? _selectedCategory!
        : (categories.isNotEmpty ? categories.first : 'Digər');
    final bg = context.isDark ? AppColors.bgDark : AppColors.tealSurface;
    final isInviteOnly = _roomType == RoomType.inviteOnly;
    final av = state.avatarById(_selectedAvatarId);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Yeni otaq yarat'),
        actions: [
          GestureDetector(
            onTap: _pickAvatar,
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: RoomIconTile(
                iconKey: _iconKey,
                size: 38,
                avatar: av,
                imageBase64: _roomImageBase64,
                borderColorValue: _selectedColorValue,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _label('Otaq adı'),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(hintText: 'Məs: Təcili yardım'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Növbə',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.primaryText,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _segmentedRow<ShiftKind>(
                    values: const [ShiftKind.day, ShiftKind.night],
                    selected: _shiftKind,
                    labelOf: (v) => v.label,
                    onSelect: (v) => setState(() => _shiftKind = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _label('Şəhər / Rayon'),
            TextField(
              controller: _cityCtrl,
              decoration:
                  const InputDecoration(hintText: 'Məs: Bakı, Nəsimi rayonu'),
            ),
            const SizedBox(height: 14),
            _label('Xəstəxana adı'),
            TextField(
              controller: _hospitalCtrl,
              decoration:
                  const InputDecoration(hintText: 'Xəstəxana adını daxil edin'),
            ),
            const SizedBox(height: 14),
            _label('Kateqoriya / Şöbə'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((cat) {
                final active = cat == effectiveCat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: active,
                  selectedColor: context.isDark
                      ? AppColors.teal.withValues(alpha: 0.35)
                      : AppColors.tealChip,
                  backgroundColor: context.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: active ? AppColors.teal : context.softBorder,
                    ),
                  ),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              }).toList(),
            ),
            if (effectiveCat == 'Digər') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _customCategoryCtrl,
                decoration:
                    const InputDecoration(hintText: 'Kateqoriya daxil edin'),
              ),
            ],
            const SizedBox(height: 14),
            _label('Vəzifə / İxtisas'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _roles.map((role) {
                final active = role == _selectedRole;
                return ChoiceChip(
                  label: Text(role),
                  selected: active,
                  selectedColor: context.isDark
                      ? AppColors.teal.withValues(alpha: 0.35)
                      : AppColors.tealChip,
                  backgroundColor: context.cardBg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: active ? AppColors.teal : context.softBorder,
                    ),
                  ),
                  onSelected: (_) => setState(() => _selectedRole = role),
                );
              }).toList(),
            ),
            if (_selectedRole == 'Digər') ...[
              const SizedBox(height: 8),
              TextField(
                controller: _customRoleCtrl,
                decoration: const InputDecoration(
                    hintText: 'Vəzifə / ixtisas daxil edin'),
              ),
            ],
            const SizedBox(height: 14),
            _label('Qeyd'),
            TextField(
              controller: _noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                  hintText: 'Otaq haqqında əlavə məlumat...'),
            ),
            const SizedBox(height: 14),
            _label('Təqvim rəngi (Növbələrim)'),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: kRoomColorPalette.map((cv) {
                final active = cv == _selectedColorValue;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColorValue = cv),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Color(cv),
                      shape: BoxShape.circle,
                      border: active
                          ? Border.all(color: context.primaryText, width: 2.8)
                          : Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: active
                        ? const Icon(Icons.check_rounded,
                            size: 16, color: Colors.white)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            _label('Məxfilik tənzimləmələri'),
            _segmentedRow<RoomType>(
              values: const [
                RoomType.publicRoom,
                RoomType.passwordRoom,
                RoomType.inviteOnly,
              ],
              selected: _roomType,
              labelOf: (v) => v.label,
              onSelect: (v) {
                setState(() {
                  _roomType = v;
                  if (v == RoomType.inviteOnly) {
                    _postToAnnouncements = false;
                  }
                });
              },
            ),
            if (_roomType == RoomType.passwordRoom) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _roomPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                  hintText: 'Otaq üçün giriş şifrəsi təyin edin',
                ),
              ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: context.cardBg.withValues(alpha: isInviteOnly ? 0.5 : 1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.softBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Elanlar hissəsində yarat',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: isInviteOnly
                                ? context.mutedText
                                : context.primaryText,
                          ),
                        ),
                        if (isInviteOnly)
                          Text(
                            '"Yalnız dəvətlə" rejimində avtomatik deaktivdir',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: context.mutedText,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Switch(
                    value: isInviteOnly ? false : _postToAnnouncements,
                    activeTrackColor: AppColors.teal,
                    onChanged: isInviteOnly
                        ? null
                        : (v) => setState(() => _postToAnnouncements = v),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.redSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    color: AppColors.red,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.teal,
                minimumSize: const Size(double.infinity, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: const Text(
                'Otaq yarat',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: context.primaryText,
          ),
        ),
      );

  Widget _segmentedRow<T>({
    required List<T> values,
    required T selected,
    required String Function(T) labelOf,
    required ValueChanged<T> onSelect,
  }) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.isDark
            ? const Color(0xFF1A253A)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.softBorder),
      ),
      child: Row(
        children: values.map((v) {
          final active = v == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onSelect(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                decoration: BoxDecoration(
                  color: active
                      ? (context.isDark ? AppColors.teal : AppColors.tealChip)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: active
                      ? Border.all(color: AppColors.teal.withValues(alpha: 0.6))
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  labelOf(v),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.2,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: active && context.isDark
                        ? Colors.white
                        : context.primaryText,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
