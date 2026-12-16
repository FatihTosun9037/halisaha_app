import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalCupertinoLocalizations, GlobalMaterialLocalizations;
import 'package:material_ui/material_ui.dart';

import 'auth/auth_gate.dart';
import 'navigation/app_navigator.dart';
import 'data/repository_exception.dart';
import 'screens/main_navigation.dart';
import 'screens/splash_screen.dart';
import 'supabase/supabase_config.dart';
import 'theme/app_theme.dart';

class HalisahaApp extends StatefulWidget {
  const HalisahaApp({super.key});

  @override
  State<HalisahaApp> createState() => _HalisahaAppState();
}

class _HalisahaAppState extends State<HalisahaApp> {
  final _splashFinished = Completer<void>();
  final _loadProgress = ValueNotifier<double>(0.08);
  bool _showSplash = true;
  Object? _bootError;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _loadProgress.dispose();
    super.dispose();
  }

  void _raiseProgress(double value) {
    if (!mounted || _loadProgress.value >= value) return;
    _loadProgress.value = value;
  }

  // Android runs Dart on the platform thread, so the first frame can reach the
  // screen seconds after main(). Timing the splash from that frame keeps it
  // from expiring before it is ever shown.
  Future<void> _boot() async {
    final supabaseReady = SupabaseConfig.initialize().timeout(
      const Duration(seconds: 8),
    );
    unawaited(
      supabaseReady.then((_) {
        _raiseProgress(0.8);
      }, onError: (_) {}),
    );
    await firstFrameShown();
    _raiseProgress(0.36);
    try {
      await Future.wait([
        supabaseReady,
        _splashFinished.future.timeout(
          const Duration(seconds: 8),
          onTimeout: () {},
        ),
      ]);
    } on TimeoutException {
      _bootError = connectionErrorMessage;
    } catch (error) {
      _bootError = userVisibleError(error);
    }
    _raiseProgress(1);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (mounted) setState(() => _showSplash = false);
  }

  void _onSplashFinished() {
    if (!_splashFinished.isCompleted) _splashFinished.complete();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'Halı Saha Kampüsü',
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 1400),
        switchInCurve: Curves.easeInOutCubic,
        switchOutCurve: Curves.easeInOutCubic,
        child: _showSplash
            ? SplashScreen(
                key: const ValueKey('splash'),
                onFinished: _onSplashFinished,
                progress: _loadProgress,
              )
            : _bootError == null
            ? const AuthGate(
                key: ValueKey('app'),
                authenticatedChild: MainNavigation(),
              )
            : _BootError(key: const ValueKey('error'), message: '$_bootError'),
      ),
    );
  }
}

class _BootError extends StatelessWidget {
  const _BootError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(message, textAlign: TextAlign.center),
          
        ),
      ),
    );
  }
}
