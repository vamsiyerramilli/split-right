import '../core/supabase/client.dart';
import '../models/contact.dart';

class ContactsRepository {
  /// Fetches all contacts for the authenticated user, ordered newest first.
  /// The PostgREST join resolves the linked user's name when available.
  Future<List<Contact>> fetchContacts() async {
    final response = await supabase.from('user_contacts').select(
        'id, owner_user_id, linked_user_id, display_name, phone_number, created_at, users!linked_user_id(name)').order(
        'created_at',
        ascending: false);

    return (response as List<dynamic>)
        .map((row) => Contact.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Adds a new contact. At least one of [displayName] or [phoneNumber] must
  /// be non-null and non-empty.
  Future<Contact> addContact({
    required String? displayName,
    required String? phoneNumber,
  }) async {
    final trimmedName =
        displayName != null && displayName.trim().isNotEmpty ? displayName.trim() : null;
    final trimmedPhone =
        phoneNumber != null && phoneNumber.trim().isNotEmpty ? phoneNumber.trim() : null;

    if (trimmedName == null && trimmedPhone == null) {
      throw ArgumentError(
          'At least one of displayName or phoneNumber must be provided.');
    }

    final userId = supabase.auth.currentUser!.id;

    final response = await supabase
        .from('user_contacts')
        .insert({
          'owner_user_id': userId,
          'display_name': trimmedName,
          'phone_number': trimmedPhone,
        })
        .select(
            'id, owner_user_id, linked_user_id, display_name, phone_number, created_at, users!linked_user_id(name)')
        .single();

    return Contact.fromJson(response);
  }

  /// Updates the [displayName] of the contact identified by [contactId].
  Future<void> updateDisplayName({
    required String contactId,
    required String displayName,
  }) async {
    await supabase
        .from('user_contacts')
        .update({'display_name': displayName})
        .eq('id', contactId);
  }

  /// Updates the [phoneNumber] of the contact identified by [contactId].
  Future<void> updatePhoneNumber({
    required String contactId,
    required String phoneNumber,
  }) async {
    await supabase
        .from('user_contacts')
        .update({'phone_number': phoneNumber})
        .eq('id', contactId);
  }

  /// Calls the `link-contact` Edge Function to set [linkedUserId] on the
  /// contact identified by [contactId].
  Future<void> linkContact({
    required String contactId,
    required String linkedUserId,
  }) async {
    await supabase.functions.invoke(
      'link-contact',
      body: {
        'contact_id': contactId,
        'linked_user_id': linkedUserId,
      },
    );
  }

  /// Deletes the contact identified by [contactId].
  Future<void> deleteContact(String contactId) async {
    await supabase.from('user_contacts').delete().eq('id', contactId);
  }
}
