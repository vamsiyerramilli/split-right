import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ledger_entry.dart';
import '../repositories/ledger_repository.dart';

final ledgerEntriesProvider = FutureProvider<List<LedgerEntry>>((ref) async {
  return LedgerRepository().fetchMyLedgerEntries();
});

final contactLedgerProvider =
    FutureProvider.family<List<LedgerEntry>, String>((ref, contactId) async {
  return LedgerRepository().fetchEntriesForContact(contactId);
});
