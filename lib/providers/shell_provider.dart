import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Incremented each time the user taps the already-active tab.
/// Primary scroll views listen to this and animate to top.
final tabResetSignalProvider = StateProvider<int>((ref) => 0);
