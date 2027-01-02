import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/az_dates.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../widgets/common_widgets.dart';
import '../messages/chat_screen.dart';
import '../rooms/room_detail_screen.dart';

/// Central Announcements & Staff-Search Hub (v6):
/// - Edit & Delete by author (all types) or Admin
/// - 1-31 day active duration selector
/// - Audience targeting for text announcements (single room, multi-room, all rooms, public everyone)
/// - Comments panel + Direct Message ("Mesaj göndər") button on text & staff-search announcements
/// - Full filters (search, staff search only, day/night, role chips)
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openTextAnnouncementSheet(
    BuildContext context, {
    Announcement? editing,
  }) {
    final state = context.read<AppState>();
    final titleCtrl = TextEditingController(text: editing?.title ?? '');
    final bodyCtrl = TextEditingController(text: editing?.body ?? '');
    var durationDays = (editing?.durationDays ?? 14).clamp(1, 31);
    var audienceMode = editing?.audienceMode ?? 'publicEveryone';
    final myRooms = state.myRooms();
    String singleRoomId =
        editing?.roomId.isNotEmpty == true
            ? editing!.roomId
            : (myRooms.isNotEmpty ? myRooms.first.id : '');
    final multiRoomIds = Set<String>.from(editing?.targetRoomIds ?? {});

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
                  Text(
                    editing != null ? 'Elanı redaktə et' : 'Yeni mətn elanı',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Başlıq'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: bodyCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Mətn'),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Aktiv qalma müddəti: $durationDays gün (1–31)',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  Slider(
                    value: durationDays.toDouble(),
                    min: 1,
                    max: 31,
                    divisions: 30,
                    label: '$durationDays gün',
                    onChanged: (v) =>
                        setSheet(() => durationDays = v.round()),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Hədəf auditoriya:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _audChip('Hər kəsə açıq', 'publicEveryone', audienceMode,
                          (v) => setSheet(() => audienceMode = v)),
                      _audChip('Bütün otaqlar', 'allRooms', audienceMode,
                          (v) => setSheet(() => audienceMode = v)),
                      if (myRooms.isNotEmpty) ...[
                        _audChip('Bir otaq', 'singleRoom', audienceMode,
                            (v) => setSheet(() => audienceMode = v)),
                        _audChip('Bir neçə otaq', 'multiRoom', audienceMode,
                            (v) => setSheet(() => audienceMode = v)),
                      ],
                    ],
                  ),
                  if (audienceMode == 'singleRoom' && myRooms.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: myRooms.any((r) => r.id == singleRoomId)
                          ? singleRoomId
                          : myRooms.first.id,
                      decoration: const InputDecoration(labelText: 'Otaq seçin'),
                      items: myRooms
                          .map((r) =>
                              DropdownMenuItem(value: r.id, child: Text(r.name)))
                          .toList(),
                      onChanged: (v) =>
                          setSheet(() => singleRoomId = v ?? singleRoomId),
                    ),
                  ],
                  if (audienceMode == 'multiRoom' && myRooms.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: myRooms.map((r) {
                        final sel = multiRoomIds.contains(r.id);
                        return FilterChip(
                          label: Text(r.name),
                          selected: sel,
                          onSelected: (v) => setSheet(() =>
                              v ? multiRoomIds.add(r.id) : multiRoomIds.remove(r.id)),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      if (titleCtrl.text.trim().isEmpty) return;
                      if (editing != null) {
                        state.updateAnnouncement(
                          editing.id,
                          title: titleCtrl.text,
                          body: bodyCtrl.text,
                          durationDays: durationDays,
                          isPermanent: false,
                          audienceMode: audienceMode,
                          targetRoomIds: audienceMode == 'multiRoom'
                              ? multiRoomIds.toList()
                              : const [],
                        );
                      } else {
                        state.createAnnouncement(
                          roomId:
                              audienceMode == 'singleRoom' ? singleRoomId : '',
                          title: titleCtrl.text,
                          body: bodyCtrl.text,
                          durationDays: durationDays,
                          isPermanent: false,
                          audienceMode: audienceMode,
                          targetRoomIds: audienceMode == 'multiRoom'
                              ? multiRoomIds.toList()
                              : const [],
                        );
                      }
                      Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      minimumSize: const Size(double.infinity, 48),
                    ),
                    child: Text(
                      editing != null ? 'Yadda saxla' : 'Elanı yerləşdir',
                      style: const TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w700),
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

  Widget _audChip(
    String label,
    String value,
    String current,
    ValueChanged<String> onTap,
  ) {
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: value == current,
      onSelected: (_) => onTap(value),
    );
  }

  void _openNewStaffSearchSheet(BuildContext context) {
    final state = context.read<AppState>();
    final roleChoices = [...state.roles, if (!state.roles.contains('Fərdi qeyd')) 'Fərdi qeyd'];
    var selectedRole = roleChoices.first;
    final customRoleCtrl = TextEditingController();
    var shiftKind = ShiftKind.day;
    var neededGenerally = false;
    var durationDays = 14;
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
                    children: roleChoices.map((r) {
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
                  const SizedBox(height: 10),
                  Text(
                    'Elanın aktiv qalma müddəti: $durationDays gün (1–31)',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  Slider(
                    value: durationDays.toDouble(),
                    min: 1,
                    max: 31,
                    divisions: 30,
                    label: '$durationDays gün',
                    onChanged: (v) =>
                        setSheet(() => durationDays = v.round()),
                  ),
                  if (myRooms.isNotEmpty) ...[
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
                    const SizedBox(height: 10),
                  ],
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
                        durationDays: durationDays,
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
    final roles = state.roles;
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
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _openNewStaffSearchSheet(context),
                        icon: const Icon(Icons.person_search_rounded, size: 18),
                        label: const Text(
                          'Yeni işçi axtarıram',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.amberCard,
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _openTextAnnouncementSheet(context),
                        icon: const Icon(Icons.campaign_outlined, size: 18),
                        label: const Text(
                          'Mətn elanı',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryBlue,
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                  ],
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
                      ...roles.map(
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
                      final canEdit = state.canEditOrDeleteAnnouncement(ann);
                      return _HubAnnouncementCard(
                        ann: ann,
                        canEdit: canEdit,
                        onEdit: () =>
                            _openTextAnnouncementSheet(context, editing: ann),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _HubAnnouncementCard extends StatefulWidget {
  final Announcement ann;
  final bool canEdit;
  final VoidCallback onEdit;

  const _HubAnnouncementCard({
    required this.ann,
    required this.canEdit,
    required this.onEdit,
  });

  @override
  State<_HubAnnouncementCard> createState() => _HubAnnouncementCardState();
}

class _HubAnnouncementCardState extends State<_HubAnnouncementCard> {
  final _commentCtrl = TextEditingController();
  bool _showComments = false;
  AnnouncementComment? _replyComment;
  String? _replyAuthor;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  String _audienceLabel(Announcement a) {
    switch (a.audienceMode) {
      case 'publicEveryone':
        return 'Hər kəsə açıq';
      case 'allRooms':
        return 'Bütün otaqlar';
      case 'multiRoom':
        return '${a.targetRoomIds.length} otaq';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final ann = widget.ann;
    final author = state.userById(ann.authorId);
    final room = ann.roomId.isNotEmpty ? state.roomById(ann.roomId) : null;
    final isMine = ann.authorId == state.currentUserId;
    final audLabel = _audienceLabel(ann);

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
                size: 34,
                avatar: state.avatarById(author?.avatarId),
                imageBase64: author?.profileImageBase64,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author?.fullName ?? 'İstifadəçi',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      '${room?.name ?? (audLabel.isNotEmpty ? audLabel : 'Ümumi elan')} • ${AzDates.relativeTime(ann.createdAt)}',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: context.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.canEdit)
                PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') widget.onEdit();
                    if (v == 'delete') state.deleteAnnouncement(ann.id);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Redaktə et')),
                    PopupMenuItem(
                      value: 'delete',
                      child:
                          Text('Sil', style: TextStyle(color: AppColors.red)),
                    ),
                  ],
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
              if (ann.staffRole != null && ann.staffRole!.isNotEmpty)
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
                  textColor: ann.staffShiftKind == ShiftKind.night
                      ? AppColors.purple
                      : AppColors.green,
                ),
              if (ann.isPermanent)
                const StatusPill(
                  text: 'Daimi',
                  bgColor: AppColors.tealSurface,
                  textColor: AppColors.teal,
                )
              else if (ann.durationDays != null)
                StatusPill(
                  text: '${ann.durationDays} gün',
                  bgColor: context.isDark
                      ? AppColors.surfaceTintDark
                      : const Color(0xFFEDF1F8),
                  textColor: context.mutedText,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            ann.title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            ann.body,
            style: TextStyle(fontSize: 13.5, color: context.mutedText),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              InkWell(
                onTap: () => setState(() => _showComments = !_showComments),
                child: Row(
                  children: [
                    const Icon(Icons.chat_bubble_outline_rounded,
                        size: 16, color: AppColors.primaryBlue),
                    const SizedBox(width: 5),
                    Text(
                      '${ann.comments.length} rəy',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (!isMine && author != null)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(otherUserId: author.id),
                    ),
                  ),
                  icon: const Icon(Icons.send_outlined, size: 15),
                  label: const Text('Mesaj göndər',
                      style: TextStyle(fontSize: 12)),
                ),
              if (room != null)
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RoomDetailScreen(roomId: room.id),
                    ),
                  ),
                  child:
                      const Text('Otağa keç', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          if (!ann.isMonthlySchedule && !ann.isStaffSearch) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                if (!isMine)
                  OutlinedButton.icon(
                    onPressed: () =>
                        state.toggleAcknowledgeAnnouncement(ann.id),
                    icon: Icon(
                      ann.acknowledgedUserIds.contains(state.currentUserId)
                          ? Icons.check_circle_rounded
                          : Icons.add_rounded,
                      size: 16,
                      color:
                          ann.acknowledgedUserIds.contains(state.currentUserId)
                              ? AppColors.green
                              : AppColors.primaryBlue,
                    ),
                    label: Text(
                      ann.acknowledgedUserIds.contains(state.currentUserId)
                          ? 'Oxudum (+)'
                          : '+ Oxudum',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ann.acknowledgedUserIds
                                .contains(state.currentUserId)
                            ? AppColors.green
                            : AppColors.primaryBlue,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      side: BorderSide(
                        color: ann.acknowledgedUserIds
                                .contains(state.currentUserId)
                            ? AppColors.green
                            : AppColors.primaryBlue,
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 2),
                    ),
                  ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: ann.acknowledgedUserIds.isEmpty
                      ? null
                      : () => showModalBottomSheet(
                            context: context,
                            builder: (bCtx) => SafeArea(
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '+ Oxundu təsdiqi verənlər (${ann.acknowledgedUserIds.length})',
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 10),
                                    Flexible(
                                      child: ListView(
                                        shrinkWrap: true,
                                        children:
                                            ann.acknowledgedUserIds.map((uid) {
                                          final ru = state.userById(uid);
                                          return ListTile(
                                            leading: AvatarBadge(
                                              initials: ru?.initials ?? 'İ',
                                              size: 32,
                                              avatar:
                                                  state.avatarById(ru?.avatarId),
                                            ),
                                            title: Text(ru?.fullName ?? uid),
                                            subtitle: Text(ru?.specialty ?? ''),
                                            trailing: const Icon(
                                              Icons.add_circle_rounded,
                                              color: AppColors.green,
                                              size: 18,
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(
                      '+ ${ann.acknowledgedUserIds.length} nəfər oxudu',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ann.acknowledgedUserIds.isNotEmpty
                            ? AppColors.green
                            : context.mutedText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (_showComments) ...[
            const Divider(height: 16),
            ...ann.comments.map((c) {
              final cu = state.userById(c.authorId);
              final cName = cu?.fullName ?? 'İstifadəçi';
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AvatarBadge(
                      initials: cu?.initials ?? 'İ',
                      size: 24,
                      avatar: state.avatarById(cu?.avatarId),
                      imageBase64: cu?.profileImageBase64,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: context.isDark
                              ? const Color(0xFF141D2E)
                              : const Color(0xFFF3F5FA),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    cName,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () => setState(() {
                                    _replyComment = c;
                                    _replyAuthor = cName;
                                  }),
                                  child: const Text(
                                    'Cavab ver',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primaryBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (c.replyToPreview != null &&
                                c.replyToPreview!.isNotEmpty)
                              Container(
                                margin:
                                    const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.fromLTRB(7, 3, 7, 3),
                                decoration: BoxDecoration(
                                  color: context.tintBlueBg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: const Border(
                                    left: BorderSide(
                                        color: AppColors.primaryBlue, width: 3),
                                  ),
                                ),
                                child: Text(
                                  '${c.replyToAuthorName ?? ''}: ${c.replyToPreview!}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: context.mutedText,
                                  ),
                                ),
                              ),
                            Text(c.body, style: const TextStyle(fontSize: 12.5)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
            if (_replyComment != null)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: context.tintBlueBg,
                  borderRadius: BorderRadius.circular(8),
                  border: const Border(
                    left: BorderSide(color: AppColors.primaryBlue, width: 3),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Cavab (${_replyAuthor ?? ''}): ${_replyComment!.body}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11.5),
                      ),
                    ),
                    InkWell(
                      onTap: () => setState(() {
                        _replyComment = null;
                        _replyAuthor = null;
                      }),
                      child: const Icon(Icons.close_rounded, size: 16),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Sual və ya rəy yazın...',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () {
                    if (_commentCtrl.text.trim().isEmpty) return;
                    state.addComment(
                      ann.id,
                      _commentCtrl.text,
                      replyToId: _replyComment?.id,
                      replyToAuthorName: _replyAuthor,
                      replyToPreview: _replyComment?.body,
                    );
                    _commentCtrl.clear();
                    setState(() {
                      _replyComment = null;
                      _replyAuthor = null;
                    });
                  },
                  icon: const Icon(Icons.send_rounded, size: 18),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
