import '../core/supabase/client.dart';
import '../models/balance_summary.dart';
import '../models/contact.dart';
import '../models/ledger_entry.dart';

class LedgerRepository {
  /// All ledger entries where the current user is payer or participant.
  /// Ordered newest-first. Joins expense title for display.
  Future<List<LedgerEntry>> fetchMyLedgerEntries() async {
    final myId = supabase.auth.currentUser!.id;
    final rows = await supabase
        .from('ledger_entries')
        .select('*, expenses(title, tag_id)')
        .or('from_user_id.eq.$myId,to_user_id.eq.$myId')
        .order('recorded_at', ascending: false);
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(LedgerEntry.fromJson)
        .toList();
  }

  /// Ledger entries between the current user and a specific contact.
  Future<List<LedgerEntry>> fetchEntriesForContact(String contactId) async {
    final myId = supabase.auth.currentUser!.id;
    final rows = await supabase
        .from('ledger_entries')
        .select('*, expenses(title, tag_id)')
        .or(
          'and(from_contact_id.eq.$contactId,to_user_id.eq.$myId),'
          'and(from_user_id.eq.$myId,to_contact_id.eq.$contactId)',
        )
        .order('recorded_at', ascending: false);
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(LedgerEntry.fromJson)
        .toList();
  }

  /// Computes per-person net balances from a list of ledger entries.
  ///
  /// Positive net = that person owes me. Negative = I owe them.
  /// Entries with all types (split, reversal, settlement, write_off) are
  /// treated uniformly — direction of from/to determines sign.
  static List<BalanceSummary> computeBalances(
    List<LedgerEntry> entries,
    String myUserId,
    List<Contact> contacts,
  ) {
    final Map<String, double> contactNet = {};
    final Map<String, double> userNet = {};

    for (final e in entries) {
      if (e.toUserId == myUserId) {
        // from-party owes me
        if (e.fromContactId != null) {
          contactNet[e.fromContactId!] = (contactNet[e.fromContactId!] ?? 0) + e.amount;
        } else if (e.fromUserId != null) {
          userNet[e.fromUserId!] = (userNet[e.fromUserId!] ?? 0) + e.amount;
        }
      } else if (e.fromUserId == myUserId) {
        // I owe to-party
        if (e.toContactId != null) {
          contactNet[e.toContactId!] = (contactNet[e.toContactId!] ?? 0) - e.amount;
        } else if (e.toUserId != null) {
          userNet[e.toUserId!] = (userNet[e.toUserId!] ?? 0) - e.amount;
        }
      }
    }

    final contactById = {for (final c in contacts) c.id: c};
    final linkedContactByUserId = {
      for (final c in contacts)
        if (c.linkedUserId != null) c.linkedUserId!: c,
    };
    final summaries = <BalanceSummary>[];

    for (final kv in contactNet.entries) {
      if (kv.value.abs() < 0.01) continue;
      final contact = contactById[kv.key];
      summaries.add(BalanceSummary(
        contactId: kv.key,
        displayName: contact?.resolvedName ?? 'Unknown',
        netBalance: kv.value,
      ));
    }

    for (final kv in userNet.entries) {
      if (kv.value.abs() < 0.01) continue;
      final contact = linkedContactByUserId[kv.key];
      summaries.add(BalanceSummary(
        userId: kv.key,
        contactId: contact?.id,
        displayName: contact?.resolvedName ?? 'Unknown user',
        netBalance: kv.value,
      ));
    }

    summaries.sort((a, b) => b.absBalance.compareTo(a.absBalance));
    return summaries;
  }

  /// Net balance per tag (tagId → amount). Positive = owed to me within that tag.
  static Map<String, double> computeTagBalances(
    List<LedgerEntry> entries,
    String myUserId,
  ) {
    final Map<String, double> tagNet = {};
    for (final e in entries) {
      if (e.expenseTagId == null) continue;
      final tag = e.expenseTagId!;
      if (e.toUserId == myUserId) {
        tagNet[tag] = (tagNet[tag] ?? 0) + e.amount;
      } else if (e.fromUserId == myUserId) {
        tagNet[tag] = (tagNet[tag] ?? 0) - e.amount;
      }
    }
    // Drop zero balances
    tagNet.removeWhere((_, v) => v.abs() < 0.01);
    return tagNet;
  }
}
