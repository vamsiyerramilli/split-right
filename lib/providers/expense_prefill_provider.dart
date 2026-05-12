import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExpensePrefill {
  final String? prefillPersonId;
  final String? prefillTagId;
  const ExpensePrefill({this.prefillPersonId, this.prefillTagId});
}

final expensePrefillProvider = StateProvider<ExpensePrefill?>((ref) => null);
