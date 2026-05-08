import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../models/balance_summary.dart';
import '../../models/settlement_context.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/settlement_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);
const _primary = Color(0xFF61428A);

class RecordSettlementScreen extends ConsumerStatefulWidget {
  const RecordSettlementScreen({super.key, required this.context});
  final SettlementContext context;

  @override
  ConsumerState<RecordSettlementScreen> createState() =>
      _RecordSettlementScreenState();
}

class _RecordSettlementScreenState
    extends ConsumerState<RecordSettlementScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  // 'settlement' = money changed hands outside the app
  // 'write_off'  = creditor forgives the debt (only when theyOweMe)
  String _type = 'settlement';
  bool _submitting = false;

  BalanceSummary get _balance => widget.context.balance;

  @override
  void initState() {
    super.initState();
    _amountController.text = _balance.absBalance.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _canSubmit {
    final v = double.tryParse(_amountController.text) ?? 0;
    return v > 0 && !_submitting;
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text) ?? 0;
    if (amount <= 0 || _submitting) return;

    setState(() => _submitting = true);

    try {
      final myId = supabase.auth.currentUser!.id;

      // Settlements reduce debt by going in the OPPOSITE direction to the
      // original expense_split. Balance computation is sign-only: toMe = +,
      // fromMe = −. So to subtract from an existing positive balance (theyOweMe),
      // the settlement entry must have from=me, to=other.
      //
      // theyOweMe  (bleh owes me +1800): settlement → from=me, to=bleh  → −1800
      // iOweThem   (I owe bleh  −1800): settlement → from=bleh, to=me  → +1800
      String? fromUserId, fromContactId, toUserId, toContactId;

      if (_balance.theyOweMe) {
        fromUserId = myId;
        if (_balance.userId != null) {
          toUserId = _balance.userId;
        } else {
          toContactId = _balance.contactId;
        }
      } else {
        if (_balance.userId != null) {
          fromUserId = _balance.userId;
        } else {
          fromContactId = _balance.contactId;
        }
        toUserId = myId;
      }

      await ref.read(settlementRepositoryProvider).recordSettlement(
            fromUserId: fromUserId,
            fromContactId: fromContactId,
            toUserId: toUserId,
            toContactId: toContactId,
            amount: amount,
            type: _type,
            note: _noteController.text.trim().isEmpty
                ? null
                : _noteController.text.trim(),
            tagId: widget.context.tagId,
            expenseId: widget.context.expenseId,
          );

      ref.invalidate(sharesWithContextProvider);
      ref.invalidate(homeDataProvider);
      ref.invalidate(ledgerEntriesProvider);
      ref.invalidate(contactLedgerProvider);

      if (mounted) {
        final msg = _type == 'write_off' ? 'Written off!' : 'Settlement recorded!';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _balance.displayName;
    final labelColor =
        _balance.theyOweMe ? Color(0xFF5A9E5D) : Color(0xFFD45248);
    final directionLabel =
        _balance.theyOweMe ? '$name owes you' : 'You owe $name';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settle up'),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Balance context
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.highlights,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE0D8D0)),
              ),
              child: Column(
                children: [
                  Text(directionLabel,
                      style: TextStyle(color: labelColor, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(
                    _fmt(_balance.absBalance),
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // Amount
            Text('Amount',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text('₹',
                    style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: _primary)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}')),
                    ],
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const Divider(),

            const SizedBox(height: 24),

            // Type toggle — write-off only available when they owe me
            Text('Type',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: [
                const ButtonSegment(
                  value: 'settlement',
                  label: Text('Settlement'),
                  icon: Icon(Icons.handshake_outlined, size: 16),
                ),
                ButtonSegment(
                  value: 'write_off',
                  label: const Text('Write-off'),
                  icon: const Icon(Icons.do_not_disturb_outlined, size: 16),
                  enabled: _balance.theyOweMe,
                ),
              ],
              selected: {_type},
              onSelectionChanged: (set) => setState(() => _type = set.first),
              style: ButtonStyle(
                backgroundColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected) ? _primary : null),
                foregroundColor: WidgetStateProperty.resolveWith((states) =>
                    states.contains(WidgetState.selected)
                        ? Colors.white
                        : null),
              ),
            ),
            if (_type == 'write_off') ...[
              const SizedBox(height: 8),
              Text(
                'The debt is forgiven — no money changes hands.',
                style:
                    TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],

            const SizedBox(height: 24),

            // Note
            TextField(
              controller: _noteController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'e.g. UPI, cash',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: ElevatedButton(
          onPressed: _canSubmit ? _submit : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textOnDark,
            minimumSize: const Size.fromHeight(52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  _type == 'write_off' ? 'Write off' : 'Confirm settlement',
                  style: const TextStyle(fontSize: 16),
                ),
        ),
      ),
    );
  }
}
