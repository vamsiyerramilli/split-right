import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SplitRightApp extends ConsumerWidget {
  const SplitRightApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'SplitRight',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF850F)),
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(
          child: Text('SplitRight'),
        ),
      ),
    );
  }
}
