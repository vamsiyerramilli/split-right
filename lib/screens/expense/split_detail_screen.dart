/// SplitDetailScreen — Step 2 of Add/Edit Expense
///
/// Accepts totalAmount + a list of SplitParticipant objects.
/// Renders split mode toggle (% / ₹ / Shares), per-person input rows with
/// MonogramAvatar, and a sticky validation bar + Save button.
///
/// Used by AddExpenseScreen (label "Save") and EditExpenseScreen (label "Update").
///
/// Back: pops with a SplitDetailResult so the caller can preserve state.
/// Save: calls the provided onSave callback; caller owns the API call.

library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_buttons.dart';

// ── Public data types ─────────────────────────────────────────────────────────

class SplitParticipant {
  const SplitParticipant({
    required this.label,
    this.userId,
    this.contactId,
  });

  final String label;
  final String? userId;
  final String? contactId;

  @override
  bool operator ==(Object other) =>
      other is SplitParticipant &&
      userId == other.userId &&
      contactId == other.contactId;

  @override
  int get hashCode => Object.hash(userId, contactId);
}

/// Carries the split configuration back to the caller (Step 1) so it can be
/// restored if the user navigates back and then forward again.
class SplitDetailResult {
  const SplitDetailResult({
    required this.splitMode,
    required this.splitValues,
  });
  final String splitMode;
  final List<String> splitValues;
}

/// A complete split share entry ready to pass to the repository.
class SplitShare {
  const SplitShare({
    required this.shareAmount,
    this.sharePercentage,
    this.userId,
    this.contactId,
  });
  final double shareAmount;
  final double? sharePercentage;
  final String? userId;
  final String? contactId;

  Map<String, dynamic> toMap() => {
        'share_amount': shareAmount,
        if (userId != null) 'user_id': userId,
        if (contactId != null) 'contact_id': contactId,
        if (sharePercentage != null) 'share_percentage': sharePercentage,
      };
}

// ── Formatting ────────────────────────────────────────────────────────────────

final _sdCurrencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _sdFmt(double v) => _sdCurrencyFmt.format(v);

// ── SplitDetailScreen ─────────────────────────────────────────────────────────

class SplitDetailScreen extends StatefulWidget {
  const SplitDetailScreen({
    super.key,
    required this.totalAmount,
    required this.participants,
    required this.saveLabel,
    required this.onSave,
    this.initialSplitMode,
    this.initialSplitValues,
    this.submitting = false,
  });

  /// The total expense amount — displayed at the top, not editable here.
  final double totalAmount;

  /// The participants to split among.
  final List<SplitParticipant> participants;

  /// Button label: "Save" for add flow, "Update" for edit flow.
  final String saveLabel;

  /// Called when the user taps the save button and the split is valid.
  /// Receives the list of [SplitShare] objects to persist.
  final Future<void> Function(
    String splitMode,
    List<SplitShare> shares,
  ) onSave;

  /// Pre-populate from a previous session (back/forward navigation).
  final String? initialSplitMode;
  final List<String>? initialSplitValues;

  /// Whether the parent is mid-save (shows spinner in button).
  final bool submitting;

  @override
  State<SplitDetailScreen> createState() => _SplitDetailScreenState();
}

class _SplitDetailScreenState extends State<SplitDetailScreen> {
  String _splitMode = 'percentage';
  late List<TextEditingController> _controllers;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _splitMode = widget.initialSplitMode ?? 'percentage';
    _controllers = List.generate(
        widget.participants.length, (_) => TextEditingController());

    if (widget.initialSplitValues != null &&
        widget.initialSplitValues!.length == widget.participants.length) {
      for (int i = 0; i < _controllers.length; i++) {
        _controllers[i].text = widget.initialSplitValues![i];
      }
    } else {
      if (_splitMode == 'percentage') _prefillEqualPercentages();
    }

    for (final c in _controllers) {
      c.addListener(_rebuild);
    }
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _prefillEqualPercentages() {
    final n = widget.participants.length;
    if (n == 0) return;
    final each = 100.0 / n;
    double assigned = 0;
    for (int i = 0; i < n; i++) {
      if (i == n - 1) {
        _controllers[i].text = (100.0 - assigned).toStringAsFixed(2);
      } else {
        final pct = double.parse(each.toStringAsFixed(2));
        _controllers[i].text = pct.toStringAsFixed(2);
        assigned += pct;
      }
    }
  }

