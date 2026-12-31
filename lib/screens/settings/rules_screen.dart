import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rules = context.watch<AppState>().platformRules.trim();
    return Scaffold(
      appBar: AppBar(title: const Text('Qaydalar')),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: rules.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 56,
                      color: context.mutedText.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Hazırda qaydalar bölməsi boşdur.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: context.primaryText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Qaydalar yalnız sistem Admini tərəfindən əlavə edilə və redaktə oluna bilər.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: context.mutedText,
                      ),
                    ),
                  ],
                ),
              )
            : Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: context.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.softBorder),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    rules,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      color: context.primaryText,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
