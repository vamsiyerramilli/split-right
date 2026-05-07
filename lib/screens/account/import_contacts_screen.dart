import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/contact_provider.dart';
import '../../repositories/contacts_repository.dart';

const _primary = Color(0xFFFF850F);

class ImportContactsScreen extends ConsumerStatefulWidget {
  const ImportContactsScreen({super.key});

  @override
  ConsumerState<ImportContactsScreen> createState() => _ImportContactsScreenState();
}

class _ImportContactsScreenState extends ConsumerState<ImportContactsScreen> {
  List<Contact> _phoneContacts = [];
  final Set<int> _selected = {};
  bool _loading = true;
  bool _permissionDenied = false;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    final hasPermission = await FlutterContacts.requestPermission(readonly: true);
    if (!hasPermission) {
      setState(() {
        _loading = false;
        _permissionDenied = true;
      });
      return;
    }
    final contacts = await FlutterContacts.getContacts(withProperties: true);
    // Only include contacts that have at least one phone number
    final withPhone = contacts.where((c) => c.phones.isNotEmpty).toList();
    // Sort alphabetically
    withPhone.sort((a, b) => (a.displayName).compareTo(b.displayName));
    setState(() {
      _phoneContacts = withPhone;
      _loading = false;
    });
  }

  Future<void> _import() async {
    if (_selected.isEmpty) return;
    setState(() => _importing = true);

    final toImport = _selected.map((i) => _phoneContacts[i]).toList();
    int imported = 0;

    for (final contact in toImport) {
      final phone = contact.phones.first.normalizedNumber.isNotEmpty
          ? contact.phones.first.normalizedNumber
          : contact.phones.first.number;
      try {
        await ContactsRepository().addContact(
          displayName: contact.displayName.isNotEmpty ? contact.displayName : null,
          phoneNumber: phone,
        );
        imported++;
      } catch (_) {
        // Skip duplicates or errors
      }
    }

    if (!mounted) return;
    ref.invalidate(contactsProvider);
    setState(() => _importing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imported $imported contact${imported == 1 ? '' : 's'}')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import contacts'),
        actions: [
          if (_selected.isNotEmpty && !_importing)
            TextButton(
              onPressed: _import,
              child: Text(
                'Import (${_selected.length})',
                style: const TextStyle(color: _primary, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _primary));
    }

    if (_permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.no_accounts_outlined, size: 56, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              const Text(
                'Contacts access denied',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                'Allow SplitRight to access your contacts in Settings.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      );
    }

    if (_phoneContacts.isEmpty) {
      return Center(
        child: Text(
          'No contacts with phone numbers found.',
          style: TextStyle(color: Colors.grey.shade600),
        ),
      );
    }

    return Column(
      children: [
        // Select all / deselect all
        CheckboxListTile(
          value: _selected.length == _phoneContacts.length,
          tristate: true,
          title: Text(
            _selected.isEmpty ? 'Select all' : '${_selected.length} selected',
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          activeColor: _primary,
          onChanged: (_) {
            setState(() {
              if (_selected.length == _phoneContacts.length) {
                _selected.clear();
              } else {
                _selected.addAll(List.generate(_phoneContacts.length, (i) => i));
              }
            });
          },
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            itemCount: _phoneContacts.length,
            separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
            itemBuilder: (context, i) {
              final contact = _phoneContacts[i];
              final phone = contact.phones.first.number;
              final initial = contact.displayName.isNotEmpty
                  ? contact.displayName[0].toUpperCase()
                  : '?';
              return CheckboxListTile(
                value: _selected.contains(i),
                activeColor: _primary,
                secondary: CircleAvatar(
                  backgroundColor: _primary.withValues(alpha: 0.15),
                  child: Text(
                    initial,
                    style: const TextStyle(color: _primary, fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(contact.displayName),
                subtitle: Text(phone, style: const TextStyle(fontSize: 12)),
                onChanged: (_) {
                  setState(() {
                    if (_selected.contains(i)) {
                      _selected.remove(i);
                    } else {
                      _selected.add(i);
                    }
                  });
                },
              );
            },
          ),
        ),
        if (_importing)
          const LinearProgressIndicator(color: _primary),
      ],
    );
  }
}
