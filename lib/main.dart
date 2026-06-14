import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/services/metadata_engine_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/main_navigation_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Local Database (Hive)
  await Hive.initFlutter();

  // Initialize Core Services
  await SupabaseService.instance.initialize();
  await MetadataEngineService.instance.initialize();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TugTog',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system, // Adapt to OS configuration
      builder: (context, child) => GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child!,
      ),
      home: const MainNavigationScreen(),
    );
  }
}
