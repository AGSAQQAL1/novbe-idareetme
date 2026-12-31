import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';
import 'state/app_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState()..init(),
      child: const NovbeApp(),
    ),
  );
}

class NovbeApp extends StatelessWidget {
  const NovbeApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: 'Növbə İdarəetmə',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: state.themeMode,
      home: !state.initialized
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : state.currentUser == null
              ? const LoginScreen()
              : const MainShell(),
    );
  }
}
