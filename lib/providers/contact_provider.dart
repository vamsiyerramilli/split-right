import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contact.dart';
import '../repositories/contacts_repository.dart';

// ── Repository provider ──────────────────────────────────────────────────────

final contactsRepositoryProvider = Provider<ContactsRepository>((ref) {
  return ContactsRepository();
});

// ── Notifier ─────────────────────────────────────────────────────────────────

class ContactsNotifier extends AsyncNotifier<List<Contact>> {
  ContactsRepository get _repo => ref.read(contactsRepositoryProvider);

  @override
  Future<List<Contact>> build() => _repo.fetchContacts();

  /// Adds a contact and prepends it to the list.
  Future<void> addContact({
    required String? displayName,
    required String? phoneNumber,
  }) async {
    final contact = await _repo.addContact(
      displayName: displayName,
      phoneNumber: phoneNumber,
    );
    state = AsyncData([contact, ...?state.valueOrNull]);
  }

  /// Updates the display name of an existing contact in place.
  Future<void> updateDisplayName({
    required String contactId,
    required String displayName,
  }) async {
    await _repo.updateDisplayName(
      contactId: contactId,
      displayName: displayName,
    );
    final updated = state.valueOrNull?.map((c) {
      if (c.id == contactId) return c.copyWith(displayName: displayName);
      return c;
    }).toList();
    if (updated != null) state = AsyncData(updated);
  }

  /// Updates the phone number of an existing contact in place.
  Future<void> updatePhoneNumber({
    required String contactId,
    required String phoneNumber,
  }) async {
    await _repo.updatePhoneNumber(
      contactId: contactId,
      phoneNumber: phoneNumber,
    );
    final updated = state.valueOrNull?.map((c) {
      if (c.id == contactId) return c.copyWith(phoneNumber: phoneNumber);
      return c;
    }).toList();
    if (updated != null) state = AsyncData(updated);
  }

  /// Removes a contact from the list.
  Future<void> deleteContact(String contactId) async {
    await _repo.deleteContact(contactId);
    final updated =
        state.valueOrNull?.where((c) => c.id != contactId).toList();
    if (updated != null) state = AsyncData(updated);
  }
}

// ── Provider ─────────────────────────────────────────────────────────────────

final contactsProvider =
    AsyncNotifierProvider<ContactsNotifier, List<Contact>>(
  ContactsNotifier.new,
);
