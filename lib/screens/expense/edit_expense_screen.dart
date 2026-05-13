import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/supabase/client.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/monogram_avatar.dart';
import '../../core/widgets/v2_buttons.dart';
import '../../core/widgets/v2_tag_chip.dart';
import '../../models/contact.dart';
import '../../models/expense.dart';
import '../../models/tag.dart';
import '../../providers/contact_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/ledger_provider.dart';
import '../../providers/tags_provider.dart';
import '../../repositories/contacts_repository.dart';

final _currencyFmt2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹');
String _fmt2(double v) => _currencyFmt2.format(v);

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

// ── Step 1: Edit amount + description + paid by + split with + tag + notes ────

class _EditStep1Screen extends ConsumerStatefulWidget {
  const _EditStep1Screen({required this.expense});

  final Expense expense;

  @override
  ConsumerState<_EditStep1Screen> createState() => _EditStep1ScreenState();
}

class _EditStep1ScreenState extends ConsumerState<_EditStep1Screen> {
  late final TextEditingController _amountController;
  late final TextEditingController _titleController;
  final _amountFocusNode = FocusNode();
  _Participant? _paidBy;
  List<_Participant> _splitWith = [];
  Tag? _pendingTag;
  String _pendingNotes = '';
  bool _tagResolved = false;

  // Track whether any field has changed from pre-filled values
  bool _touched = false;

