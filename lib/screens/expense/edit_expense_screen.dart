import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../models/contact.dart';
import '../../models/expense.dart';
import '../../models/tag.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/tags_provider.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

const _primary = Color(0xFFFF850F);

// ── Participant model ─────────────────────────────────────────────────────────

class _Participant {
  const _Participant({required this.label, this.userId, this.contactId});

  final String label;
  final String? userId;
  final String? contactId;

  @override
  bool operator ==(Object other) =>
      other is _Participant &&
      userId == other.userId &&
      contactId == other.contactId;

  @override
  int get hashCode => Object.hash(userId, contactId);
}

// ── Outer: loads expense then shows Step 1 ────────────────────────────────────

class EditExpenseScreen extends ConsumerWidget {
  const EditExpenseScreen({super.key, required this.expenseId});

  final String expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenseAsync = ref.watch(expenseDetailProvider(expenseId));
    return expenseAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: const Text('Edit expense')),
        body: Center(child: Text('Error: $e')),
      ),
      data: (expense) => _EditStep1Screen(expense: expense),
    );
  }
}

// ── Step 1: Edit amount + title ───────────────────────────────────────────────

class _EditStep1Screen extends ConsumerStatefulWidget {
  const _EditStep1Screen({required this.expense});

  final Expense expense;

  @override
  ConsumerState<_EditStep1Screen> createState() => _EditStep1ScreenState();
}

