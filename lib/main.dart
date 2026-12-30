import 'package:edtug/debug/emulator_setup.dart';
import 'package:edtug/firebase_options.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/providers/settings_provider.dart';
import 'package:edtug/screens/root_gate.dart';
import 'package:edtug/theme/app_theme.dart';
import 'package:edtug/widgets/auth_retry.dart';
import 'package:edtug/widgets/orientation_lock.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rive/rive.dart' as rive;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Starts Rive's native engine once, before any animation is shown.
  await rive.RiveNative.init();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await connectToEmulators(); // debug only; does nothing unless switched on
  debugPrint('Firebase connected: ${Firebase.app().options.projectId}');
  await AppOrientation.portrait();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<String>>(uidProvider, (_, next) {
      next.whenOrNull(
        data: (uid) => debugPrint('Auth: signed in as $uid'),
        error: (e, _) => debugPrint('Auth: sign-in failed: $e'),
      );
    });
    ref.listen<AsyncValue<void>>(profileSyncProvider, (_, next) {
      next.whenOrNull(error: (e, _) => debugPrint('Profile: sync failed: $e'));
    });
    ref.listen<AsyncValue<void>>(progressSyncProvider, (_, next) {
      next.whenOrNull(error: (e, _) => debugPrint('Progress: sync failed: $e'));
    });
    final reduceMotion = ref.watch(
      settingsProvider.select((s) => s.reduceMotion),
    );
    return MaterialApp(
      title: 'EDTug',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            // The app's own "Reduce motion" switch, on top of the phone's.
            disableAnimations: mq.disableAnimations || reduceMotion,
            textScaler: mq.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
            ),
          ),
          child: child!,
        );
      },
      home: const AuthRetry(child: RootGate()),
    );
  }
}