  // Preserve split state across back/forward navigation
  String? _savedSplitMode;
  List<String>? _savedSplitValues;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
        text: widget.expense.totalAmount.toStringAsFixed(2));
    _titleController = TextEditingController(text: widget.expense.title);
    _pendingNotes = widget.expense.notes ?? '';

    _amountController.addListener(_onFieldChanged);
    _titleController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    if (!_touched) setState(() => _touched = true);
    setState(() {});
  }

  @override
  void dispose() {
    _amountController.dispose();
    _titleController.dispose();
    _amountFocusNode.dispose();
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
      isScrollControlled: true,
      builder: (_) => _SinglePickerSheet(
        title: 'Paid by',
        participants: _all(contacts),
        selected: _initialPaidBy(contacts),
      ),
    );
    if (selected != null) {
      setState(() {
        _paidBy = selected;
        _touched = true;
      });
    }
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
    if (selected != null) {
      setState(() {
        _splitWith = selected;
        _touched = true;
      });
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_touched) return true;
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _DiscardSheet(),
    );
    return result == true;
  }

  void _proceed(List<Contact> contacts) {
    final amount = double.parse(_amountController.text);
    final title = _titleController.text.trim();
    final paidBy = _initialPaidBy(contacts);
    var participants = _initialSplitWith(contacts);
    if (!participants.contains(paidBy)) {
      participants = [paidBy, ...participants];
    }

    Navigator.of(context).push(MaterialPageRoute<_SplitResult>(
      builder: (_) => _EditSplitScreen(
        expense: widget.expense,
        totalAmount: amount,
        title: title,
        paidBy: paidBy,
        participants: participants,
        tag: _pendingTag,
        notes: _pendingNotes,
        initialSplitMode: _savedSplitMode,
        initialSplitValues: _savedSplitValues,
      ),
    )).then((result) {
      if (result == null || !mounted) return;
      if (result.saved) {
        context.pop(); // pop EditExpenseScreen after successful save
        return;
      }
      setState(() {
        _savedSplitMode = result.splitMode;
        _savedSplitValues = result.splitValues;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final contacts = ref.watch(contactsProvider).valueOrNull ?? [];
    final allTags = ref.watch(tagsProvider).valueOrNull ?? [];

    // Resolve tag from expense on first load
    if (!_tagResolved && widget.expense.tagId != null) {
      _tagResolved = true;
      final tag = allTags.where((t) => t.id == widget.expense.tagId).firstOrNull;
      if (tag != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _pendingTag = tag);
        });
      }
    }

    final paidBy = _initialPaidBy(contacts);
    final splitWith = _initialSplitWith(contacts);
    final splitNames = splitWith.isEmpty
        ? 'Add people'
        : splitWith.length == 1
            ? splitWith.first.label
            : '${splitWith.length} people';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _confirmDiscard();
        if (ok && mounted) {
          // ignore: use_build_context_synchronously
          context.pop();
        }
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: AppColors.surface,
          resizeToAvoidBottomInset: true,
          appBar: AppBar(
            title: const Text('Edit expense'),
            leading: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () async {
                final ok = await _confirmDiscard();
                if (ok && mounted) {
                  // ignore: use_build_context_synchronously
                  context.pop();
                }
              },
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                // ── Amount area ───────────────────────────────────────────
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _amountFocusNode.requestFocus(),
                  child: SizedBox(
                    height: 80,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '₹',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 180,
                          child: TextField(
                            controller: _amountController,
                            focusNode: _amountFocusNode,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,2}')),
                            ],
                            textAlign: TextAlign.left,
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                            decoration: InputDecoration(
                              hintText: '0.00',
                              hintStyle: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: AppColors.generalText
                                    .withValues(alpha: 0.3),
                              ),
                              border: InputBorder.none,
                              isCollapsed: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                TextField(
                  controller: _titleController,
                  keyboardType: TextInputType.text,
                  style: const TextStyle(
                      fontSize: 16, color: AppColors.generalText),
                  decoration: InputDecoration(
                    hintText: "What's this for?",
                    hintStyle: TextStyle(
                      fontSize: 16,
                      color: AppColors.generalText.withValues(alpha: 0.4),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                          color: AppColors.primary, width: 1.5),
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                _PickerRow(
                  icon: Icons.person_rounded,
                  label: 'Paid by',
                  trailingText: paidBy.label,
                  onTap: () => _pickPaidBy(contacts),
                ),
                const Divider(height: 1, color: AppColors.border),

                _PickerRow(
                  icon: Icons.group_rounded,
                  label: 'Split with',
                  trailingText: splitNames,
                  onTap: () => _pickSplitWith(contacts),
                ),
                const Divider(height: 1, color: AppColors.border),

                const SizedBox(height: 16),

                _TagNotesPillRow(
                  selectedTag: _pendingTag,
                  notes: _pendingNotes,
                  onTagChanged: (t) => setState(() {
                    _pendingTag = t;
                    _touched = true;
                  }),
                  onNotesChanged: (n) => setState(() {
                    _pendingNotes = n;
                    _touched = true;
                  }),
                ),
              ],
            ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: V2PrimaryButton(
                      label: 'Next →',
                      onPressed: _canProceed ? () => _proceed(contacts) : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Discard confirmation sheet ────────────────────────────────────────────────

class _DiscardSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Discard changes?',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.generalText,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Your edits won\'t be saved.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.generalText.withValues(alpha: 0.6),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          V2DestructiveButton(
            label: 'Discard',
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: 12),
          V2TextButton(
            label: 'Keep editing',
            onPressed: () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}

// ── Picker row ────────────────────────────────────────────────────────────────

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.icon,
    required this.label,
    required this.trailingText,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String trailingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.generalText,
              ),
            ),
            const Spacer(),
            Text(
              trailingText,
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tag + Notes pills row ─────────────────────────────────────────────────────

class _TagNotesPillRow extends StatelessWidget {
  const _TagNotesPillRow({
    required this.selectedTag,
    required this.notes,
    required this.onTagChanged,
    required this.onNotesChanged,
  });

  final Tag? selectedTag;
  final String notes;
  final ValueChanged<Tag?> onTagChanged;
  final ValueChanged<String> onNotesChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _TagPill(
            selectedTag: selectedTag,
            onTagChanged: onTagChanged,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _NotesPill(
            notes: notes,
            onNotesChanged: onNotesChanged,
          ),
        ),
      ],
    );
  }
}

class _TagPill extends ConsumerWidget {
  const _TagPill({required this.selectedTag, required this.onTagChanged});

  final Tag? selectedTag;
  final ValueChanged<Tag?> onTagChanged;

