import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/glass_container.dart';
import '../../core/widgets/shake_widget.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_input.dart';
import '../../models/balance_summary.dart';
import '../../models/settlement_context.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/settlement_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

class RecordSettlementScreen extends ConsumerStatefulWidget {
  const RecordSettlementScreen({super.key, required this.context});
  final SettlementContext context;

  @override
  ConsumerState<RecordSettlementScreen> createState() =>
      _RecordSettlementScreenState();
}

class _RecordSettlementScreenState
    extends ConsumerState<RecordSettlementScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _dateController = TextEditingController();
  final _noteController = TextEditingController();
  final _amountShakeKey = GlobalKey<ShakeWidgetState>();

  // 'settlement' = money changed hands outside the app
  // 'write_off'  = creditor forgives the debt (only when theyOweMe)
  final String _type = 'settlement';
  bool _submitting = false;

  late final double _originalAmount;

  BalanceSummary get _balance => widget.context.balance;

  @override
  void initState() {
    super.initState();
    _originalAmount = _balance.absBalance;
    _amountController.text = _originalAmount.toStringAsFixed(2);
    _dateController.text = DateFormat('d MMM yyyy').format(DateTime.now());
  }

  @override
  void dispose() {
    _amountController.dispose();
    _dateController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _isAmountChanged {
    final v = double.tryParse(_amountController.text) ?? 0;
    return (v - _originalAmount).abs() > 0.001;
  }

  Future<bool> _onWillPop() async {
    if (!_isAmountChanged) return true;
    return await _showDiscardSheet() ?? false;
  }

  Future<bool?> _showDiscardSheet() {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: context.appSurfaceElevated,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: context.appBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Discard changes?',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: context.appTextColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Your edits won\'t be saved.',
              style: TextStyle(
                fontSize: 14,
                color: context.appTextColor.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 20),
            V2DestructiveButton(
              label: 'Discard',
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
            const SizedBox(height: 12),
            V2TextButton(
              label: 'Keep editing',
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 2),
      lastDate: now,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.light(
            primary: AppColors.primary,
            surface: context.appSurfaceElevated,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      _dateController.text = DateFormat('d MMM yyyy').format(picked);
    }
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text) ?? 0;
    if (_submitting) return;
    if (amount <= 0) {
      _amountShakeKey.currentState?.shake();
      return;
    }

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
        final msg = _type == 'write_off' ? 'Written off!' : 'Settlement recorded';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: AppColors.positive,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _balance.displayName;
    final directionLabel =
        _balance.theyOweMe ? '$name owes you' : 'You owe $name';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) context.pop();
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          appBar: AppBar(
            title: Text(
              'Record settlement',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            centerTitle: false,
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          body: Form(
            key: _formKey,
            child: Column(
              children: [
                // ── Scrollable content ──────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ── Balance card ────────────────────────────────────
                        GlassContainer(
                          borderRadius: 16,
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        color: context.appTextColor,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      directionLabel,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: context.appTextColor
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _fmt(_balance.absBalance),
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: context.appTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 28),

                        // ── Amount input ─────────────────────────────────────
                        // Large amount display area backed by an invisible
                        // numeric text field
                        ShakeWidget(
                          key: _amountShakeKey,
                          child: GestureDetector(
                            onTap: () {},
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '₹',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IntrinsicWidth(
                                  child: TextFormField(
                                    controller: _amountController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                            decimal: true),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                          RegExp(r'^\d*\.?\d{0,2}')),
                                    ],
                                    style: TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                    decoration: InputDecoration(
                                      border: InputBorder.none,
                                      contentPadding: EdgeInsets.zero,
                                      isDense: true,
                                      constraints: BoxConstraints(minWidth: 80),
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // ── Date field ───────────────────────────────────────
                        Stack(
                          children: [
                            V2Input(
                              controller: _dateController,
                              label: 'Date',
                              suffixIcon: Icon(
                                Icons.calendar_today_rounded,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              enabled: false,
                            ),
                            // Transparent tap overlay so the whole row opens picker
                            Positioned.fill(
                              child: GestureDetector(
                                onTap: _pickDate,
                                behavior: HitTestBehavior.translucent,
                                child: const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // ── Note field ───────────────────────────────────────
                        V2Input(
                          controller: _noteController,
                          label: 'Note (optional)',
                          maxLines: 3,
                          keyboardType: TextInputType.multiline,
                        ),

                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),

                // ── Sticky confirm button ────────────────────────────────────
                Container(
                  color: context.appSurface,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    MediaQuery.of(context).padding.bottom + 16,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: V2PrimaryButton(
                      label: _submitting
                          ? 'Recording...'
                          : _type == 'write_off'
                              ? 'Write off'
                              : 'Record settlement',
                      onPressed: _submitting ? null : _submit,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
