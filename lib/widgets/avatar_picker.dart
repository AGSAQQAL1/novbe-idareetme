import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'common_widgets.dart';

/// Opens the unified Medical Avatar Library picker for either profiles or rooms.
Future<MedicalAvatar?> showMedicalAvatarPicker(
  BuildContext context, {
  String? selectedAvatarId,
  required bool forProfile,
}) {
  return showModalBottomSheet<MedicalAvatar>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final state = ctx.watch<AppState>();
      final avatars = state.avatarLibrary
          .where((a) => forProfile ? a.forProfiles : a.forRooms)
          .toList();

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                state.tr('avatar_library'),
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              if (avatars.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Avatar kitabxanası boşdur.'),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: GridView.builder(
                    shrinkWrap: true,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.85,
                    ),
                    itemCount: avatars.length,
                    itemBuilder: (_, idx) {
                      final av = avatars[idx];
                      final selected = av.id == selectedAvatarId;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(ctx, av),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? AppColors.teal
                                  : Colors.transparent,
                              width: 2,
                            ),
                            color: selected
                                ? AppColors.teal.withValues(alpha: 0.08)
                                : Colors.transparent,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              forProfile
                                  ? AvatarBadge(
                                      initials: '',
                                      size: 46,
                                      avatar: av,
                                    )
                                  : RoomIconTile(
                                      iconKey: av.iconKey,
                                      size: 46,
                                      avatar: av,
                                    ),
                              const SizedBox(height: 5),
                              Text(
                                av.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
