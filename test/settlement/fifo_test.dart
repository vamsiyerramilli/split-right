import 'package:flutter_test/flutter_test.dart';
import 'package:splitright/models/expense_share.dart';
import 'package:splitright/repositories/ledger_repository.dart';

// Helpers to build test shares without needing full Expense objects.
ExpenseShare _share(
  String id,
  double shareAmount, {
  double settledAmount = 0,
}) =>
    ExpenseShare(
      id: id,
      expenseId: 'exp-$id',
      shareAmount: shareAmount,
      settledAmount: settledAmount,
      createdAt: DateTime(2024, 1, 1),
    );

void main() {
  group('applyFifo', () {
    test('single share — full settlement', () {
      final shares = [_share('a', 500)];
      final result = LedgerRepository.applyFifo(shares, 500);
      expect(result['a'], 500.0);
    });

    test('single share — partial settlement', () {
      final shares = [_share('a', 500)];
      final result = LedgerRepository.applyFifo(shares, 300);
      expect(result['a'], 300.0);
    });

    test('single share — overpayment caps at share_amount', () {
      final shares = [_share('a', 500)];
      final result = LedgerRepository.applyFifo(shares, 800);
      expect(result['a'], 500.0);
    });

    test('single share — already partially settled, adds to existing', () {
      final shares = [_share('a', 500, settledAmount: 200)];
      final result = LedgerRepository.applyFifo(shares, 200);
      expect(result['a'], 400.0);
    });

    test('single share — already fully settled, not in result', () {
      final shares = [_share('a', 500, settledAmount: 500)];
      final result = LedgerRepository.applyFifo(shares, 200);
      // Share is already settled — applyFifo skips it, returns empty map.
      expect(result.containsKey('a'), isFalse);
    });

    test('multiple shares — amount spans exactly two shares', () {
      final shares = [_share('a', 300), _share('b', 400)];
      final result = LedgerRepository.applyFifo(shares, 500);
      expect(result['a'], 300.0); // fully settled
      expect(result['b'], 200.0); // partially settled
    });

    test('multiple shares — exact total, all fully settled', () {
      final shares = [_share('a', 300), _share('b', 400), _share('c', 300)];
      final result = LedgerRepository.applyFifo(shares, 1000);
      expect(result['a'], 300.0);
      expect(result['b'], 400.0);
      expect(result['c'], 300.0);
    });

    test('multiple shares — overpayment, all settled, remainder ignored', () {
      final shares = [_share('a', 300), _share('b', 400)];
      final result = LedgerRepository.applyFifo(shares, 1000);
      expect(result['a'], 300.0);
      expect(result['b'], 400.0);
    });

    test('multiple shares — first already partially settled', () {
      final shares = [
        _share('a', 500, settledAmount: 300),
        _share('b', 500),
      ];
      // 400 payment: 200 finishes share a, 200 goes to share b
      final result = LedgerRepository.applyFifo(shares, 400);
      expect(result['a'], 500.0); // fully settled (300 + 200)
      expect(result['b'], 200.0); // partially settled
    });

    test('multiple shares — only updates shares that receive payment', () {
      final shares = [_share('a', 100), _share('b', 500), _share('c', 500)];
      final result = LedgerRepository.applyFifo(shares, 100);
      expect(result['a'], 100.0);
      // b and c not in result means no change needed
      expect(result.containsKey('b'), isFalse);
      expect(result.containsKey('c'), isFalse);
    });

    test('zero amount — no shares updated', () {
      final shares = [_share('a', 500)];
      final result = LedgerRepository.applyFifo(shares, 0);
      expect(result.isEmpty, isTrue);
    });

    test('empty shares list — returns empty map', () {
      final result = LedgerRepository.applyFifo([], 500);
      expect(result.isEmpty, isTrue);
    });
  });
}