class _EditStep1ScreenState extends ConsumerState<_EditStep1Screen> {
  late final TextEditingController _amountController;
  late final TextEditingController _titleController;
  _Participant? _paidBy;
  List<_Participant> _splitWith = [];

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
        text: widget.expense.totalAmount.toStringAsFixed(2));
    _titleController = TextEditingController(text: widget.expense.title);
    _amountController.addListener(_rebuild);
    _titleController.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  bool get _canProceed {
    final amount = double.tryParse(_amountController.text) ?? 0;
    return amount > 0 && _titleController.text.trim().isNotEmpty;
  }

  _Participant _me() {
    final user = supabase.auth.currentUser!;
    final name = (user.userMetadata?['name'] as String?)?.trim();
    return _Participant(
      label: (name != null && name.isNotEmpty) ? name : 'Me',
      userId: user.id,
    );
  }

  List<_Participant> _all(List<Contact> contacts) => [
        _me(),
        ...contacts.map((c) => _Participant(
              label: c.resolvedName ?? 'Unknown',
              contactId: c.id,
            )),
      ];

  _Participant _initialPaidBy(List<Contact> contacts) {
    if (_paidBy != null) return _paidBy!;
    final me = _me();
    if (widget.expense.paidByUserId == me.userId) return me;
    return _all(contacts).firstWhere(
      (p) => p.userId == widget.expense.paidByUserId,
      orElse: () => me,
    );
  }

  List<_Participant> _initialSplitWith(List<Contact> contacts) {
    if (_splitWith.isNotEmpty) return _splitWith;
    final all = _all(contacts);
    final result = <_Participant>[];
    for (final share in widget.expense.shares) {
      if (share.userId != null) {
        result.add(all.firstWhere(
          (p) => p.userId == share.userId,
          orElse: () => _Participant(label: 'User', userId: share.userId),
        ));
      } else if (share.contactId != null) {
        result.add(all.firstWhere(
          (p) => p.contactId == share.contactId,
          orElse: () =>
              _Participant(label: 'Contact', contactId: share.contactId),
        ));
      }
    }
    return result.isEmpty ? [_me()] : result;
  }

  Future<void> _pickPaidBy(List<Contact> contacts) async {
    final selected = await showModalBottomSheet<_Participant>(
      context: context,
      builder: (_) => _SinglePickerSheet(
        title: 'Paid by',
        participants: _all(contacts),
        selected: _initialPaidBy(contacts),
      ),
    );
    if (selected != null) setState(() => _paidBy = selected);
  }

  Future<void> _pickSplitWith(List<Contact> contacts) async {
    final selected = await showModalBottomSheet<List<_Participant>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MultiPickerSheet(
        title: 'Split with',
        participants: _all(contacts),
        selected: _initialSplitWith(contacts),
      ),
    );
    if (selected != null) setState(() => _splitWith = selected);
  }

  void _proceed(List<Contact> contacts) {
    final amount = double.parse(_amountController.text);
    final title = _titleController.text.trim();
    final paidBy = _initialPaidBy(contacts);
    var participants = _initialSplitWith(contacts);
    if (!participants.contains(paidBy)) participants = [paidBy, ...participants];

    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _EditSplitScreen(
        expense: widget.expense,
        totalAmount: amount,
        title: title,
        paidBy: paidBy,
        participants: participants,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    final paidBy = _initialPaidBy(contacts);
    final splitWith = _initialSplitWith(contacts);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit expense'),
        leading: IconButton(
            icon: const Icon(Icons.close), onPressed: () => context.pop()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text('₹',
                    style: TextStyle(
                        fontSize: 36,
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
                        fontSize: 36, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      hintText: '0',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    autofocus: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 18),
              decoration: const InputDecoration(
                labelText: 'What was this for?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: const Text('Paid by'),
              trailing: TextButton(
                onPressed: () => _pickPaidBy(contacts),
                child: Text(paidBy.label,
                    style: const TextStyle(color: _primary, fontSize: 15)),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.group_outlined),
              title: const Text('Split with'),
              trailing: GestureDetector(
                onTap: () => _pickSplitWith(contacts),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (splitWith.isEmpty)
                      const Text('Add people',
                          style: TextStyle(color: _primary, fontSize: 15))
                    else
                      ...splitWith.take(3).map((p) => Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Chip(
                              label: Text(p.label,
                                  style: const TextStyle(fontSize: 12)),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                          )),
                    if (splitWith.length > 3)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Chip(
                          label: Text('+${splitWith.length - 3}',
                              style: const TextStyle(fontSize: 12)),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    const SizedBox(width: 8),
                    const Icon(Icons.add_circle_outline, color: _primary),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: ElevatedButton(
          onPressed: _canProceed ? () => _proceed(contacts) : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Next →', style: TextStyle(fontSize: 16)),
        ),
      ),
    );
  }
}

// ── Step 2: Edit split ────────────────────────────────────────────────────────

class _EditSplitScreen extends ConsumerStatefulWidget {
  const _EditSplitScreen({
    required this.expense,
    required this.totalAmount,
    required this.title,
    required this.paidBy,
    required this.participants,
  });

  final Expense expense;
  final double totalAmount;
  final String title;
  final _Participant paidBy;
  final List<_Participant> participants;

  @override
  ConsumerState<_EditSplitScreen> createState() => _EditSplitScreenState();
}

class _EditSplitScreenState extends ConsumerState<_EditSplitScreen> {
  late String _splitMode;
  late List<TextEditingController> _controllers;
  late final TextEditingController _notesController;
  final _tagController = TextEditingController();
  bool _showNotes = false;
  bool _submitting = false;
  Tag? _selectedTag;
  bool _tagResolved = false;

  @override
  void initState() {
    super.initState();
    // 'equal' is a legacy value — treat it as 'percentage'
    _splitMode = widget.expense.splitType == 'equal'
        ? 'percentage'
        : widget.expense.splitType;

    _notesController =
        TextEditingController(text: widget.expense.notes ?? '');
    _showNotes = (widget.expense.notes ?? '').isNotEmpty;

    _controllers = List.generate(widget.participants.length, (i) {
      final p = widget.participants[i];
      String initial = '';
      for (final share in widget.expense.shares) {
        final matchUser = p.userId != null && share.userId == p.userId;
        final matchContact =
            p.contactId != null && share.contactId == p.contactId;
        if (matchUser || matchContact) {
          if (_splitMode == 'percentage') {
            initial = (share.sharePercentage ?? 0).toStringAsFixed(2);
          } else if (_splitMode == 'shares') {
            // share_percentage stores the weight for shares splits
            initial = (share.sharePercentage ?? 1).toStringAsFixed(2);
          } else {
            initial = share.shareAmount.toStringAsFixed(2);
          }
          break;
        }
      }
      return TextEditingController(text: initial);
    });

    // For a legacy 'equal' expense, pre-fill equal percentages
    if (widget.expense.splitType == 'equal') _prefillEqualPercentages();

    for (final c in _controllers) { c.addListener(_rebuild); }
    _tagController.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    for (final c in _controllers) { c.dispose(); }
    _notesController.dispose();
    _tagController.dispose();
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

  double _val(int i) => double.tryParse(_controllers[i].text) ?? 0;

  double get _sumOfInputs {
    double s = 0;
    for (int i = 0; i < _controllers.length; i++) { s += _val(i); }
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

  void _assignToMe() {
    final idx =
        widget.participants.indexWhere((p) => p.userId == widget.paidBy.userId);
    if (idx == -1) return;
    final others = _sumOfInputs - _val(idx);
    if (_splitMode == 'percentage') {
      _controllers[idx].text = (100.0 - others).toStringAsFixed(2);
    } else {
      _controllers[idx].text =
          (widget.totalAmount - others).toStringAsFixed(2);
    }
  }

  List<Map<String, dynamic>> _buildShares() {
    final shares = <Map<String, dynamic>>[];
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

      final share = <String, dynamic>{
        'share_amount': double.parse(amount.toStringAsFixed(2)),
      };
      if (p.userId != null) {
        share['user_id'] = p.userId;
      } else {
        share['contact_id'] = p.contactId;
      }
      if (sharePercentage != null) {
        share['share_percentage'] =
            double.parse(sharePercentage.toStringAsFixed(2));
      }
      shares.add(share);
    }
    return shares;
  }

  Future<void> _save() async {
    if (!_isBalanced || _submitting) return;
    setState(() => _submitting = true);
    try {
      final repo = ref.read(expensesRepositoryProvider);
      await repo.editExpense({
        'expense_id': widget.expense.id,
        'title': widget.title,
        'total_amount': widget.totalAmount,
        'currency': 'INR',
        'split_type': _splitMode,
        'expense_date':
            widget.expense.expenseDate.toIso8601String().substring(0, 10),
        'shares': _buildShares(),
        if (_selectedTag != null) 'tag_id': _selectedTag!.id,
        if (_notesController.text.trim().isNotEmpty)
          'notes': _notesController.text.trim(),
      });
      ref.invalidate(expenseDetailProvider(widget.expense.id));
      ref.invalidate(homeDataProvider);
      ref.invalidate(ledgerEntriesProvider);
      ref.invalidate(contactLedgerProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Expense updated!')));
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

  Widget _buildTagSection(List<Tag> allTags) {
    if (_selectedTag != null) {
      return Row(
        children: [
          const Text('Tag:', style: TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(width: 8),
          Chip(
            label: Text(_selectedTag!.name),
            deleteIcon: const Icon(Icons.close, size: 16),
            onDeleted: () => setState(() {
              _selectedTag = null;
              _tagController.clear();
            }),
            backgroundColor: _primary.withValues(alpha: 0.15),
          ),
        ],
      );
    }

    final query = _tagController.text.trim();
    final filtered = query.isEmpty
        ? <Tag>[]
        : allTags
            .where((t) => t.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
    final showCreate = query.isNotEmpty &&
        !allTags.any((t) => t.name.toLowerCase() == query.toLowerCase());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _tagController,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Tag (optional)',
            prefixIcon: Icon(Icons.label_outline, size: 18),
            isDense: true,
            border: OutlineInputBorder(),
            contentPadding:
                EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
        if (filtered.isNotEmpty || showCreate) ...[
          const SizedBox(height: 4),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE0D8D0)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                ...filtered.map((tag) => ListTile(
                      dense: true,
                      leading: const Icon(Icons.label_outline, size: 16),
                      title: Text(tag.name),
                      onTap: () => setState(() {
                        _selectedTag = tag;
                        _tagController.clear();
                      }),
                    )),
                if (showCreate)
                  ListTile(
                    dense: true,
                    leading:
                        const Icon(Icons.add, size: 16, color: _primary),
                    title: Text('Create "$query"',
                        style: const TextStyle(color: _primary)),
                    onTap: () async {
                      final name = query;
                      _tagController.clear();
                      try {
                        final newTag = await ref
                            .read(tagsProvider.notifier)
                            .createTag(name);
                        if (mounted) setState(() => _selectedTag = newTag);
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content:
                                    Text('Failed to create tag: $e')),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final allTags = ref.watch(tagsProvider).valueOrNull ?? [];

    // Resolve tag from expense on first load
    if (!_tagResolved && widget.expense.tagId != null) {
      _tagResolved = true;
      final tag =
          allTags.where((t) => t.id == widget.expense.tagId).firstOrNull;
      if (tag != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _selectedTag = tag);
        });
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Split')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Text(
                _fmt(widget.totalAmount),
                style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: _primary),
              ),
            ),
            const SizedBox(height: 16),
            _SplitModeToggle(
              selected: _splitMode,
              onChanged: (mode) => setState(() {
                _splitMode = mode;
                for (final c in _controllers) { c.text = ''; }
                if (mode == 'percentage') _prefillEqualPercentages();
              }),
            ),
            const SizedBox(height: 20),
            ...List.generate(
              widget.participants.length,
              (i) => _ParticipantRow(
                label: widget.participants[i].label,
                splitMode: _splitMode,
                totalAmount: widget.totalAmount,
                controller: _controllers[i],
                sumOfWeights: _splitMode == 'shares' ? _sumOfInputs : 0,
              ),
            ),

            if (!_isBalanced) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  border: Border.all(color: Colors.red.shade200),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Colors.red.shade700, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _splitMode == 'shares'
                            ? 'Enter a weight for each person'
                            : _splitMode == 'percentage'
                                ? '${_unassigned.abs().toStringAsFixed(1)}% unassigned'
                                : '${_fmt(_unassigned.abs())} unassigned',
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ),
                    if (_splitMode != 'shares')
                      TextButton(
                        onPressed: _assignToMe,
                        child: const Text('Assign to me',
                            style: TextStyle(color: _primary)),
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),
            _buildTagSection(allTags),

            if (_showNotes) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(),
                ),
              ),
            ],

            const SizedBox(height: 24),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () =>
                      setState(() => _showNotes = !_showNotes),
                  icon: const Icon(Icons.notes, size: 18),
                  label: Text(_showNotes ? 'Hide notes' : 'Notes'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Coming soon')),
                  ),
                  icon: const Icon(Icons.receipt_outlined, size: 18),
                  label: const Text('Receipt'),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: ElevatedButton(
          onPressed: (_isBalanced && !_submitting) ? _save : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
              : const Text('Save changes', style: TextStyle(fontSize: 16)),
        ),
      ),
    );
  }
}

// ── Shared sub-widgets ────────────────────────────────────────────────────────

class _SplitModeToggle extends StatelessWidget {
  const _SplitModeToggle({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final effective = selected == 'equal' ? 'percentage' : selected;
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'percentage', label: Text('%')),
        ButtonSegment(value: 'amount', label: Text('₹')),
        ButtonSegment(value: 'shares', label: Text('Shares')),
      ],
      selected: {effective},
      onSelectionChanged: (set) => onChanged(set.first),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? _primary : null),
        foregroundColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? Colors.white : null),
      ),
    );
  }
}