  void _prefillEqualAmounts() {
    final n = widget.participants.length;
    if (n == 0) return;
    final each = widget.totalAmount / n;
    double assigned = 0;
    for (int i = 0; i < n; i++) {
      if (i == n - 1) {
        _controllers[i].text =
            (widget.totalAmount - assigned).toStringAsFixed(2);
      } else {
        final amt = double.parse(each.toStringAsFixed(2));
        _controllers[i].text = amt.toStringAsFixed(2);
        assigned += amt;
      }
    }
  }

  double _val(int i) => double.tryParse(_controllers[i].text) ?? 0;

  double get _sumOfInputs {
    double s = 0;
    for (int i = 0; i < _controllers.length; i++) {
      s += _val(i);
    }
    return s;
  }

  double get _unassigned {
    if (_splitMode == 'percentage') return 100.0 - _sumOfInputs;
    if (_splitMode == 'amount') return widget.totalAmount - _sumOfInputs;
    return 0;
  }

  bool get _isBalanced {
    if (_splitMode == 'shares') {
      return _controllers.every((c) => (double.tryParse(c.text) ?? 0) > 0);
    }
    return _unassigned.abs() < 0.01;
  }

  bool get _isOver {
    if (_splitMode == 'shares') return false;
    return _unassigned < -0.01;
  }

  List<SplitShare> _buildShares() {
    final shares = <SplitShare>[];
    final weightSum = _splitMode == 'shares' ? _sumOfInputs : 0.0;

    for (int i = 0; i < widget.participants.length; i++) {
      final p = widget.participants[i];
      double amount;
      double? sharePercentage;

      if (_splitMode == 'percentage') {
        sharePercentage = _val(i);
        amount = widget.totalAmount * sharePercentage / 100;
      } else if (_splitMode == 'shares') {
        sharePercentage = _val(i);
        amount = weightSum > 0
            ? widget.totalAmount * sharePercentage / weightSum
            : 0;
      } else {
        amount = _val(i);
      }

      shares.add(SplitShare(
        shareAmount: double.parse(amount.toStringAsFixed(2)),
        sharePercentage: sharePercentage != null
            ? double.parse(sharePercentage.toStringAsFixed(2))
            : null,
        userId: p.userId,
        contactId: p.contactId,
      ));
    }
    return shares;
  }

