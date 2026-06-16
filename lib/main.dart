import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tugtog/services/supabase_service.dart';
import 'package:tugtog/services/metadata_engine_service.dart';
import 'package:tugtog/services/revenuecat_service.dart';
import 'package:tugtog/theme/app_theme.dart';
import 'package:tugtog/screens/main_navigation_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Local Database (Hive)
  await Hive.initFlutter();

  // Initialize Core Services concurrently
  await Future.wait([
    SupabaseService.instance.initialize(),
    MetadataEngineService.instance.initialize(),
    RevenueCatService.instance.initialize(),
  ]);

  // Sync subscription status on launch
  try {
    await RevenueCatService.instance.checkAndSyncProStatus();
  } catch (_) {}

  // Pre-cache core SVG assets
  try {
    const cdLoader = SvgAssetLoader('assets/svg/cd.svg');
    const vinylLoader = SvgAssetLoader('assets/svg/vinyl.svg');
    await Future.wait([
      svg.cache.putIfAbsent(cdLoader.cacheKey(null), () => cdLoader.loadBytes(null)),
      svg.cache.putIfAbsent(vinylLoader.cacheKey(null), () => vinylLoader.loadBytes(null)),
    ]);
  } catch (e) {
    debugPrint('Error pre-caching SVGs: $e');
  }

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