  Future<void> _open(BuildContext context, List<Tag> allTags) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TagPickerSheet(
        allTags: allTags,
        selectedTag: selectedTag,
        onTagChanged: onTagChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allTags = ref.watch(tagsProvider).valueOrNull ?? [];
    final hasTag = selectedTag != null;

    return GestureDetector(
      onTap: () => _open(context, allTags),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.primary),
          borderRadius: BorderRadius.circular(22),
          color: hasTag ? AppColors.highlights : Colors.transparent,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            if (hasTag) ...[
              V2TagChip(tagName: selectedTag!.name),
            ] else ...[
              const Icon(Icons.label_rounded,
                  size: 16, color: AppColors.primary),
              const SizedBox(width: 6),
              const Text(
                'Tag',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NotesPill extends StatelessWidget {
  const _NotesPill({required this.notes, required this.onNotesChanged});

  final String notes;
  final ValueChanged<String> onNotesChanged;

  Future<void> _open(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _NotesSheet(
        initialNotes: notes,
        onNotesChanged: onNotesChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasNotes = notes.isNotEmpty;
    return GestureDetector(
      onTap: () => _open(context),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.primary),
          borderRadius: BorderRadius.circular(22),
          color: hasNotes ? AppColors.highlights : Colors.transparent,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            const Icon(Icons.notes_rounded,
                size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                hasNotes ? notes : 'Notes',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.primary,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Notes sheet ───────────────────────────────────────────────────────────────

class _NotesSheet extends StatefulWidget {
  const _NotesSheet(
      {required this.initialNotes, required this.onNotesChanged});
  final String initialNotes;
  final ValueChanged<String> onNotesChanged;

  @override
  State<_NotesSheet> createState() => _NotesSheetState();
}

class _NotesSheetState extends State<_NotesSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialNotes);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Notes',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.generalText,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLines: 4,
              style:
                  const TextStyle(fontSize: 16, color: AppColors.generalText),
              decoration: InputDecoration(
                hintText: 'Add a note…',
                filled: true,
                fillColor: AppColors.surfaceElevated,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: AppColors.primary, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 16),
            V2PrimaryButton(
              label: 'Done',
              onPressed: () {
                widget.onNotesChanged(_controller.text);
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tag picker sheet ──────────────────────────────────────────────────────────

class _TagPickerSheet extends ConsumerStatefulWidget {
  const _TagPickerSheet({
    required this.allTags,
    required this.selectedTag,
    required this.onTagChanged,
  });
  final List<Tag> allTags;
  final Tag? selectedTag;
  final ValueChanged<Tag?> onTagChanged;

  @override
  ConsumerState<_TagPickerSheet> createState() => _TagPickerSheetState();
}

class _TagPickerSheetState extends ConsumerState<_TagPickerSheet> {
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

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Search or create tag…',
              prefixIcon: const Icon(Icons.search_rounded, size: 18),
              isDense: true,
              filled: true,
              fillColor: AppColors.surfaceElevated,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          if (widget.selectedTag != null)
            ListTile(
              dense: true,
              leading: const Icon(Icons.close_rounded,
                  size: 16, color: AppColors.negative),
              title: const Text('Remove tag',
                  style: TextStyle(color: AppColors.negative)),
              onTap: () {
                widget.onTagChanged(null);
                Navigator.of(context).pop();
              },
            ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.4,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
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
                          ? const Icon(Icons.check_rounded,
                              size: 16, color: AppColors.primary)
                          : null,
                      onTap: () {
                        widget.onTagChanged(tag);
                        Navigator.of(context).pop();
                      },
                    )),
                if (showCreate)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.add_rounded,
                        size: 16, color: AppColors.primary),
                    title: Text('Create "$query"',
                        style: const TextStyle(color: AppColors.primary)),
                    onTap: () async {
                      final name = query;
                      try {
                        final newTag = await ref
                            .read(tagsProvider.notifier)
                            .createTag(name);
                        widget.onTagChanged(newTag);
                      } catch (_) {
                        widget.onTagChanged(Tag(
                          id: '',
                          name: name,
                          createdByUserId: '',
                          createdAt: DateTime.now(),
                        ));
                      }
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Split result (passed back from Step 2) ────────────────────────────────────

class _SplitResult {
  const _SplitResult(
      {required this.splitMode,
      required this.splitValues,
      this.saved = false});
  final String splitMode;
  final List<String> splitValues;
  final bool saved;
}

// ── Step 2: Edit split ────────────────────────────────────────────────────────

class _EditSplitScreen extends ConsumerStatefulWidget {
  const _EditSplitScreen({
    required this.expense,
    required this.totalAmount,
    required this.title,
    required this.paidBy,
    required this.participants,
    this.tag,
    this.notes = '',
    this.initialSplitMode,
    this.initialSplitValues,
  });

  final Expense expense;
  final double totalAmount;
  final String title;
  final _Participant paidBy;
  final List<_Participant> participants;
  final Tag? tag;
  final String notes;
  final String? initialSplitMode;
  final List<String>? initialSplitValues;

  @override
  ConsumerState<_EditSplitScreen> createState() => _EditSplitScreenState();
}

class _EditSplitScreenState extends ConsumerState<_EditSplitScreen> {
  late String _splitMode;
  late List<TextEditingController> _controllers;
  bool _submitting = false;
  Tag? _selectedTag;
  bool _tagResolved = false;

  @override
  void initState() {
    super.initState();
    // 'equal' is a legacy value — treat it as 'percentage'
    _splitMode = widget.initialSplitMode ??
        (widget.expense.splitType == 'equal'
            ? 'percentage'
            : widget.expense.splitType);

    _controllers = List.generate(widget.participants.length, (i) {
      final p = widget.participants[i];
      String initial = '';
      for (final share in widget.expense.shares) {
        final matchUser = p.userId != null && share.userId == p.userId;
        final matchContact =
            p.contactId != null && share.contactId == p.contactId;
        if (matchUser || matchContact) {
          if (_splitMode == 'percentage') {
            final pct = share.sharePercentage;
            if (pct != null && pct > 0) {
              initial = pct.toStringAsFixed(2);
            } else if (widget.expense.totalAmount > 0) {
              initial = (share.shareAmount / widget.expense.totalAmount * 100)
                  .toStringAsFixed(2);
            }
          } else if (_splitMode == 'shares') {
            initial = (share.sharePercentage ?? 1).toStringAsFixed(2);
          } else {
            initial = share.shareAmount.toStringAsFixed(2);
          }
          break;
        }
      }
      return TextEditingController(text: initial);
    });

    // If restoring saved values, overwrite the above
    if (widget.initialSplitValues != null &&
        widget.initialSplitValues!.length == widget.participants.length) {
      for (int i = 0; i < _controllers.length; i++) {
        _controllers[i].text = widget.initialSplitValues![i];
      }
    } else if (widget.expense.splitType == 'equal') {
      _prefillEqualPercentages();
    }

    for (final c in _controllers) {
      c.addListener(_rebuild);
    }

    _selectedTag = widget.tag;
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

  List<Map<String, dynamic>> _buildShares() {
    final shares = <Map<String, dynamic>>[];
    final weightSum = _splitMode == 'shares' ? _sumOfInputs : 0.0;
    final n = widget.participants.length;
    double runningAmountSum = 0;

    for (int i = 0; i < n; i++) {
      final p = widget.participants[i];
      final isLast = i == n - 1;
      double amount;
      double? sharePercentage;

      if (_splitMode == 'percentage') {
        sharePercentage = _val(i);
        if (isLast) {
          amount = widget.totalAmount - runningAmountSum;
        } else {
          amount = double.parse(
              (widget.totalAmount * sharePercentage / 100).toStringAsFixed(2));
          runningAmountSum += amount;
        }
      } else if (_splitMode == 'shares') {
        sharePercentage = _val(i);
        if (isLast) {
          amount = widget.totalAmount - runningAmountSum;
        } else {
          amount = double.parse(
              (weightSum > 0
                      ? widget.totalAmount * sharePercentage / weightSum
                      : 0)
                  .toStringAsFixed(2));
          runningAmountSum += amount;
        }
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
    if (_isOver || _submitting) return;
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
        if (_selectedTag != null && _selectedTag!.id.isNotEmpty)
          'tag_id': _selectedTag!.id,
        if (widget.notes.trim().isNotEmpty) 'notes': widget.notes.trim(),
      });
      ref.invalidate(sharesWithContextProvider);
      ref.invalidate(expenseDetailProvider(widget.expense.id));
      ref.invalidate(homeDataProvider);
      ref.invalidate(ledgerEntriesProvider);
      ref.invalidate(contactLedgerProvider);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Expense updated!')));
        Navigator.of(context).pop(
          const _SplitResult(splitMode: '', splitValues: [], saved: true),
        );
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

    // Resolve tag from expense on first load
    if (!_tagResolved && widget.expense.tagId != null && _selectedTag == null) {
      _tagResolved = true;
      final tag =
          allTags.where((t) => t.id == widget.expense.tagId).firstOrNull;
      if (tag != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _selectedTag = tag);
        });
      }
    }

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: AppColors.surface,
        resizeToAvoidBottomInset: true,
        appBar: AppBar(title: const Text('Split')),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Amount display
                    Center(
                      child: Text(
                        _fmt2(widget.totalAmount),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Split mode toggle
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
                    const SizedBox(height: 12),

                    // Person rows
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

                    // Split equally button (below rows)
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
                        child: const Text(
                          'Split equally',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Sticky validation bar + save button
            _StickyValidationBar(
              splitMode: _splitMode,
              unassigned: _unassigned,
              isBalanced: _isBalanced,
              isOver: _isOver,
              totalAmount: widget.totalAmount,
              participantCount: widget.participants.length,
              sumOfInputs: _sumOfInputs,
              submitting: _submitting,
              onSave: _save,
              saveLabel: 'Update',
            ),
          ],
        ),
      ),
    );
  }
}

// ── Split mode toggle ─────────────────────────────────────────────────────────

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
          value: 'percentage',
          active: effective == 'percentage',
          onTap: () => onChanged('percentage'),
        ),
        const SizedBox(width: 8),
        _SplitPill(
          label: '₹',
          value: 'amount',
          active: effective == 'amount',
          onTap: () => onChanged('amount'),
        ),
        const SizedBox(width: 8),
        _SplitPill(
          label: 'Shares',
          value: 'shares',
          active: effective == 'shares',
          onTap: () => onChanged('shares'),
        ),
      ],
    );
  }
}

class _SplitPill extends StatelessWidget {
  const _SplitPill({
    required this.label,
    required this.value,
    required this.active,
    required this.onTap,
  });

