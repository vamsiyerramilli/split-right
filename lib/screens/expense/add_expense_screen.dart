import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../models/contact.dart';
import '../../models/tag.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/tags_provider.dart';

// ── Formatting helper ────────────────────────────────────────────────────────

final _currencyFmt =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹');

String _formatAmount(double amount) => _currencyFmt.format(amount);

// ── Colours ──────────────────────────────────────────────────────────────────

const _primary = Color(0xFFFF850F);

// ── Participant model ────────────────────────────────────────────────────────

/// A participant can be the current registered user or a contact.
class _Participant {
  const _Participant({
    required this.label,
    this.userId,
    this.contactId,
  });

  final String label;
  final String? userId; // set for the logged-in user
  final String? contactId; // set for contacts

  bool get isCurrentUser => userId != null;

  @override
  bool operator ==(Object other) =>
      other is _Participant &&
      userId == other.userId &&
      contactId == other.contactId;

  @override
  int get hashCode => Object.hash(userId, contactId);
}

// ── Step 1: Amount + title screen ─────────────────────────────────────────────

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

  @override
  void initState() {
    super.initState();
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

  _Participant _currentUserParticipant() {
    final user = supabase.auth.currentUser!;
    final meta = user.userMetadata;
    final name = (meta?['name'] as String?)?.trim();
    return _Participant(
      label: (name != null && name.isNotEmpty) ? name : 'Me',
      userId: user.id,
    );
  }

  List<_Participant> _buildAllParticipants(List<Contact> contacts) {
    final me = _currentUserParticipant();
    final contactParticipants = contacts.map((c) => _Participant(
          label: c.resolvedName ?? 'Unknown',
          contactId: c.id,
        ));
    return [me, ...contactParticipants];
  }

  Future<void> _showPaidByPicker(List<Contact> contacts) async {
    final all = _buildAllParticipants(contacts);
    final selected = await showModalBottomSheet<_Participant>(
      context: context,
      builder: (ctx) => _SinglePickerSheet(
        title: 'Paid by',
        participants: all,
        selected: _paidBy,
      ),
    );
    if (selected != null) {
      setState(() => _paidBy = selected);
    }
  }

  Future<void> _showSplitWithPicker(List<Contact> contacts) async {
    final all = _buildAllParticipants(contacts);
    final selected = await showModalBottomSheet<List<_Participant>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _MultiPickerSheet(
        title: 'Split with',
        participants: all,
        selected: _splitWith,
      ),
    );
    if (selected != null) {
      setState(() => _splitWith = selected);
    }
  }

  void _proceed() {
    final amount = double.parse(_amountController.text);
    final title = _titleController.text.trim();
    final me = _currentUserParticipant();
    final paidBy = _paidBy ?? me;

    // Ensure paidBy is in splitWith if splitWith is non-empty; otherwise
    // default to just me.
    List<_Participant> participants = _splitWith.isEmpty ? [me] : _splitWith;
    if (!participants.contains(paidBy)) {
      participants = [paidBy, ...participants];
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _SplitScreen(
          totalAmount: amount,
          title: title,
          paidBy: paidBy,
          participants: participants,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(contactsProvider);
    final contacts = contactsAsync.valueOrNull ?? [];
    final me = _currentUserParticipant();
    final paidBy = _paidBy ?? me;

    return Scaffold(
      appBar: AppBar(
        title: const Text('New expense'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Amount field
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text(
                  '₹',
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: _primary,
                  ),
                ),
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
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                    ),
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

            // Title field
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

            // Paid by
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline),
              title: const Text('Paid by'),
              trailing: TextButton(
                onPressed: () => _showPaidByPicker(contacts),
                child: Text(
                  paidBy.label,
                  style: const TextStyle(color: _primary, fontSize: 15),
                ),
              ),
            ),
            const Divider(height: 1),

            // Split with
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.group_outlined),
              title: const Text('Split with'),
              trailing: GestureDetector(
                onTap: () => _showSplitWithPicker(contacts),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_splitWith.isEmpty)
                      const Text(
                        'Add people',
                        style: TextStyle(color: _primary, fontSize: 15),
                      )
                    else
                      ..._splitWith.take(3).map((p) => Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: Chip(
                              label: Text(p.label,
                                  style: const TextStyle(fontSize: 12)),
                              padding: EdgeInsets.zero,
                              visualDensity: VisualDensity.compact,
                            ),
                          )),
                    if (_splitWith.length > 3)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Chip(
                          label: Text('+${_splitWith.length - 3}',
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
          onPressed: _canProceed ? _proceed : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _primary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Next →', style: TextStyle(fontSize: 16)),
        ),
      ),
    );
  }
}

// ── Step 2: Split screen ──────────────────────────────────────────────────────

