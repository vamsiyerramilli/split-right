import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/router.dart';
import 'providers/theme_provider.dart';

class SplitRightApp extends ConsumerWidget {
  const SplitRightApp({super.key});

  static const _primary = Color(0xFFFF850F);
  static const _cream = Color(0xFFFFF8F0);
  static const _dark = Color(0xFF1A1A1A);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'SplitRight',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _primary,
          brightness: Brightness.light,
        ).copyWith(surface: _cream),
        scaffoldBackgroundColor: _cream,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _primary,
          brightness: Brightness.dark,
        ).copyWith(surface: const Color(0xFF2A2A2A)),
        scaffoldBackgroundColor: _dark,
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
