import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/router.dart';
import 'core/theme/theme.dart';
import 'providers/theme_provider.dart';

class SplitRightApp extends ConsumerWidget {
  const SplitRightApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Determine if dark mode is active
    final isDark = themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    final backgroundDecoration = isDark
        ? const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.8, -0.9),
              radius: 1.4,
              colors: [
                Color(0xFF2A1F3D), // slightly lighter purple at origin
                Color(0xFF1E1529), // deep brand purple fills the rest
              ],
              stops: [0.0, 0.55],
            ),
          )
        : const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0.8, -0.9),
              radius: 1.4,
              colors: [
                Color(0xFFF0EBF8), // light lavender tint at origin
                Color(0xFFF9F2D0), // cream fills the rest
              ],
              stops: [0.0, 0.55],
            ),
          );

    return DecoratedBox(
      decoration: backgroundDecoration,
      child: MaterialApp.router(
        title: 'SplitRight',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primary,
            brightness: Brightness.light,
          ).copyWith(
            surface: AppColors.surface,
            onSurface: AppColors.generalText,
          ),
          scaffoldBackgroundColor: Colors.transparent,
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
          ),
          navigationBarTheme: const NavigationBarThemeData(
            indicatorColor: AppColors.highlights,
          ),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.darkPrimary,
            brightness: Brightness.dark,
          ).copyWith(
            surface: AppColors.darkSurface,
            primary: AppColors.darkPrimary,
          ),
          scaffoldBackgroundColor: Colors.transparent,
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
          ),
          navigationBarTheme: const NavigationBarThemeData(
            indicatorColor: AppColors.darkHighlights,
          ),
          useMaterial3: true,
        ),
        routerConfig: router,
      ),
    );
  }
}