  Future<void> _handleSave() async {
    if (_isOver || _submitting) return;
    setState(() => _submitting = true);
    try {
      await widget.onSave(_splitMode, _buildShares());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  SplitDetailResult _buildResult() => SplitDetailResult(
        splitMode: _splitMode,
        splitValues: _controllers.map((c) => c.text).toList(),
      );

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            Navigator.of(context).pop(_buildResult());
          }
        },
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          appBar: AppBar(title: Text('Split')),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Amount display — centred, not editable
                      Center(
                        child: Text(
                          _sdFmt(widget.totalAmount),
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: context.isDark ? AppColors.darkPrimary : AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Split mode toggle — 3 individual pills (§19.2)
                      _SplitModeToggle(
                        selected: _splitMode,
                        onChanged: (mode) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _splitMode = mode;
                            for (final c in _controllers) {
                              c.text = '';
                            }
                            if (mode == 'percentage') {
                              _prefillEqualPercentages();
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 8),

                      // "Split equally" action (§19.3)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              if (_splitMode == 'percentage') {
                                _prefillEqualPercentages();
                              } else if (_splitMode == 'amount') {
                                _prefillEqualAmounts();
                              } else {
                                for (final c in _controllers) {
                                  c.text = '1';
                                }
                              }
                            });
                          },
                          child: Text(
                            'Split equally',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: context.isDark ? AppColors.darkPrimary : AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),

                      // Person rows (§19.4)
                      ...List.generate(
                        widget.participants.length,
                        (i) => _PersonRow(
                          participant: widget.participants[i],
                          splitMode: _splitMode,
                          totalAmount: widget.totalAmount,
                          controller: _controllers[i],
                          sumOfWeights:
                              _splitMode == 'shares' ? _sumOfInputs : 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Sticky validation bar + save button (§19.5)
              _StickyBar(
                splitMode: _splitMode,
                unassigned: _unassigned,
                isBalanced: _isBalanced,
                isOver: _isOver,
                totalAmount: widget.totalAmount,
                participantCount: widget.participants.length,
                submitting: _submitting || widget.submitting,
                onSave: _handleSave,
                saveLabel: widget.saveLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Split mode toggle — 3 individual pills (§19.2) ────────────────────────────

class _SplitModeToggle extends StatelessWidget {
  const _SplitModeToggle({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final effective = selected == 'equal' ? 'percentage' : selected;
    return Row(
      children: [
        _SplitPill(
            label: '%',
            active: effective == 'percentage',
            onTap: () => onChanged('percentage')),
        const SizedBox(width: 8),
        _SplitPill(
            label: '₹',
            active: effective == 'amount',
            onTap: () => onChanged('amount')),
        const SizedBox(width: 8),
        _SplitPill(
            label: 'Shares',
            active: effective == 'shares',
            onTap: () => onChanged('shares')),
      ],
    );
  }
}

class _SplitPill extends StatelessWidget {
  const _SplitPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 44,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : context.appHighlights,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: active ? AppColors.onPrimary : context.appTextColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Person row (§19.4) ────────────────────────────────────────────────────────

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.participant,
    required this.splitMode,
    required this.totalAmount,
    required this.controller,
    this.sumOfWeights = 0,
  });

  final SplitParticipant participant;
  final String splitMode;
  final double totalAmount;
  final TextEditingController controller;
  final double sumOfWeights;

  String? _calcEquiv() {
    final v = double.tryParse(controller.text) ?? 0;
    if (splitMode == 'percentage' && v > 0) {
      return _sdFmt(totalAmount * v / 100);
    }
    if (splitMode == 'shares' && v > 0 && sumOfWeights > 0) {
      return _sdFmt(totalAmount * v / sumOfWeights);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final equiv = _calcEquiv();
    final suffix = splitMode == 'percentage'
        ? '%'
        : splitMode == 'shares'
            ? 'pt'
            : '₹';

    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          MonogramAvatar(displayName: participant.label, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              participant.label,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: context.appTextColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: controller,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d{0,2}')),
                  ],
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 17,
                    color: context.appTextColor,
                  ),
                  decoration: InputDecoration(
                    suffixText: suffix,
                    isDense: true,
                    filled: true,
                    fillColor: context.appSurfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: context.appBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: context.appBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(
                          color: context.isDark ? AppColors.darkPrimary : AppColors.primary,
                          width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 8),
                  ),
                ),
                if (equiv != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    equiv,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.appTextColor.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Sticky validation bar + save button (§19.5) ───────────────────────────────

class _StickyBar extends StatelessWidget {
  const _StickyBar({
    required this.splitMode,
    required this.unassigned,
    required this.isBalanced,
    required this.isOver,
    required this.totalAmount,
    required this.participantCount,
    required this.submitting,
    required this.onSave,
    required this.saveLabel,
  });

  final String splitMode;
  final double unassigned;
  final bool isBalanced;
  final bool isOver;
  final double totalAmount;
  final int participantCount;
  final bool submitting;
  final VoidCallback onSave;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).viewInsets.bottom;

    final Color barColor;
    final Color textColor;
    final IconData barIcon;
    final String barText;

    if (isBalanced) {
      barColor = context.appPositiveLight;
      textColor = AppColors.positive;
      barIcon = Icons.check_circle_rounded;
      if (splitMode == 'shares') {
        barText = '$participantCount shares';
      } else if (splitMode == 'percentage') {
        barText = 'Total: 100% ✓';
      } else {
        barText = 'Total: ${_sdFmt(totalAmount)} ✓';
      }
    } else if (isOver) {
      barColor = context.appNegativeLight;
      textColor = AppColors.negative;
      barIcon = Icons.warning_rounded;
      barText = splitMode == 'percentage'
          ? 'Over by ${(-unassigned).toStringAsFixed(1)}%'
          : 'Over by ${_sdFmt(-unassigned)}';
    } else {
      barColor = context.appHighlights;
      textColor = context.appTextColor;
      barIcon = Icons.info_rounded;
      if (splitMode == 'shares') {
        barText = 'Enter a weight for each person';
      } else if (splitMode == 'percentage') {
        barText = 'Remaining: ${unassigned.toStringAsFixed(1)}%';
      } else {
        barText = 'Remaining: ${_sdFmt(unassigned)}';
      }
    }

    return Container(
      color: context.appSurface,
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Validation status bar
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(barIcon, size: 16, color: textColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    barText,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Save button — disabled when over
          V2PrimaryButton(
            label: submitting ? '' : saveLabel,
            onPressed: (isOver || submitting) ? null : onSave,
          ),
        ],
      ),
    );
  }
}
