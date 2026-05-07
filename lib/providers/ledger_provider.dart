import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/ledger_entry.dart';
import '../providers/contact_provider.dart';
import '../repositories/ledger_repository.dart';

final ledgerEntriesProvider = FutureProvider<List<LedgerEntry>>((ref) async {
  return LedgerRepository().fetchMyLedgerEntries();
});

final contactLedgerProvider =
    FutureProvider.family<List<LedgerEntry>, String>((ref, contactId) async {
  final contacts = await ref.watch(contactsProvider.future);
  final contact = contacts.where((c) => c.id == contactId).firstOrNull;
  return LedgerRepository().fetchEntriesForContact(
    contactId,
    linkedUserId: contact?.linkedUserId,
  );
});
