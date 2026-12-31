import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../rooms/room_detail_screen.dart';

/// Central Announcements & Staff-Search Hub moved from Rooms to Home.
/// Preserves all fields, selections, and filters for "Yeni işçi axtarıram".
class AnnouncementsHubScreen extends StatefulWidget {
  const AnnouncementsHubScreen({super.key});

  @override
  State<AnnouncementsHubScreen> createState() => _AnnouncementsHubScreenState();
}

class _AnnouncementsHubScreenState extends State<AnnouncementsHubScreen> {
  final _searchCtrl = TextEditingController();
  bool _onlyStaffSearch = false;
  ShiftKind? _shiftFilter;
  String? _roleFilter;

  static const _roles = ['Həkim', 'Tibb bacısı', 'Porter', 'Sanitar'];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNewStaffSearchSheet(BuildContext context) {
    final state = context.read<AppState>();
    const roles = ['Həkim', 'Tibb bacısı', 'Porter', 'Sanitar', 'Fərdi qeyd'];
    var selectedRole = roles.first;
    final customRoleCtrl = TextEditingController();
    var shiftKind = ShiftKind.day;
    var neededGenerally = false;
    final nextMonth = DateTime(DateTime.now().year, DateTime.now().month + 1, 1);
    final year = nextMonth.year;
    final month = nextMonth.month;
    final daysCount = AzDates.daysInMonth(year, month);
    final selectedDays = <int>{};
    final noteCtrl = TextEditingController();
    final myRooms = state.myRooms();
    String selectedRoomId = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              18,
              18,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Yeni işçi axtarıram elanını yerləşdir',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '1. Vəzifə seçimi:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: roles.map((r) {
                      final active = r == selectedRole;
                      return ChoiceChip(
                        label: Text(r),
                        selected: active,
                        selectedColor: AppColors.amberSoft,
                        onSelected: (_) => setSheet(() => selectedRole = r),
                      );
                    }).toList(),
                  ),
                  if (selectedRole == 'Fərdi qeyd') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: customRoleCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Vəzifəni daxil edin...',
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    '2. Növbə rejimi:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: ShiftKind.values.map((k) {
                      final active = k == shiftKind;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: k == ShiftKind.day ? 6 : 0,
                            left: k == ShiftKind.night ? 6 : 0,
                          ),
                          child: ChoiceChip(
                            label: Center(child: Text(k.label)),
                            selected: active,
                            selectedColor: k == ShiftKind.night
                                ? AppColors.purpleSoft
                                : const Color(0xFFDCEAFE),
                            onSelected: (_) => setSheet(() => shiftKind = k),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (myRooms.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedRoomId,
                      decoration: const InputDecoration(
                        labelText: 'Otaq (opsional)',
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Ümumi (bütün istifadəçilər)'),
                        ),
                        ...myRooms.map(
                          (r) => DropdownMenuItem(
                            value: r.id,
                            child: Text(r.name),
                          ),
                        ),
                      ],
                      onChanged: (v) =>
                          setSheet(() => selectedRoomId = v ?? ''),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Text(
                    '3. Müddət / Qrafik:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: neededGenerally,
                    onChanged: (v) =>
                        setSheet(() => neededGenerally = v ?? false),
                    title: const Text(
                      'Ümumiyyətlə növbətçi lazımdır',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (!neededGenerally) ...[
                    Text(
                      '${AzDates.monthYear(year, month)} üzrə günləri seçin:',
                      style: TextStyle(fontSize: 12, color: context.mutedText),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: List.generate(daysCount, (idx) {
                        final d = idx + 1;
                        final active = selectedDays.contains(d);
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => setSheet(() {
                            active
                                ? selectedDays.remove(d)
                                : selectedDays.add(d);
                          }),
                          child: Container(
                            width: 38,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.amberCard
                                  : context.cardBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: active
                                    ? AppColors.amberCard
                                    : context.softBorder,
                              ),
                            ),
                            child: Text(
                              '$d',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color:
                                    active ? Colors.white : context.primaryText,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: '4. Qeyd hissəsi',
                      hintText: 'Əlavə şərtlər, müəssisə və ya əlaqə qeydi...',
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      final roleText = selectedRole == 'Fərdi qeyd'
                          ? (customRoleCtrl.text.trim().isEmpty
                              ? 'Növbətçi'
                              : customRoleCtrl.text.trim())
                          : selectedRole;
                      if (!neededGenerally && selectedDays.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Tarix seçin və ya "Ümumiyyətlə növbətçi lazımdır" işarələyin.'),
                          ),
                        );
                        return;
                      }
                      state.createStaffSearchAnnouncement(
                        roomId: selectedRoomId,
                        role: roleText,
                        shiftKind: shiftKind,
                        neededGenerally: neededGenerally,
                        selectedDays: selectedDays.toList(),
                        targetYear: year,
                        targetMonth: month,
                        note: noteCtrl.text,
                      );
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('İşçi axtarışı elanı yerləşdirildi!'),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.amberCard,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    child: const Text(
                      'Elanı yerləşdir',
                      style:
                          TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final q = _searchCtrl.text.trim().toLowerCase();
    final all = state.baseAnnouncements();
    final filtered = all.where((ann) {
      if (_onlyStaffSearch && !ann.isStaffSearch) return false;
      if (_shiftFilter != null && ann.staffShiftKind != _shiftFilter) {
        return false;
      }
      if (_roleFilter != null && ann.staffRole != _roleFilter) return false;
      if (q.isNotEmpty) {
        final hay =
            '${ann.title} ${ann.body} ${ann.staffRole ?? ''}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Elanlar')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _openNewStaffSearchSheet(context),
                  icon: const Icon(Icons.person_search_rounded, size: 20),
                  label: const Text(
                    'Yeni işçi axtarıram elanını yerləşdir',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.amberCard,
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'Elanlarda axtar...',
                    suffixIcon: q.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {});
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('Yalnız işçi axtarışı'),
                        selected: _onlyStaffSearch,
                        onSelected: (v) => setState(() => _onlyStaffSearch = v),
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('Gündüz'),
                        selected: _shiftFilter == ShiftKind.day,
                        onSelected: (v) => setState(
                          () => _shiftFilter = v ? ShiftKind.day : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('Gecə'),
                        selected: _shiftFilter == ShiftKind.night,
                        onSelected: (v) => setState(
                          () => _shiftFilter = v ? ShiftKind.night : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      ..._roles.map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(
                            label: Text(r),
                            selected: _roleFilter == r,
                            onSelected: (v) =>
                                setState(() => _roleFilter = v ? r : null),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'Uyğun elan tapılmadı.',
                      style: TextStyle(color: context.mutedText),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final ann = filtered[idx];
                      final author = state.userById(ann.authorId);
                      final room =
                          ann.roomId.isNotEmpty ? state.roomById(ann.roomId) : null;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.cardBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: ann.isStaffSearch
                                ? AppColors.amber.withValues(alpha: 0.6)
                                : context.softBorder,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                AvatarBadge(
                                  initials: author?.initials ?? 'İ',
                                  size: 32,
                                  avatar: state.avatarById(author?.avatarId),
                                  imageBase64: author?.profileImageBase64,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        author?.fullName ?? 'İstifadəçi',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        '${room?.name ?? 'Ümumi elan'} • ${AzDates.relativeTime(ann.createdAt)}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: context.mutedText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (room != null)
                                  TextButton(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            RoomDetailScreen(roomId: room.id),
                                      ),
                                    ),
                                    child: const Text('Otağa keç'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                if (ann.isStaffSearch)
                                  const StatusPill(
                                    text: 'İşçi axtarışı',
                                    bgColor: AppColors.amberSoft,
                                    textColor: AppColors.amberCard,
                                  ),
                                if (ann.staffRole != null &&
                                    ann.staffRole!.isNotEmpty)
                                  StatusPill(
                                    text: ann.staffRole!,
                                    bgColor: const Color(0xFFDCEAFE),
                                    textColor: AppColors.primaryBlue,
                                  ),
                                if (ann.staffShiftKind != null)
                                  StatusPill(
                                    text: ann.staffShiftKind!.label,
                                    bgColor: ann.staffShiftKind == ShiftKind.night
                                        ? AppColors.purpleSoft
                                        : AppColors.greenSoft,
                                    textColor:
                                        ann.staffShiftKind == ShiftKind.night
                                            ? AppColors.purple
                                            : AppColors.green,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              ann.title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              ann.body,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: context.mutedText,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