class _ParticipantRow extends StatelessWidget {
  const _ParticipantRow({
    required this.label,
    required this.splitMode,
    required this.totalAmount,
    required this.controller,
    this.sumOfWeights = 0,
  });

  final String label;
  final String splitMode;
  final double totalAmount;
  final TextEditingController controller;
  final double sumOfWeights;

  String? _calcSubtitle() {
    final v = double.tryParse(controller.text) ?? 0;
    if (splitMode == 'percentage' && v > 0) {
      return _fmt(totalAmount * v / 100);
    }
    if (splitMode == 'shares' && v > 0 && sumOfWeights > 0) {
      return _fmt(totalAmount * v / sumOfWeights);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final sub = _calcSubtitle();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
              child: Text(label, style: const TextStyle(fontSize: 15))),
          const SizedBox(width: 12),
          SizedBox(
            width: 130,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: controller,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d{0,2}')),
                  ],
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(
                    suffixText: splitMode == 'percentage'
                        ? '%'
                        : splitMode == 'shares'
                            ? 'pt'
                            : '₹',
                    isDense: true,
                    border: const OutlineInputBorder(),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 8),
                  ),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(
                        fontSize: 11, color: Color(0x991A1A1A)),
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

class _SinglePickerSheet extends StatelessWidget {
  const _SinglePickerSheet({
    required this.title,
    required this.participants,
    required this.selected,
  });

  final String title;
  final List<_Participant> participants;
  final _Participant? selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(title,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          const Divider(height: 1),
          ...participants.map((p) => ListTile(
                title: Text(p.label),
                trailing: selected == p
                    ? const Icon(Icons.check, color: _primary)
                    : null,
                onTap: () => Navigator.of(context).pop(p),
              )),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _MultiPickerSheet extends StatefulWidget {
  const _MultiPickerSheet({
    required this.title,
    required this.participants,
    required this.selected,
  });

  final String title;
  final List<_Participant> participants;
  final List<_Participant> selected;

  @override
  State<_MultiPickerSheet> createState() => _MultiPickerSheetState();
}

class _MultiPickerSheetState extends State<_MultiPickerSheet> {
  late List<_Participant> _selected;

  @override
  void initState() {
    super.initState();
    _selected = List.of(widget.selected);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (ctx, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(_selected),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: widget.participants.map((p) {
                  final checked = _selected.contains(p);
                  return CheckboxListTile(
                    value: checked,
                    title: Text(p.label),
                    activeColor: _primary,
                    onChanged: (_) => setState(() {
                      if (checked) {
                        _selected.remove(p);
                      } else {
                        _selected.add(p);
                      }
                    }),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
