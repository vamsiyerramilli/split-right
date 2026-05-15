import 'dart:math' show min;

import '../core/supabase/client.dart';
import '../models/balance_summary.dart';
import '../models/contact.dart';
import '../models/expense_share.dart';
import '../models/ledger_entry.dart';
import '../models/share_with_context.dart';
import '../models/tag_member_balance.dart';

class LedgerRepository {
  /// All ledger entries where the current user is payer or participant.
  /// Ordered newest-first. Joins expense title for display.
  Future<List<LedgerEntry>> fetchMyLedgerEntries() async {
    final myId = supabase.auth.currentUser!.id;
    final rows = await supabase
        .from('ledger_entries')
        .select('*, expenses(title, tag_id, tags(name))')
        .or('from_user_id.eq.$myId,to_user_id.eq.$myId')
        .order('recorded_at', ascending: false);
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(LedgerEntry.fromJson)
        .toList();
  }

  /// Ledger entries between the current user and a contact.
  /// Pass [linkedUserId] if the contact has registered — entries may use
  /// either the contact-ID or user-ID columns depending on when they were created.
  Future<List<LedgerEntry>> fetchEntriesForContact(
    String contactId, {
    String? linkedUserId,
  }) async {
    final myId = supabase.auth.currentUser!.id;
    final clauses = <String>[
      'and(from_contact_id.eq.$contactId,to_user_id.eq.$myId)',
      'and(from_user_id.eq.$myId,to_contact_id.eq.$contactId)',
    ];
    if (linkedUserId != null) {
      clauses.addAll([
        'and(from_user_id.eq.$linkedUserId,to_user_id.eq.$myId)',
        'and(from_user_id.eq.$myId,to_user_id.eq.$linkedUserId)',
      ]);
    }
    final rows = await supabase
        .from('ledger_entries')
        .select('*, expenses(title, tag_id, tags(name))')
        .or(clauses.join(','))
        .order('recorded_at', ascending: false);
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(LedgerEntry.fromJson)
        .toList();
  }

