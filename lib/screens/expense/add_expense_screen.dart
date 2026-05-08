import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../models/contact.dart';
import '../../models/tag.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/tags_provider.dart';
import '../../repositories/contacts_repository.dart';

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt(double v) => _currencyFmt.format(v);

const _primary = Color(0xFF61428A);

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

// ── Step 1: Amount + title ────────────────────────────────────────────────────

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key});

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _amountController = TextEditingController();
  final _titleController = TextEditingController();
  _Participant? _paidBy;
  List<_Participant> _splitWith = [];
  // Persisted across forward/back navigation
  Tag? _pendingTag;
  String _pendingNotes = '';

  @override
  void initState() {
    super.initState();
    _amountController.addListener(_rebuild);
    _titleController.addListener(_rebuild);
    // Pre-select Me so the picker shows them checked by default
    final user = supabase.auth.currentUser!;
    final name = (user.userMetadata?['name'] as String?)?.trim();
    _splitWith = [_Participant(
      label: (name != null && name.isNotEmpty) ? name : 'Me',
      userId: user.id,
    )];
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
    return amount > 0;
  }

  String _defaultTitle() {
    final hour = DateTime.now().hour;
    final day = _dayName(DateTime.now().weekday);
    if (hour >= 5 && hour < 11) return '$day morning expense';
    if (hour >= 11 && hour < 14) return '$day lunch expense';
    if (hour >= 14 && hour < 17) return '$day afternoon expense';
    if (hour >= 17 && hour < 21) return '$day evening expense';
    return '$day night expense';
  }

  String _dayName(int weekday) {
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[weekday - 1];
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

  Future<void> _pickPaidBy(List<Contact> contacts) async {
    final selected = await showModalBottomSheet<_Participant>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _SinglePickerSheet(title: 'Paid by', participants: _all(contacts), selected: _paidBy),
    );
    ref.invalidate(contactsProvider);
    if (selected != null) {
      setState(() {
        _paidBy = selected;
        // Auto-add payer to split if not already present
        if (!_splitWith.contains(selected)) {
          _splitWith = [selected, ..._splitWith];
        }
      });
    }
  }

  Future<void> _pickSplitWith(List<Contact> contacts) async {
    final selected = await showModalBottomSheet<List<_Participant>>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _MultiPickerSheet(title: 'Split with', participants: _all(contacts), selected: _splitWith),
    );
    ref.invalidate(contactsProvider);
    if (selected != null) setState(() => _splitWith = selected);
  }

  Future<void> _proceed() async {
    final amount = double.parse(_amountController.text);
    final title = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : _defaultTitle();
    final me = _me();
    final paidBy = _paidBy ?? me;
    final participants = _splitWith.isEmpty ? [me] : _splitWith;

    // Warn only when the only participant is the current user (no one else to split with)
    final onlyMe = participants.length == 1 && participants.first.userId == me.userId;
    if (onlyMe) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Just you?'),
          content: const Text(
              "You haven't added anyone else to split with. Continue solo, or go back to add people?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Add people'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: _primary, foregroundColor: Colors.white),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _SplitScreen(
        totalAmount: amount,
        title: title,
        paidBy: paidBy,
        participants: participants,
        initialTag: _pendingTag,
        initialNotes: _pendingNotes,
        onTagChanged: (t) { _pendingTag = t; },
        onNotesChanged: (n) { _pendingNotes = n; },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    final paidBy = _paidBy ?? _me();

    return Scaffold(
      appBar: AppBar(
        title: const Text('New expense'),
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => context.pop()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  '₹',
                  style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: _primary),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                    ],
                    style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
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
                hintText: 'Optional',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.group_outlined),
              title: const Text('Split with'),
              trailing: TextButton(
                onPressed: () => _pickSplitWith(contacts),
                child: Text(
                  _splitWith.isEmpty
                      ? 'Add people'
                      : '${_splitWith.length} ${_splitWith.length == 1 ? 'person' : 'people'}',
                  style: const TextStyle(color: _primary, fontSize: 15),
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: const Text('Paid by'),
              trailing: TextButton(
                onPressed: () => _pickPaidBy(contacts),
                child: Text(paidBy.label, style: const TextStyle(color: _primary, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: ElevatedButton(
          onPressed: _canProceed ? _proceed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Next →', style: TextStyle(fontSize: 16)),
        ),
      ),
    );
  }
}

// ── Step 2: Split ─────────────────────────────────────────────────────────────

class _SplitScreen extends ConsumerStatefulWidget {
  const _SplitScreen({
    required this.totalAmount,
    required this.title,
    required this.paidBy,
    required this.participants,
    this.initialTag,
    this.initialNotes = '',
    this.onTagChanged,
    this.onNotesChanged,
  });

  final double totalAmount;
  final String title;
  final _Participant paidBy;
  final List<_Participant> participants;
  final Tag? initialTag;
  final String initialNotes;
  final ValueChanged<Tag?>? onTagChanged;
  final ValueChanged<String>? onNotesChanged;

  @override
  ConsumerState<_SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends ConsumerState<_SplitScreen> {
  // Default: percentage, pre-filled with equal values
  String _splitMode = 'percentage';
  late List<TextEditingController> _controllers;
  final _notesController = TextEditingController();
  bool _submitting = false;
  Tag? _selectedTag;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
        widget.participants.length, (_) => TextEditingController());
    _prefillEqualPercentages();
    for (final c in _controllers) { c.addListener(_rebuild); }
    // Restore tag/notes from parent (survives back-navigation)
    _selectedTag = widget.initialTag;
    if (widget.initialNotes.isNotEmpty) {
      _notesController.text = widget.initialNotes;
    }
    _notesController.addListener(() {
      widget.onNotesChanged?.call(_notesController.text);
    });
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    for (final c in _controllers) { c.dispose(); }
    _notesController.dispose();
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

  // 'percentage': distance from 100; 'amount': distance from total; 'shares': 0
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
        sharePercentage = _val(i); // weight stored in share_percentage
        amount = weightSum > 0 ? widget.totalAmount * sharePercentage / weightSum : 0;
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

  Future<void> _submit() async {
    if (!_isBalanced || _submitting) return;
    setState(() => _submitting = true);
    try {
      final repo = ref.read(expensesRepositoryProvider);
      await repo.createExpense({
        if (widget.paidBy.userId != null) 'paid_by_user_id': widget.paidBy.userId,
        if (widget.paidBy.contactId != null) 'paid_by_contact_id': widget.paidBy.contactId,
        'title': widget.title,
        'total_amount': widget.totalAmount,
        'currency': 'INR',
        'split_type': _splitMode,
        'expense_date': DateTime.now().toIso8601String().substring(0, 10),
        'shares': _buildShares(),
        if (_selectedTag != null) 'tag_id': _selectedTag!.id,
        if (_notesController.text.trim().isNotEmpty)
          'notes': _notesController.text.trim(),
      });
      ref.invalidate(sharesWithContextProvider);
      ref.invalidate(homeDataProvider);
      ref.invalidate(ledgerEntriesProvider);
      ref.invalidate(contactLedgerProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Expense added!')));
        context.go('/');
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
    final allTags = ref.watch(tagsProvider).valueOrNull ?? [];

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
                    fontSize: 32, fontWeight: FontWeight.bold, color: _primary),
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

            // Unassigned / incomplete warning
            if (!_isBalanced) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Color(0xFFFCECEB),
                  border: Border.all(color: Color(0xFFF0B0AD)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        color: Color(0xFFD45248), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _splitMode == 'shares'
                            ? 'Enter a weight for each person'
                            : _splitMode == 'percentage'
                                ? '${_unassigned.abs().toStringAsFixed(1)}% unassigned'
                                : '${_fmt(_unassigned.abs())} unassigned',
                        style: TextStyle(color: Color(0xFFD45248)),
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
            Row(
              children: [
                Expanded(
                  child: _TagPill(
                    selectedTag: _selectedTag,
                    allTags: allTags,
                    onTagChanged: (tag) {
                      setState(() => _selectedTag = tag);
                      widget.onTagChanged?.call(tag);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _NotesPill(
                    controller: _notesController,
                    onChanged: () => setState(() {}),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: ElevatedButton(
          onPressed: (_isBalanced && !_submitting) ? _submit : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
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
              : const Text('Add expense', style: TextStyle(fontSize: 16)),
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
    return Container(
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary, width: 1.5),
      ),
      child: Row(
        children: [
          _ToggleSegment(
            label: '%',
            value: 'percentage',
            selected: effective == 'percentage',
            onTap: () => onChanged('percentage'),
            position: _SegmentPosition.first,
          ),
          Container(width: 1, color: AppColors.primary),
          _ToggleSegment(
            label: '₹',
            value: 'amount',
            selected: effective == 'amount',
            onTap: () => onChanged('amount'),
            position: _SegmentPosition.middle,
          ),
          Container(width: 1, color: AppColors.primary),
          _ToggleSegment(
            label: 'Shares',
            value: 'shares',
            selected: effective == 'shares',
            onTap: () => onChanged('shares'),
            position: _SegmentPosition.last,
          ),
        ],
      ),
    );
  }
}

enum _SegmentPosition { first, middle, last }

class _ToggleSegment extends StatelessWidget {
  const _ToggleSegment({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
    required this.position,
  });

  final String label;
  final String value;
  final bool selected;
  final VoidCallback onTap;
  final _SegmentPosition position;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.horizontal(
      left: position == _SegmentPosition.first
          ? const Radius.circular(10.5)
          : Radius.zero,
      right: position == _SegmentPosition.last
          ? const Radius.circular(10.5)
          : Radius.zero,
    );
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: double.infinity,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.transparent,
            borderRadius: radius,
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.textOnDark : AppColors.generalText,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Row for one participant: name on the left, input on the right.
/// For percentage and shares modes a calculated ₹ amount is shown below the input.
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
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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

class _SinglePickerSheet extends StatefulWidget {
  const _SinglePickerSheet({
    required this.title,
    required this.participants,
    required this.selected,
  });

  final String title;
  final List<_Participant> participants;
  final _Participant? selected;

  @override
  State<_SinglePickerSheet> createState() => _SinglePickerSheetState();
}

class _SinglePickerSheetState extends State<_SinglePickerSheet> {
  late List<_Participant> _participants;

  @override
  void initState() {
    super.initState();
    _participants = List.of(widget.participants);
  }

  Future<void> _addNewContact() async {
    final nameController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New contact'),
          content: TextField(
            controller: nameController,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Name'),
            onChanged: (_) => setDialogState(() {}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: nameController.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(ctx).pop(true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final name = nameController.text.trim();
    if (name.isEmpty) return;

    try {
      final contact = await ContactsRepository()
          .addContact(displayName: name, phoneNumber: null);
      final newParticipant = _Participant(label: name, contactId: contact.id);
      setState(() => _participants.add(newParticipant));
      if (mounted) Navigator.of(context).pop(newParticipant);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to add contact: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (ctx, scrollController) => SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(widget.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_add_outlined, color: _primary),
                    title: const Text('Add new contact',
                        style: TextStyle(color: _primary)),
                    onTap: _addNewContact,
                  ),
                  const Divider(height: 1),
                  ..._participants.map((p) => ListTile(
                        title: Text(p.label),
                        trailing: widget.selected == p
                            ? const Icon(Icons.check, color: _primary)
                            : null,
                        onTap: () => Navigator.of(context).pop(p),
                      )),
                ],
              ),
            ),
          ],
        ),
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
  late List<_Participant> _participants;

  @override
  void initState() {
    super.initState();
    _selected = List.of(widget.selected);
    _participants = List.of(widget.participants);
  }

  Future<void> _addNewContact() async {
    final nameController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New contact'),
          content: TextField(
            controller: nameController,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'Name'),
            onChanged: (_) => setDialogState(() {}),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: nameController.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(ctx).pop(true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final name = nameController.text.trim();
    if (name.isEmpty) return;

    try {
      final contact = await ContactsRepository()
          .addContact(displayName: name, phoneNumber: null);
      final newParticipant = _Participant(label: name, contactId: contact.id);
      setState(() {
        _participants.add(newParticipant);
        _selected.add(newParticipant);
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to add contact: $e')));
      }
    }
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
                children: [
                  ..._participants.map((p) {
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
                  }),
                  ListTile(
                    leading: const Icon(Icons.person_add_outlined,
                        color: _primary),
                    title: const Text('Add new contact',
                        style: TextStyle(color: _primary)),
                    onTap: _addNewContact,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tag & Notes pills ─────────────────────────────────────────────────────────

class _TagPill extends StatelessWidget {
  const _TagPill({
    required this.selectedTag,
    required this.allTags,
    required this.onTagChanged,
  });

  final Tag? selectedTag;
  final List<Tag> allTags;
  final ValueChanged<Tag?> onTagChanged;

  Future<void> _open(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _TagPickerSheet(
        allTags: allTags,
        selectedTag: selectedTag,
        onTagChanged: onTagChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasTag = selectedTag != null;
    return OutlinedButton.icon(
      onPressed: () => _open(context),
      icon: Icon(hasTag ? Icons.label : Icons.label_outline, size: 16),
      label: Text(
        hasTag ? selectedTag!.name : 'Tag',
        overflow: TextOverflow.ellipsis,
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: hasTag ? AppColors.highlights : null,
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
    );
  }
}

class _NotesPill extends StatelessWidget {
  const _NotesPill({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final VoidCallback onChanged;

  Future<void> _open(BuildContext context) async {
    final tmp = TextEditingController(text: controller.text);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20, right: 20, top: 20,
          bottom: MediaQuery.viewInsetsOf(ctx).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Notes',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: AppColors.generalText)),
            const SizedBox(height: 12),
            TextField(
              controller: tmp,
              autofocus: true,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Add a note…',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                controller.text = tmp.text;
                onChanged();
                Navigator.of(ctx).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnDark,
                minimumSize: const Size(0, 48),
              ),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
    tmp.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasNotes = controller.text.isNotEmpty;
    return OutlinedButton.icon(
      onPressed: () => _open(context),
      icon: const Icon(Icons.notes, size: 16),
      label: const Text('Notes'),
      style: OutlinedButton.styleFrom(
        backgroundColor: hasNotes ? AppColors.highlights : null,
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.primary),
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      ),
    );
  }
}

class _TagPickerSheet extends StatefulWidget {
  const _TagPickerSheet({
    required this.allTags,
    required this.selectedTag,
    required this.onTagChanged,
  });
  final List<Tag> allTags;
  final Tag? selectedTag;
  final ValueChanged<Tag?> onTagChanged;

  @override
  State<_TagPickerSheet> createState() => _TagPickerSheetState();
}

class _TagPickerSheetState extends State<_TagPickerSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.trim();
    final filtered = query.isEmpty
        ? widget.allTags
        : widget.allTags
            .where((t) => t.name.toLowerCase().contains(query.toLowerCase()))
            .toList();
    final showCreate = query.isNotEmpty &&
        !widget.allTags
            .any((t) => t.name.toLowerCase() == query.toLowerCase());

    return Padding(
      padding: EdgeInsets.only(
        left: 16, right: 16, top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Search or create tag…',
              prefixIcon: Icon(Icons.search, size: 18),
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          if (widget.selectedTag != null)
            ListTile(
              dense: true,
              leading: const Icon(Icons.close, size: 16, color: AppColors.negative),
              title: const Text('Remove tag',
                  style: TextStyle(color: AppColors.negative)),
              onTap: () {
                widget.onTagChanged(null);
                Navigator.of(context).pop();
              },
            ),
          ...filtered.map((tag) => ListTile(
                dense: true,
                leading: Icon(
                  Icons.label_outline,
                  size: 16,
                  color: tag == widget.selectedTag
                      ? AppColors.primary
                      : AppColors.generalText,
                ),
                title: Text(tag.name),
                trailing: tag == widget.selectedTag
                    ? const Icon(Icons.check, size: 16, color: AppColors.primary)
                    : null,
                onTap: () {
                  widget.onTagChanged(tag);
                  Navigator.of(context).pop();
                },
              )),
          if (showCreate)
            ListTile(
              dense: true,
              leading:
                  const Icon(Icons.add, size: 16, color: AppColors.primary),
              title: Text('Create "$query"',
                  style: const TextStyle(color: AppColors.primary)),
              onTap: () {
                widget.onTagChanged(Tag(
                  id: '',
                  name: query,
                  createdByUserId: '',
                  createdAt: DateTime.now(),
                ));
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }
}