  final String label;
  final String value;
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
            color: active ? AppColors.primary : AppColors.highlights,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: active ? AppColors.onPrimary : AppColors.generalText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Person row ────────────────────────────────────────────────────────────────

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.participant,
    required this.splitMode,
    required this.totalAmount,
    required this.controller,
    this.sumOfWeights = 0,
  });

  final _Participant participant;
  final String splitMode;
  final double totalAmount;
  final TextEditingController controller;
  final double sumOfWeights;

  String? _calcEquiv() {
    final v = double.tryParse(controller.text) ?? 0;
    if (splitMode == 'percentage' && v > 0) {
      return _fmt2(totalAmount * v / 100);
    }
    if (splitMode == 'shares' && v > 0 && sumOfWeights > 0) {
      return _fmt2(totalAmount * v / sumOfWeights);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final equiv = _calcEquiv();
    final String? prefixText = splitMode == 'amount' ? '₹ ' : null;
    final String? suffixText = splitMode == 'percentage'
        ? ' %'
        : splitMode == 'shares'
            ? ' pt'
            : null;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MonogramAvatar(displayName: participant.label, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  participant.label,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.generalText,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 120,
                child: TextFormField(
                  controller: controller,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d{0,2}')),
                  ],
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontSize: 17,
                    color: AppColors.generalText,
                  ),
                  decoration: InputDecoration(
                    prefixText: prefixText,
                    suffixText: suffixText,
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide:
                          const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide:
                          const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(
                          color: AppColors.primary, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 8),
                  ),
                ),
              ),
            ],
          ),
          if (equiv != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  equiv,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.generalText.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Sticky validation bar ─────────────────────────────────────────────────────

class _StickyValidationBar extends StatelessWidget {
  const _StickyValidationBar({
    required this.splitMode,
    required this.unassigned,
    required this.isBalanced,
    required this.isOver,
    required this.totalAmount,
    required this.participantCount,
    required this.sumOfInputs,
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
  final double sumOfInputs;
  final bool submitting;
  final VoidCallback onSave;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.of(context).viewInsets.bottom;

    Color barColor;
    Color textColor;
    IconData barIcon;
    String barText;

    if (isBalanced) {
      barColor = AppColors.positiveLight;
      textColor = AppColors.positive;
      barIcon = Icons.check_circle_rounded;
      if (splitMode == 'shares') {
        barText = '$participantCount shares';
      } else if (splitMode == 'percentage') {
        barText = 'Total: 100% ✓';
      } else {
        barText = 'Total: ${_fmt2(totalAmount)} ✓';
      }
    } else if (isOver) {
      barColor = AppColors.negativeLight;
      textColor = AppColors.negative;
      barIcon = Icons.warning_rounded;
      if (splitMode == 'percentage') {
        barText = 'Over by ${(-unassigned).toStringAsFixed(1)}%';
      } else {
        barText = 'Over by ${_fmt2(-unassigned)}';
      }
    } else {
      barColor = AppColors.highlights;
      textColor = AppColors.generalText;
      barIcon = Icons.info_rounded;
      if (splitMode == 'shares') {
        barText = 'Enter a weight for each person';
      } else if (splitMode == 'percentage') {
        barText = 'Remaining: ${unassigned.toStringAsFixed(1)}%';
      } else {
        barText = 'Remaining: ${_fmt2(unassigned)}';
      }
    }

    return Container(
      color: AppColors.surface,
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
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
          V2PrimaryButton(
            label: submitting ? '' : saveLabel,
            onPressed: (isOver || submitting) ? null : onSave,
          ),
        ],
      ),
    );
  }
}

