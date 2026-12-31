import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import 'rules_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final prefs = state.notifPrefs;
    final isDark = state.themeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(title: Text(state.tr('settings'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionTitle(context, state.tr('language')),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: Wrap(
              spacing: 8,
              children: AppLanguage.values.map((lang) {
                final active = state.languageCode == lang.code;
                return ChoiceChip(
                  label: Text(lang.displayName),
                  selected: active,
                  selectedColor: AppColors.teal.withValues(alpha: 0.25),
                  onSelected: (_) => state.setLanguage(lang.code),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle(context, 'Görünüş'),
          Container(
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: SwitchListTile(
              title: Text(state.tr('dark_mode')),
              subtitle: Text(
                isDark ? 'Aktivdir' : 'Açıq rejim aktivdir',
                style: TextStyle(color: context.mutedText, fontSize: 12.5),
              ),
              secondary: Icon(
                isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
              ),
              value: isDark,
              onChanged: (v) => state.toggleTheme(v),
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle(context, 'Bildiriş kateqoriyaları'),
          Container(
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Yeni elanlar və xatırlatmalar'),
                  value: prefs.newAnnouncement,
                  onChanged: (v) => state.updateNotifPrefs(
                    prefs.copyWith(newAnnouncement: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Cədvəl dərc edildi / dəyişiklik'),
                  value: prefs.schedulePublished,
                  onChanged: (v) => state.updateNotifPrefs(
                    prefs.copyWith(schedulePublished: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Boş günlər qaldı'),
                  value: prefs.emptySlots,
                  onChanged: (v) => state.updateNotifPrefs(
                    prefs.copyWith(emptySlots: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Toqquşma xəbərdarlıqları'),
                  value: prefs.conflicts,
                  onChanged: (v) => state.updateNotifPrefs(
                    prefs.copyWith(conflicts: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Otaq dəvətləri və giriş sorğuları'),
                  value: prefs.invites,
                  onChanged: (v) => state.updateNotifPrefs(
                    prefs.copyWith(invites: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Növbəyə gələ bilməmə və təkliflər'),
                  value: prefs.absences,
                  onChanged: (v) => state.updateNotifPrefs(
                    prefs.copyWith(absences: v),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Şəxsi mesaj bildirişləri'),
                  value: prefs.directMessages,
                  onChanged: (v) => state.updateNotifPrefs(
                    prefs.copyWith(directMessages: v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _sectionTitle(context, 'Haqqında və Təhlükəsizlik'),
          Container(
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.softBorder),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(state.tr('rules')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RulesScreen()),
                  ),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.security_rounded, color: AppColors.green),
                  title: Text('Təhlükəsizlik və Oflayn keş'),
                  subtitle: Text(
                    'Parollar duzlanmış SHA-256 ilə heşlənir. Məlumatlar oflayn rejimdə cihazda keşlənir.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: context.mutedText,
        ),
      ),
    );
  }
}
