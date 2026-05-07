import 'package:flutter_test/flutter_test.dart';
import 'package:splitright/models/contact.dart';
import 'package:splitright/models/share_with_context.dart';
import 'package:splitright/repositories/ledger_repository.dart';

const _me = 'user-me';
const _alice = 'user-alice';
const _aliceContactId = 'contact-alice';
const _bob = 'user-bob';
const _bobContactId = 'contact-bob';
const _tagA = 'tag-a';
const _tagB = 'tag-b';

// Builds a share where a user participant owes a user payer.
ShareWithContext _userOwesMe(
  String participantId,
  double shareAmount, {
  double settledAmount = 0,
  String? tagId,
}) =>
    ShareWithContext(
      id: 'share-${participantId.hashCode}-${shareAmount.toInt()}',
      participantUserId: participantId,
      participantContactId: null,
      shareAmount: shareAmount,
      settledAmount: settledAmount,
      payerUserId: _me,
      payerContactId: null,
      tagId: tagId,
      expenseDate: DateTime(2024, 1, 1),
    );

// Builds a share where the current user owes a user payer.
ShareWithContext _iOweUser(
  String payerId,
  double shareAmount, {
  double settledAmount = 0,
  String? tagId,
}) =>
    ShareWithContext(
      id: 'share-iowe-${payerId.hashCode}-${shareAmount.toInt()}',
      participantUserId: _me,
      participantContactId: null,
      shareAmount: shareAmount,
      settledAmount: settledAmount,
      payerUserId: payerId,
      payerContactId: null,
      tagId: tagId,
      expenseDate: DateTime(2024, 1, 1),
    );

// Builds a share where a contact participant owes a user payer.
ShareWithContext _contactOwesMe(
  String contactId,
  double shareAmount, {
  double settledAmount = 0,
  String? tagId,
}) =>
    ShareWithContext(
      id: 'share-${contactId.hashCode}-${shareAmount.toInt()}',
      participantUserId: null,
      participantContactId: contactId,
      shareAmount: shareAmount,
      settledAmount: settledAmount,
      payerUserId: _me,
      payerContactId: null,
      tagId: tagId,
      expenseDate: DateTime(2024, 1, 1),
    );

Contact _contact(String id, String name, {String? linkedUserId}) => Contact(
      id: id,
      ownerUserId: _me,
      displayName: name,
      linkedUserId: linkedUserId,
      createdAt: DateTime(2024, 1, 1),
    );