// ── Single picker sheet ───────────────────────────────────────────────────────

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
    final name = nameController.text.trim();
    nameController.dispose();
    if (confirmed != true || !mounted) return;
    if (name.isEmpty) return;
    try {
      final contact =
          await ContactsRepository().addContact(displayName: name, phoneNumber: null);
      final newP = _Participant(label: name, contactId: contact.id);
      setState(() => _participants.add(newP));
      if (mounted) Navigator.of(context).pop(newP);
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
      builder: (ctx, scrollController) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(widget.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_add_rounded,
                        color: AppColors.primary),
                    title: const Text('Add new contact',
                        style: TextStyle(color: AppColors.primary)),
                    onTap: _addNewContact,
                  ),
                  const Divider(height: 1),
                  ..._participants.map((p) => ListTile(
                        title: Text(p.label),
                        trailing: widget.selected == p
                            ? const Icon(Icons.check_rounded,
                                color: AppColors.primary)
                            : null,
                        onTap: () => Navigator.of(context).pop(p),
                      )),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Multi picker sheet ────────────────────────────────────────────────────────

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
    final name = nameController.text.trim();
    nameController.dispose();
    if (confirmed != true || !mounted) return;
    if (name.isEmpty) return;
    try {
      final contact =
          await ContactsRepository().addContact(displayName: name, phoneNumber: null);
      final newP = _Participant(label: name, contactId: contact.id);
      setState(() {
        _participants.add(newP);
        _selected.add(newP);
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
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (ctx, scrollController) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                children: [
                  ListTile(
                    leading: const Icon(Icons.person_add_rounded,
                        color: AppColors.primary),
                    title: const Text('Add new contact',
                        style: TextStyle(color: AppColors.primary)),
                    onTap: _addNewContact,
                  ),
                  const Divider(height: 1),
                  ..._participants.map((p) {
                    final checked = _selected.contains(p);
                    return CheckboxListTile(
                      value: checked,
                      title: Text(p.label),
                      activeColor: AppColors.primary,
                      onChanged: (_) => setState(() {
                        if (checked) {
                          _selected.remove(p);
                        } else {
                          _selected.add(p);
                        }
                      }),
                    );
                  }),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