  /// Computes per-person net balances from a list of ledger entries.
  ///
  /// Positive net = that person owes me. Negative = I owe them.
  ///
  /// Uses share_id-based deduplication: expense_reversal entries are skipped
  /// entirely; expense_split entries whose share_id appears in any reversal are
  /// also skipped. This makes the computation resilient to duplicate reversals
  /// (e.g. from a double-submit on edit/delete) — one reversal or many for the
  /// same share all produce the same result.
  static List<BalanceSummary> computeBalances(
    List<LedgerEntry> entries,
    String myUserId,
    List<Contact> contacts,
  ) {
    final reversedShareIds = entries
        .where((e) => e.entryType == 'expense_reversal' && e.expenseShareId != null)
        .map((e) => e.expenseShareId!)
        .toSet();

    final Map<String, double> contactNet = {};
    final Map<String, double> userNet = {};

    for (final e in entries) {
      // Skip all reversal entries — effect captured by skipping reversed splits.
      if (e.entryType == 'expense_reversal') continue;
      // Skip splits that have been reversed.
      if (e.entryType == 'expense_split' &&
          e.expenseShareId != null &&
          reversedShareIds.contains(e.expenseShareId)) {
        continue;
      }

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
  ///
  /// Uses per-person pro-rating so settlements (which carry no tag) are reflected:
  ///   tag_contribution = gross_tag_amount × (net_balance / gross_total)
  /// This ensures a fully-settled person contributes zero to every tag balance,
  /// and partial settlements distribute proportionally across all their tags.
  ///
  /// Also uses share_id-based deduplication (same as computeBalances) so
  /// duplicate reversal entries do not corrupt tag balances.
  static Map<String, double> computeTagBalances(
    List<LedgerEntry> entries,
    String myUserId,
  ) {
    final reversedShareIds = entries
        .where((e) => e.entryType == 'expense_reversal' && e.expenseShareId != null)
        .map((e) => e.expenseShareId!)
        .toSet();

    // party_key → tag_id → signed gross (non-reversed expense_splits only)
    final Map<String, Map<String, double>> partyTagGross = {};
    // party_key → total signed gross across all tags + untagged
    final Map<String, double> partyGrossTotal = {};
    // party_key → net signed balance (non-reversed splits + settlements)
    final Map<String, double> partyNetBalance = {};

    for (final e in entries) {
      if (e.entryType == 'expense_reversal') continue;
      if (e.entryType == 'expense_split' &&
          e.expenseShareId != null &&
          reversedShareIds.contains(e.expenseShareId)) {
        continue;
      }

      String? partyKey;
      final double signedAmount;

      if (e.toUserId == myUserId) {
        signedAmount = e.amount;
        if (e.fromUserId != null) {
          partyKey = 'u:${e.fromUserId}';
        } else if (e.fromContactId != null) {
          partyKey = 'c:${e.fromContactId}';
        }
      } else if (e.fromUserId == myUserId) {
        signedAmount = -e.amount;
        if (e.toUserId != null) {
          partyKey = 'u:${e.toUserId}';
        } else if (e.toContactId != null) {
          partyKey = 'c:${e.toContactId}';
        }
      } else {
        continue;
      }

      if (partyKey == null) continue;

      partyNetBalance[partyKey] = (partyNetBalance[partyKey] ?? 0) + signedAmount;

      // Only expense_splits (reversals already skipped) contribute to gross.
      if (e.entryType == 'expense_split') {
        partyGrossTotal[partyKey] = (partyGrossTotal[partyKey] ?? 0) + signedAmount;
        if (e.expenseTagId != null) {
          partyTagGross[partyKey] ??= {};
          partyTagGross[partyKey]![e.expenseTagId!] =
              (partyTagGross[partyKey]![e.expenseTagId!] ?? 0) + signedAmount;
        }
      }
    }

    final Map<String, double> tagNet = {};
    for (final partyKey in partyTagGross.keys) {
      final grossTotal = partyGrossTotal[partyKey] ?? 0;
      if (grossTotal.abs() < 0.01) continue;
      final settlementRatio = (partyNetBalance[partyKey] ?? 0) / grossTotal;
      for (final kv in partyTagGross[partyKey]!.entries) {
        tagNet[kv.key] = (tagNet[kv.key] ?? 0) + kv.value * settlementRatio;
      }
    }

    tagNet.removeWhere((_, v) => v.abs() < 0.01);
    return tagNet;
  }

  /// Per-person pro-rated balance within a specific tag.
  ///
  /// Uses the same pro-rating formula as [computeTagBalances] but returns
  /// each person's individual contribution for [tagId] instead of a per-tag sum.
  static List<TagMemberBalance> computeTagMemberBalances(
    List<LedgerEntry> entries,
    String myUserId,
    String tagId,
    List<Contact> contacts,
  ) {
    final reversedShareIds = entries
        .where((e) => e.entryType == 'expense_reversal' && e.expenseShareId != null)
        .map((e) => e.expenseShareId!)
        .toSet();

    final Map<String, double> partyTagGross = {};
    final Map<String, double> partyGrossTotal = {};
    final Map<String, double> partyNetBalance = {};

    for (final e in entries) {
      if (e.entryType == 'expense_reversal') continue;
      if (e.entryType == 'expense_split' &&
          e.expenseShareId != null &&
          reversedShareIds.contains(e.expenseShareId)) {
        continue;
      }

      String? partyKey;
      final double signedAmount;

      if (e.toUserId == myUserId) {
        signedAmount = e.amount;
        if (e.fromUserId != null) {
          partyKey = 'u:${e.fromUserId}';
        } else if (e.fromContactId != null) {
          partyKey = 'c:${e.fromContactId}';
        }
      } else if (e.fromUserId == myUserId) {
        signedAmount = -e.amount;
        if (e.toUserId != null) {
          partyKey = 'u:${e.toUserId}';
        } else if (e.toContactId != null) {
          partyKey = 'c:${e.toContactId}';
        }
      } else {
        continue;
      }

      if (partyKey == null) continue;

      partyNetBalance[partyKey] = (partyNetBalance[partyKey] ?? 0) + signedAmount;

      if (e.entryType == 'expense_split') {
        partyGrossTotal[partyKey] = (partyGrossTotal[partyKey] ?? 0) + signedAmount;
        if (e.expenseTagId == tagId) {
          partyTagGross[partyKey] = (partyTagGross[partyKey] ?? 0) + signedAmount;
        }
      }
    }

    final contactById = {for (final c in contacts) c.id: c};
    final linkedContactByUserId = {
      for (final c in contacts)
        if (c.linkedUserId != null) c.linkedUserId!: c,
    };

    final result = <TagMemberBalance>[];

    for (final kv in partyTagGross.entries) {
      final grossTotal = partyGrossTotal[kv.key] ?? 0;
      if (grossTotal.abs() < 0.01) continue;

      final settlementRatio = (partyNetBalance[kv.key] ?? 0) / grossTotal;
      final netTagAmount = kv.value * settlementRatio;
      if (netTagAmount.abs() < 0.01) continue;

      String? contactId, userId;
      String displayName;

      if (kv.key.startsWith('c:')) {
        contactId = kv.key.substring(2);
        displayName = contactById[contactId]?.resolvedName ?? 'Unknown';
      } else {
        userId = kv.key.substring(2);
        final contact = linkedContactByUserId[userId];
        contactId = contact?.id;
        displayName = contact?.resolvedName ?? 'Unknown user';
      }

      result.add(TagMemberBalance(
        contactId: contactId,
        userId: userId,
        displayName: displayName,
        netBalance: netTagAmount,
      ));
    }

    result.sort((a, b) => b.absBalance.compareTo(a.absBalance));
    return result;
  }

  // ── Share-based fetch ─────────────────────────────────────────────────────

  /// Fetches all non-deleted expense shares visible to the current user:
  ///   - shares in expenses the user paid (they are the creditor)
  ///   - shares where the user is the participant (they are the debtor)
  /// Deduplicates by share ID (a share can appear in both if the user paid
  /// and also has their own share in the same expense).
  Future<List<ShareWithContext>> fetchMySharesWithContext() async {
    final myId = supabase.auth.currentUser!.id;

    // Step 1: expense IDs for expenses I paid
    final expRows = await supabase
        .from('expenses')
        .select('id')
        .eq('paid_by_user_id', myId)
        .isFilter('deleted_at', null);
    final myExpenseIds = (expRows as List)
        .cast<Map<String, dynamic>>()
        .map((r) => r['id'] as String)
        .toList();

    const sel =
        'id, expense_id, user_id, contact_id, share_amount, settled_amount, '
        'expenses!inner(expense_date, paid_by_user_id, paid_by_contact_id, tag_id)';

    // Step 2: all shares in expenses I paid
    final creditorRows = myExpenseIds.isEmpty
        ? <Map<String, dynamic>>[]
        : ((await supabase
                .from('expense_shares')
                .select(sel)
                .inFilter('expense_id', myExpenseIds)
                .isFilter('deleted_at', null)) as List)
            .cast<Map<String, dynamic>>();

    // Step 3: shares where I am the participant
    final participantRows = ((await supabase
                .from('expense_shares')
                .select(sel)
                .eq('user_id', myId)
                .isFilter('deleted_at', null)) as List)
        .cast<Map<String, dynamic>>();

    // Step 4: deduplicate and parse
    final seen = <String>{};
    final all = <ShareWithContext>[];
    for (final row in [...creditorRows, ...participantRows]) {
      final id = row['id'] as String;
      if (seen.add(id)) all.add(ShareWithContext.fromJson(row));
    }
    return all;
  }

  // ── FIFO settlement ────────────────────────────────────────────────────────

  /// Distributes [amount] FIFO across [shares] (must be pre-sorted oldest first).
  ///
  /// Returns a map of share_id → new settled_amount for every share that
  /// receives a payment. Shares not in the result are unchanged.
  /// Overpayment beyond the last share is silently absorbed.
  static Map<String, double> applyFifo(
    List<ExpenseShare> shares,
    double amount,
  ) {
    final updates = <String, double>{};
    var remaining = amount;

    for (final share in shares) {
      if (remaining < 0.01) break;
      final available = share.outstanding;
      if (available < 0.01) continue; // already fully settled

      final apply = min(remaining, available);
      updates[share.id] = share.settledAmount + apply;
      remaining -= apply;
    }

    return updates;
  }

  // ── Share-based balance computation ───────────────────────────────────────
  // These replace the ledger-entry-based compute* methods.
  // Input is a list of ShareWithContext (share + expense payer + tag).
  // No reversal dedup or pro-rating needed — settled_amount is the source of truth.

  /// Per-person net balance from shares.
  /// Positive = they owe me. Negative = I owe them.
  /// Also populates [BalanceSummary.oldestShareDate] with the oldest
  /// outstanding expense date for each active person.
  static List<BalanceSummary> computeBalancesFromShares(
    List<ShareWithContext> shares,
    String myUserId,
    List<Contact> contacts,
  ) {
    final Map<String, double> contactNet = {};
    final Map<String, double> userNet = {};
    final Map<String, DateTime> contactOldest = {};
    final Map<String, DateTime> userOldest = {};

    for (final s in shares) {
      final outstanding = s.outstanding;
      if (outstanding < 0.01) continue;

      if (s.payerUserId == myUserId) {
        // Participant owes me.
        if (s.participantContactId != null) {
          final id = s.participantContactId!;
          contactNet[id] = (contactNet[id] ?? 0) + outstanding;
          if (contactOldest[id] == null ||
              s.expenseDate.isBefore(contactOldest[id]!)) {
            contactOldest[id] = s.expenseDate;
          }
        } else if (s.participantUserId != null &&
            s.participantUserId != myUserId) {
          final id = s.participantUserId!;
          userNet[id] = (userNet[id] ?? 0) + outstanding;
          if (userOldest[id] == null ||
              s.expenseDate.isBefore(userOldest[id]!)) {
            userOldest[id] = s.expenseDate;
          }
        }
      } else if (s.participantUserId == myUserId) {
        // I owe the payer.
        if (s.payerContactId != null) {
          final id = s.payerContactId!;
          contactNet[id] = (contactNet[id] ?? 0) - outstanding;
          if (contactOldest[id] == null ||
              s.expenseDate.isBefore(contactOldest[id]!)) {
            contactOldest[id] = s.expenseDate;
          }
        } else if (s.payerUserId != null) {
          final id = s.payerUserId!;
          userNet[id] = (userNet[id] ?? 0) - outstanding;
          if (userOldest[id] == null ||
              s.expenseDate.isBefore(userOldest[id]!)) {
            userOldest[id] = s.expenseDate;
          }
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
        oldestShareDate: contactOldest[kv.key],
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
        oldestShareDate: userOldest[kv.key],
      ));
    }

    summaries.sort((a, b) => b.absBalance.compareTo(a.absBalance));
    return summaries;
  }

  /// People who appear in any share but whose net outstanding is < 0.01 —
  /// i.e. fully settled contacts/users.
  ///
  /// Active people (returned by [computeBalancesFromShares]) are excluded.
  static List<BalanceSummary> computeSettledBalancesFromShares(
    List<ShareWithContext> shares,
    String myUserId,
    List<Contact> contacts,
  ) {
    // Collect all contact/user IDs seen in any share involving me.
    final Set<String> allContactIds = {};
    final Set<String> allUserIds = {};

    for (final s in shares) {
      if (s.payerUserId == myUserId) {
        if (s.participantContactId != null) {
          allContactIds.add(s.participantContactId!);
        } else if (s.participantUserId != null &&
            s.participantUserId != myUserId) {
          allUserIds.add(s.participantUserId!);
        }
      } else if (s.participantUserId == myUserId) {
        if (s.payerContactId != null) {
          allContactIds.add(s.payerContactId!);
        } else if (s.payerUserId != null) {
          allUserIds.add(s.payerUserId!);
        }
      }
    }

    // Compute net outstanding for all seen people.
    final Map<String, double> contactNet = {};
    final Map<String, double> userNet = {};

    for (final s in shares) {
      final outstanding = s.outstanding;
      if (outstanding < 0.01) continue;

      if (s.payerUserId == myUserId) {
        if (s.participantContactId != null) {
          final id = s.participantContactId!;
          contactNet[id] = (contactNet[id] ?? 0) + outstanding;
        } else if (s.participantUserId != null &&
            s.participantUserId != myUserId) {
          final id = s.participantUserId!;
          userNet[id] = (userNet[id] ?? 0) + outstanding;
        }
      } else if (s.participantUserId == myUserId) {
        if (s.payerContactId != null) {
          final id = s.payerContactId!;
          contactNet[id] = (contactNet[id] ?? 0) - outstanding;
        } else if (s.payerUserId != null) {
          final id = s.payerUserId!;
          userNet[id] = (userNet[id] ?? 0) - outstanding;
        }
      }
    }

    final contactById = {for (final c in contacts) c.id: c};
    final linkedContactByUserId = {
      for (final c in contacts)
        if (c.linkedUserId != null) c.linkedUserId!: c,
    };

    final summaries = <BalanceSummary>[];

    // Contact IDs that are seen but not active (net < 0.01).
    for (final id in allContactIds) {
      if ((contactNet[id] ?? 0).abs() >= 0.01) continue;
      final contact = contactById[id];
      summaries.add(BalanceSummary(
        contactId: id,
        displayName: contact?.resolvedName ?? 'Unknown',
        netBalance: 0,
      ));
    }

    // User IDs that are seen but not active.
    for (final id in allUserIds) {
      if ((userNet[id] ?? 0).abs() >= 0.01) continue;
      final contact = linkedContactByUserId[id];
      summaries.add(BalanceSummary(
        userId: id,
        contactId: contact?.id,
        displayName: contact?.resolvedName ?? 'Unknown user',
        netBalance: 0,
      ));
    }

    summaries.sort((a, b) => a.displayName.compareTo(b.displayName));
    return summaries;
  }

  /// Per-tag net balance from shares.
  /// Positive = net owed to me within that tag. Negative = I owe within that tag.
  static Map<String, double> computeTagBalancesFromShares(
    List<ShareWithContext> shares,
    String myUserId,
  ) {
    final Map<String, double> tagNet = {};

    for (final s in shares) {
      if (s.tagId == null) continue;
      final outstanding = s.outstanding;
      if (outstanding < 0.01) continue;

      double signed;
      if (s.payerUserId == myUserId) {
        if (s.participantUserId == myUserId) continue; // self-share
        signed = outstanding; // owed to me
      } else if (s.participantUserId == myUserId) {
        signed = -outstanding; // I owe
      } else {
        continue;
      }

      tagNet[s.tagId!] = (tagNet[s.tagId!] ?? 0) + signed;
    }

    tagNet.removeWhere((_, v) => v.abs() < 0.01);
    return tagNet;
  }

  /// Tag IDs where the user was involved (as payer or participant) but the
  /// outstanding net balance is now ~0. These are "settled" tags.
  static Set<String> computeSettledTagIdsFromShares(
    List<ShareWithContext> shares,
    String myUserId,
  ) {
    final Set<String> allTagIds = {};
    final Map<String, double> tagNet = {};

    for (final s in shares) {
      if (s.tagId == null) continue;
      if (s.payerUserId == myUserId) {
        if (s.participantUserId == myUserId) continue;
        allTagIds.add(s.tagId!);
        final o = s.outstanding;
        if (o >= 0.01) tagNet[s.tagId!] = (tagNet[s.tagId!] ?? 0) + o;
      } else if (s.participantUserId == myUserId) {
        allTagIds.add(s.tagId!);
        final o = s.outstanding;
        if (o >= 0.01) tagNet[s.tagId!] = (tagNet[s.tagId!] ?? 0) - o;
      }
    }

    return allTagIds.where((id) => (tagNet[id] ?? 0).abs() < 0.01).toSet();
  }

  /// Expense IDs where the user's involvement is fully settled (outstanding ~0
  /// across all relevant shares). Used to mark rows in the ledger.
  static Set<String> computeSettledExpenseIdsFromShares(
    List<ShareWithContext> shares,
    String myUserId,
  ) {
    final Set<String> allIds = {};
    final Set<String> activeIds = {};

    for (final s in shares) {
      if (s.expenseId == null) continue;
      // Skip self-shares — payer's own portion is never settled via settlement
      // entries, so its outstanding is always > 0 and must not count as active.
      if (s.payerUserId == myUserId && s.participantUserId == myUserId) continue;
      final relevant = (s.payerUserId == myUserId && s.participantUserId != myUserId) ||
          s.participantUserId == myUserId;
      if (!relevant) continue;
      allIds.add(s.expenseId!);
      if (s.outstanding >= 0.01) activeIds.add(s.expenseId!);
    }

    return allIds.difference(activeIds);
  }

  /// Per-person net balance within a specific tag from shares.
  static List<TagMemberBalance> computeTagMemberBalancesFromShares(
    List<ShareWithContext> shares,
    String myUserId,
    String tagId,
    List<Contact> contacts,
  ) {
    final Map<String, double> partyNet = {};

    for (final s in shares) {
      if (s.tagId != tagId) continue;
      final outstanding = s.outstanding;
      if (outstanding < 0.01) continue;

      String? partyKey;
      double signed;

      if (s.payerUserId == myUserId) {
        signed = outstanding;
        if (s.participantContactId != null) {
          partyKey = 'c:${s.participantContactId}';
        } else if (s.participantUserId != null &&
            s.participantUserId != myUserId) {
          partyKey = 'u:${s.participantUserId}';
        }
      } else if (s.participantUserId == myUserId) {
        signed = -outstanding;
        if (s.payerContactId != null) {
          partyKey = 'c:${s.payerContactId}';
        } else if (s.payerUserId != null) {
          partyKey = 'u:${s.payerUserId}';
        }
      } else {
        continue;
      }

      if (partyKey == null) continue;
      partyNet[partyKey] = (partyNet[partyKey] ?? 0) + signed;
    }

    final contactById = {for (final c in contacts) c.id: c};
    final linkedContactByUserId = {
      for (final c in contacts)
        if (c.linkedUserId != null) c.linkedUserId!: c,
    };

    final result = <TagMemberBalance>[];

    for (final kv in partyNet.entries) {
      if (kv.value.abs() < 0.01) continue;

      String? contactId, userId;
      String displayName;

      if (kv.key.startsWith('c:')) {
        contactId = kv.key.substring(2);
        displayName = contactById[contactId]?.resolvedName ?? 'Unknown';
      } else {
        userId = kv.key.substring(2);
        final contact = linkedContactByUserId[userId];
        contactId = contact?.id;
        displayName = contact?.resolvedName ?? 'Unknown user';
      }

      result.add(TagMemberBalance(
        contactId: contactId,
        userId: userId,
        displayName: displayName,
        netBalance: kv.value,
      ));
    }

    result.sort((a, b) => b.absBalance.compareTo(a.absBalance));
    return result;
  }
}