void main() {
  // ── computeBalancesFromShares ──────────────────────────────────────────────

  group('computeBalancesFromShares', () {
    test('user owes me — full outstanding', () {
      final shares = [_userOwesMe(_alice, 500)];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, []);
      expect(result.length, 1);
      expect(result.first.userId, _alice);
      expect(result.first.netBalance, closeTo(500, 0.01));
    });

    test('I owe a user — shows negative balance', () {
      final shares = [_iOweUser(_alice, 500)];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, []);
      expect(result.length, 1);
      expect(result.first.userId, _alice);
      expect(result.first.netBalance, closeTo(-500, 0.01));
    });

    test('contact owes me — resolved via contacts list', () {
      final contacts = [_contact(_aliceContactId, 'Alice')];
      final shares = [_contactOwesMe(_aliceContactId, 300)];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, contacts);
      expect(result.length, 1);
      expect(result.first.contactId, _aliceContactId);
      expect(result.first.displayName, 'Alice');
      expect(result.first.netBalance, closeTo(300, 0.01));
    });

    test('partial settlement reduces balance', () {
      final shares = [_userOwesMe(_alice, 1000, settledAmount: 300)];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, []);
      expect(result.first.netBalance, closeTo(700, 0.01));
    });

    test('full settlement — person excluded from results', () {
      final shares = [_userOwesMe(_alice, 500, settledAmount: 500)];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, []);
      expect(result.isEmpty, isTrue);
    });

    test('multiple people — correct individual balances', () {
      final shares = [
        _userOwesMe(_alice, 500),
        _userOwesMe(_bob, 300),
      ];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, []);
      expect(result.length, 2);
      final alice = result.firstWhere((b) => b.userId == _alice);
      final bob = result.firstWhere((b) => b.userId == _bob);
      expect(alice.netBalance, closeTo(500, 0.01));
      expect(bob.netBalance, closeTo(300, 0.01));
    });

    test('multiple shares same person — summed correctly', () {
      final shares = [
        _userOwesMe(_alice, 500),
        _userOwesMe(_alice, 300, settledAmount: 100),
      ];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, []);
      expect(result.length, 1);
      // 500 + (300 - 100) = 700
      expect(result.first.netBalance, closeTo(700, 0.01));
    });

    test('linked contact — balance bucketed under contact, not raw user_id', () {
      final contacts = [
          _contact(_aliceContactId, 'Alice', linkedUserId: _alice)];
      // Alice registered: share uses user_id column
      final shares = [_userOwesMe(_alice, 400)];
      final result =
          LedgerRepository.computeBalancesFromShares(shares, _me, contacts);
      expect(result.first.contactId, _aliceContactId);
      expect(result.first.userId, _alice);
    });
  });

  // ── computeTagBalancesFromShares ───────────────────────────────────────────

  group('computeTagBalancesFromShares', () {
    test('single tag — correct balance', () {
      final shares = [_userOwesMe(_alice, 500, tagId: _tagA)];
      final result =
          LedgerRepository.computeTagBalancesFromShares(shares, _me);
      expect(result[_tagA], closeTo(500, 0.01));
    });

    test('multiple tags — correct per-tag totals', () {
      final shares = [
        _userOwesMe(_alice, 500, tagId: _tagA),
        _userOwesMe(_bob, 300, tagId: _tagB),
        _userOwesMe(_alice, 200, tagId: _tagA),
      ];
      final result =
          LedgerRepository.computeTagBalancesFromShares(shares, _me);
      expect(result[_tagA], closeTo(700, 0.01));
      expect(result[_tagB], closeTo(300, 0.01));
    });

    test('untagged shares not included', () {
      final shares = [_userOwesMe(_alice, 500)]; // no tagId
      final result =
          LedgerRepository.computeTagBalancesFromShares(shares, _me);
      expect(result.isEmpty, isTrue);
    });

    test('partial settlement reduces tag balance', () {
      final shares = [_userOwesMe(_alice, 1000, settledAmount: 600, tagId: _tagA)];
      final result =
          LedgerRepository.computeTagBalancesFromShares(shares, _me);
      expect(result[_tagA], closeTo(400, 0.01));
    });

    test('full settlement — tag excluded from results', () {
      final shares = [
        _userOwesMe(_alice, 500, settledAmount: 500, tagId: _tagA)
      ];
      final result =
          LedgerRepository.computeTagBalancesFromShares(shares, _me);
      expect(result.containsKey(_tagA), isFalse);
    });

    test('I owe within tag — negative tag balance', () {
      final shares = [_iOweUser(_alice, 300, tagId: _tagA)];
      final result =
          LedgerRepository.computeTagBalancesFromShares(shares, _me);
      expect(result[_tagA], closeTo(-300, 0.01));
    });
  });

  // ── computeTagMemberBalancesFromShares ────────────────────────────────────

  group('computeTagMemberBalancesFromShares', () {
    test('single member in tag — correct balance', () {
      final contacts = [_contact(_aliceContactId, 'Alice')];
      final shares = [_contactOwesMe(_aliceContactId, 400, tagId: _tagA)];
      final result = LedgerRepository.computeTagMemberBalancesFromShares(
          shares, _me, _tagA, contacts);
      expect(result.length, 1);
      expect(result.first.contactId, _aliceContactId);
      expect(result.first.netBalance, closeTo(400, 0.01));
    });

    test('member in different tag — excluded', () {
      final shares = [_userOwesMe(_alice, 500, tagId: _tagB)];
      final result = LedgerRepository.computeTagMemberBalancesFromShares(
          shares, _me, _tagA, []);
      expect(result.isEmpty, isTrue);
    });

    test('multiple members in tag — correct per-member', () {
      final contacts = [
        _contact(_aliceContactId, 'Alice'),
        _contact(_bobContactId, 'Bob'),
      ];
      final shares = [
        _contactOwesMe(_aliceContactId, 500, tagId: _tagA),
        _contactOwesMe(_bobContactId, 300, tagId: _tagA),
      ];
      final result = LedgerRepository.computeTagMemberBalancesFromShares(
          shares, _me, _tagA, contacts);
      expect(result.length, 2);
      final alice = result.firstWhere((b) => b.contactId == _aliceContactId);
      final bob = result.firstWhere((b) => b.contactId == _bobContactId);
      expect(alice.netBalance, closeTo(500, 0.01));
      expect(bob.netBalance, closeTo(300, 0.01));
    });

    test('partial settlement reduces member balance', () {
      final shares = [
        _userOwesMe(_alice, 1000, settledAmount: 400, tagId: _tagA)
      ];
      final result = LedgerRepository.computeTagMemberBalancesFromShares(
          shares, _me, _tagA, []);
      expect(result.first.netBalance, closeTo(600, 0.01));
    });

    test('fully settled member excluded', () {
      final shares = [
        _userOwesMe(_alice, 500, settledAmount: 500, tagId: _tagA)
      ];
      final result = LedgerRepository.computeTagMemberBalancesFromShares(
          shares, _me, _tagA, []);
      expect(result.isEmpty, isTrue);
    });

    test('sorted by abs balance descending', () {
      final shares = [
        _userOwesMe(_alice, 200, tagId: _tagA),
        _userOwesMe(_bob, 800, tagId: _tagA),
      ];
      final result = LedgerRepository.computeTagMemberBalancesFromShares(
          shares, _me, _tagA, []);
      expect(result.first.userId, _bob);
      expect(result.last.userId, _alice);
    });
  });
}