class _SplitScreen extends ConsumerStatefulWidget {
  const _SplitScreen({
    required this.totalAmount,
    required this.title,
    required this.paidBy,
    required this.participants,
  });

  final double totalAmount;
  final String title;
  final _Participant paidBy;
  final List<_Participant> participants;

  @override
  ConsumerState<_SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends ConsumerState<_SplitScreen> {
  String _splitMode = 'equal'; // 'equal' | 'percentage' | 'amount'
  late List<TextEditingController> _controllers;
  final _notesController = TextEditingController();
  bool _showNotes = false;
  bool _submitting = false;
  Tag? _selectedTag;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      widget.participants.length,
      (_) => TextEditingController(),
    );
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
    _notesController.dispose();
    super.dispose();
  }

  double get _equalShare =>
      widget.totalAmount / widget.participants.length;

  double _parsedValue(int index) =>
      double.tryParse(_controllers[index].text) ?? 0;

  double get _sumOfInputs {
    double s = 0;
    for (int i = 0; i < _controllers.length; i++) {
      s += _parsedValue(i);
    }
    return s;
  }

  double get _unassigned {
    if (_splitMode == 'equal') return 0;
    final diff = widget.totalAmount - _sumOfInputs;
    return diff.abs() < 0.005 ? 0 : diff;
  }

  bool get _isBalanced {
    if (_splitMode == 'equal') return true;
    return _unassigned.abs() < 0.005;
  }

  void _assignToMe() {
    final meIndex = widget.participants
        .indexWhere((p) => p.userId == widget.paidBy.userId);
    if (meIndex == -1) return;
    if (_splitMode == 'percentage') {
      final remaining = 100 - _sumOfInputs + _parsedValue(meIndex);
      _controllers[meIndex].text = remaining.toStringAsFixed(2);
    } else {
      final remaining =
          widget.totalAmount - _sumOfInputs + _parsedValue(meIndex);
      _controllers[meIndex].text = remaining.toStringAsFixed(2);
    }
  }

  Future<void> _showTagSelector() async {
    final tagsAsync = ref.read(tagsProvider);
    final existingTags = tagsAsync.valueOrNull ?? [];

    await showDialog<void>(
      context: context,
      builder: (ctx) => _TagDialog(
        existingTags: existingTags,
        selected: _selectedTag,
        onSelected: (tag) => setState(() => _selectedTag = tag),
        onCreateNew: (name) async {
          try {
            final newTag =
                await ref.read(tagsProvider.notifier).createTag(name);
            if (mounted) setState(() => _selectedTag = newTag);
          } catch (e) {
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text('Failed to create tag: $e')),
              );
            }
          }
        },
      ),
    );
  }

  List<Map<String, dynamic>> _buildShares() {
    final shares = <Map<String, dynamic>>[];
    for (int i = 0; i < widget.participants.length; i++) {
      final p = widget.participants[i];
      double amount;
      double? percentage;

      if (_splitMode == 'equal') {
        amount = _equalShare;
      } else if (_splitMode == 'percentage') {
        percentage = _parsedValue(i);
        amount = widget.totalAmount * percentage / 100;
      } else {
        amount = _parsedValue(i);
      }

      final share = <String, dynamic>{
        'share_amount': double.parse(amount.toStringAsFixed(2)),
      };
      if (p.userId != null) {
        share['user_id'] = p.userId;
      } else {
        share['contact_id'] = p.contactId;
      }
      if (percentage != null) {
        share['share_percentage'] =
            double.parse(percentage.toStringAsFixed(2));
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
      final payload = <String, dynamic>{
        'paid_by_user_id': widget.paidBy.userId,
        'title': widget.title,
        'total_amount': widget.totalAmount,
        'currency': 'INR',
        'split_type': _splitMode,
        'expense_date':
            DateTime.now().toIso8601String().substring(0, 10),
        'shares': _buildShares(),
        if (_selectedTag != null) 'tag_id': _selectedTag!.id,
        if (_notesController.text.trim().isNotEmpty)
          'notes': _notesController.text.trim(),
      };

      await repo.createExpense(payload);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Expense added!')),
        );
        // Pop back to root
        context.go('/');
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Split'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Total amount display
            Center(
              child: Text(
                _formatAmount(widget.totalAmount),
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: _primary,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Split mode toggle
            _SplitModeToggle(
              selected: _splitMode,
              onChanged: (mode) => setState(() {
                _splitMode = mode;
                for (final c in _controllers) {
                  c.clear();
                }
              }),
            ),
            const SizedBox(height: 20),

            // Participant rows
            ...List.generate(widget.participants.length, (i) {
              final p = widget.participants[i];
              return _ParticipantRow(
                participant: p,
                splitMode: _splitMode,
                equalAmount: _equalShare,
                controller: _controllers[i],
                totalAmount: widget.totalAmount,
              );
            }),

            // Unassigned warning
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
                        '${_formatAmount(_unassigned.abs())} unassigned',
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ),
                    TextButton(
                      onPressed: _assignToMe,
                      child: const Text(
                        'Assign to me',
                        style: TextStyle(color: _primary),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),

            // Tag selector
            Row(
              children: [
                const Text('Tag: ',
                    style: TextStyle(fontWeight: FontWeight.w500)),
                if (_selectedTag != null) ...[
                  Chip(
                    label: Text(_selectedTag!.name),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () => setState(() => _selectedTag = null),
                    backgroundColor: _primary.withValues(alpha: 0.15),
                  ),
                  const SizedBox(width: 8),
                ],
                TextButton.icon(
                  onPressed: _showTagSelector,
                  icon: const Icon(Icons.label_outline, size: 18),
                  label: Text(_selectedTag == null ? 'Add tag' : 'Change'),
                  style: TextButton.styleFrom(foregroundColor: _primary),
                ),
              ],
            ),

            // Notes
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

            // Bottom action row
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showNotes = !_showNotes),
                  icon: const Icon(Icons.notes, size: 18),
                  label: Text(_showNotes ? 'Hide notes' : 'Notes'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Coming soon')),
                    );
                  },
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
          onPressed: (_isBalanced && !_submitting) ? _submit : null,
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
              : const Text('Add expense', style: TextStyle(fontSize: 16)),
        ),
      ),
    );
  }
}

