import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../settings/rules_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _customSpecCtrl = TextEditingController();

  String? _selectedSpecialty;
  bool _obscurePass = true;
  bool _obscureConfirm = false;
  bool _agreeRules = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    _customSpecCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    if (!_agreeRules) {
      setState(() => _error = 'Davam etmək üçün Qaydalarla razılaşmalısınız.');
      return;
    }
    final emailVal = _emailCtrl.text.trim().toLowerCase();
    if (emailVal.isEmpty || !emailVal.contains('@') || !emailVal.contains('.')) {
      setState(() => _error =
          'Qeydiyyat üçün düzgün Gmail ünvanı daxil edilməsi məcburidir.');
      return;
    }
    final spec = _selectedSpecialty == 'Digər'
        ? _customSpecCtrl.text.trim()
        : (_selectedSpecialty ?? '').trim();
    if (spec.isEmpty) {
      setState(() =>
          _error = 'Vəzifə / ixtisas seçimi məcburidir. Zəhmət olmasa seçin.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await context.read<AppState>().registerAsync(
          firstName: _firstCtrl.text,
          lastName: _lastCtrl.text,
          email: emailVal,
          password: _passCtrl.text,
          confirmPassword: _confirmCtrl.text,
          specialty: spec,
        );
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _loading = false;
        _error = err;
      });
      return;
    }
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cardBg,
      appBar: AppBar(
        backgroundColor: context.cardBg,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Qeydiyyat'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label('Ad'),
              TextField(
                controller: _firstCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.person_outline_rounded),
                  hintText: 'Adınız',
                ),
              ),
              const SizedBox(height: 14),
              _label('Soyad'),
              TextField(
                controller: _lastCtrl,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.person_outline_rounded),
                  hintText: 'Soyadınız',
                ),
              ),
              const SizedBox(height: 14),
              _label('Gmail ünvanı *'),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                  hintText: 'ad@gmail.com',
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Təsdiq kodu (ikincili doğrulama) hələlik tələb olunmur — qeydiyyatdan dərhal sonra tətbiqə daxil ola bilərsiniz.',
                style: TextStyle(fontSize: 11.5, color: context.mutedText),
              ),
              const SizedBox(height: 14),
              _label('Parol'),
              TextField(
                controller: _passCtrl,
                obscureText: _obscurePass,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  hintText: 'Parol yaradın',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePass
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () => setState(() => _obscurePass = !_obscurePass),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _label('Parolu təsdiqlə'),
              TextField(
                controller: _confirmCtrl,
                obscureText: _obscureConfirm,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  hintText: 'Parolu təkrar edin',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirm
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _obscureConfirm = !_obscureConfirm),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _label('Vəzifə / İxtisas *'),
              Builder(
                builder: (context) {
                  final roleList = context.watch<AppState>().roles;
                  final effectiveRoles = List<String>.from(roleList);
                  if (!effectiveRoles.contains('Digər')) {
                    effectiveRoles.add('Digər');
                  }
                  final currentVal = effectiveRoles.contains(_selectedSpecialty)
                      ? _selectedSpecialty
                      : null;
                  return DropdownButtonFormField<String>(
                    initialValue: currentVal,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.school_outlined),
                      hintText: 'Vəzifəni seçin (məcburi)',
                    ),
                    items: effectiveRoles
                        .map(
                          (s) => DropdownMenuItem(value: s, child: Text(s)),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedSpecialty = v),
                  );
                },
              ),
              if (_selectedSpecialty == 'Digər') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _customSpecCtrl,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.edit_note_rounded),
                    hintText: 'İxtisasınızı qeyd edin',
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: _agreeRules,
                      activeColor: AppColors.tealBright,
                      onChanged: (v) => setState(() => _agreeRules = v ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RulesScreen()),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Qaydalarla razıyam',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: context.primaryText,
                            ),
                          ),
                          Text(
                            'İstifadə qaydaları və Şərtlərlə razıyam.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.mutedText,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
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
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: _loading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.tealBright,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Qeydiyyatdan Keç',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Hesabınız var? ',
                    style: TextStyle(color: context.mutedText, fontSize: 13.5),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Daxil olun',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: context.primaryText,
        ),
      ),
    );
  }
}
