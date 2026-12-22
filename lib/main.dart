import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

import 'core/auth/auth_controller.dart';
import 'core/app_theme.dart';
import 'core/router.dart';
import 'core/env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // En debug no usamos .env para apiBaseUrl (Env devuelve localhost), y en web
  // evita warnings de AssetManifest.json cuando el manifest no está disponible.
  if (kReleaseMode) {
    await dotenv.load(fileName: 'assets/.env');
  }

  // Health check to validate backend connectivity early and provide
  // actionable console messages for common failures (CORS, wrong host, etc.).
  await _checkBackendHealth();

  runApp(const ProviderScope(child: MyApp()));
}

Future<void> _checkBackendHealth() async {
  final dio = Dio(
    BaseOptions(
      baseUrl: Env.apiBaseUrl,
      connectTimeout: const Duration(seconds: 5),
    ),
  );
  try {
    final res = await dio.get('/health');
    // ignore: avoid_print
    print(
      'Backend health OK (${Env.apiBaseUrl}/health) -> status: ${res.statusCode}',
    );
  } on DioException catch (e) {
    // Provide helpful hint messages for debugging common issues
    // ignore: avoid_print
    print('Backend health check FAILED for ${Env.apiBaseUrl}/health');
    // ignore: avoid_print
    print('DioException: type=${e.type} message=${e.message}');

    if (kIsWeb) {
      // On web, this is commonly CORS or the server not reachable.
      // ignore: avoid_print
      print(
        'If you run the app on Web, this error is often caused by CORS, backend down, or wrong API port.',
      );
      // ignore: avoid_print
      print(
        'Verify backend is running and reachable at ${Env.apiBaseUrl}/health, then check CORS settings.',
      );
    } else {
      // On mobile emulators, localhost is different.
      // ignore: avoid_print
      print(
        'If running on Android emulator, ensure backend uses 10.0.2.2 as host or use device IP.',
      );
    }
  } catch (e) {
    // ignore: avoid_print
    print('Unexpected error during backend health check: $e');
  }
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<MyApp> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      ref.read(authControllerProvider.notifier).registerUserActivity();
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(authControllerProvider.notifier).onAppResumed());
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final authController = ref.read(authControllerProvider.notifier);
    const appFontSize = 11.0;
    final baseTheme = ThemeData(
      useMaterial3: true,
      colorScheme: appColorScheme,
      scaffoldBackgroundColor: AppColors.canvas,
      fontFamily: 'Roboto',
    );
    final textTheme = _fixedFontSizeTextTheme(baseTheme.textTheme, appFontSize);
    const appBarColor = AppColors.navy;
    final appBarTitleStyle = textTheme.titleLarge?.copyWith(
      color: Colors.white,
    );
    final appBarToolbarStyle = textTheme.bodyMedium?.copyWith(
      color: Colors.white,
    );
    final theme = baseTheme.copyWith(
      textTheme: textTheme,
      appBarTheme: baseTheme.appBarTheme.copyWith(
        backgroundColor: appBarColor,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        surfaceTintColor: appBarColor,
        toolbarHeight: 64,
        titleTextStyle: appBarTitleStyle,
        toolbarTextStyle: appBarToolbarStyle,
      ),
      tabBarTheme: baseTheme.tabBarTheme.copyWith(
        labelStyle: textTheme.labelLarge,
        unselectedLabelStyle: textTheme.labelLarge,
      ),
      inputDecorationTheme: baseTheme.inputDecorationTheme.copyWith(
        labelStyle: textTheme.bodySmall,
        hintStyle: textTheme.bodySmall,
        filled: true,
        fillColor: Colors.white,
        enabledBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: const OutlineInputBorder(
          borderSide: BorderSide(color: AppColors.navy, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.navy,
          side: const BorderSide(color: AppColors.steel),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.navy),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.navy,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.navy,
        contentTextStyle: TextStyle(color: Colors.white),
      ),
      dataTableTheme: DataTableThemeData(
        dataTextStyle: textTheme.bodySmall,
        headingTextStyle: textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => authController.registerUserActivity(),
      onPointerHover: (_) => authController.registerUserActivity(),
      onPointerSignal: (_) => authController.registerUserActivity(),
      child: MaterialApp.router(
        title: 'IOE',
        debugShowCheckedModeBanner: false,
        routerConfig: router,
        theme: theme,
      ),
    );
  }
}

TextTheme _fixedFontSizeTextTheme(TextTheme base, double size) {
  TextStyle? withSize(TextStyle? style) => style?.copyWith(fontSize: size);
  return base.copyWith(
    displayLarge: withSize(base.displayLarge),
    displayMedium: withSize(base.displayMedium),
    displaySmall: withSize(base.displaySmall),
    headlineLarge: withSize(base.headlineLarge),
    headlineMedium: withSize(base.headlineMedium),
    headlineSmall: withSize(base.headlineSmall),
    titleLarge: withSize(base.titleLarge),
    titleMedium: withSize(base.titleMedium),
    titleSmall: withSize(base.titleSmall),
    bodyLarge: withSize(base.bodyLarge),
    bodyMedium: withSize(base.bodyMedium),
    bodySmall: withSize(base.bodySmall),
    labelLarge: withSize(base.labelLarge),
    labelMedium: withSize(base.labelMedium),
    labelSmall: withSize(base.labelSmall),
  );
}