// ── Split mode toggle ─────────────────────────────────────────────────────────

class _SplitModeToggle extends StatelessWidget {
  const _SplitModeToggle({
    required this.selected,
    required this.onChanged,
  });

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'equal', label: Text('Equal')),
        ButtonSegment(value: 'percentage', label: Text('%')),
        ButtonSegment(value: 'amount', label: Text('₹')),
      ],
      selected: {selected},
      onSelectionChanged: (set) => onChanged(set.first),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return _primary;
          }
          return null;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return null;
        }),
      ),
    );
  }
}

// ── Participant row ───────────────────────────────────────────────────────────

class _ParticipantRow extends StatelessWidget {
  const _ParticipantRow({
    required this.participant,
    required this.splitMode,
    required this.equalAmount,
    required this.controller,
    required this.totalAmount,
  });

  final _Participant participant;
  final String splitMode;
  final double equalAmount;
  final TextEditingController controller;
  final double totalAmount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              participant.label,
              style: const TextStyle(fontSize: 15),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: splitMode == 'equal'
                ? Text(
                    _formatAmount(equalAmount),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _primary,
                    ),
                  )
                : TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}')),
                    ],
                    textAlign: TextAlign.right,
                    decoration: InputDecoration(
                      suffixText: splitMode == 'percentage' ? '%' : '₹',
                      isDense: true,
                      border: const OutlineInputBorder(),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 8),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Single picker bottom sheet ────────────────────────────────────────────────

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

// ── Multi picker bottom sheet ─────────────────────────────────────────────────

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
                    onChanged: (_) {
                      setState(() {
                        if (checked) {
                          _selected.remove(p);
                        } else {
                          _selected.add(p);
                        }
                      });
                    },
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

// ── Tag dialog ────────────────────────────────────────────────────────────────

class _TagDialog extends StatefulWidget {
  const _TagDialog({
    required this.existingTags,
    required this.selected,
    required this.onSelected,
    required this.onCreateNew,
  });

  final List<Tag> existingTags;
  final Tag? selected;
  final ValueChanged<Tag> onSelected;
  final Future<void> Function(String name) onCreateNew;

  @override
  State<_TagDialog> createState() => _TagDialogState();
}

class _TagDialogState extends State<_TagDialog> {
  final _newTagController = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _newTagController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select tag'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.existingTags.isNotEmpty) ...[
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: widget.existingTags.map((tag) {
                    final isSelected = widget.selected?.id == tag.id;
                    return ListTile(
                      title: Text(tag.name),
                      trailing: isSelected
                          ? const Icon(Icons.check, color: _primary)
                          : null,
                      onTap: () {
                        widget.onSelected(tag);
                        Navigator.of(context).pop();
                      },
                    );
                  }).toList(),
                ),
              ),
              const Divider(),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newTagController,
                    decoration: const InputDecoration(
                      labelText: 'New tag name',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
                const SizedBox(width: 8),
                _creating
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : IconButton(
                        icon: const Icon(Icons.add, color: _primary),
                        onPressed: () async {
                          final name = _newTagController.text.trim();
                          if (name.isEmpty) return;
                          final nav = Navigator.of(context);
                          setState(() => _creating = true);
                          await widget.onCreateNew(name);
                          if (!mounted) return;
                          setState(() => _creating = false);
                          nav.pop();
                        },
                      ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
