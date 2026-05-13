import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/theme.dart';
import '../../repositories/push_notification_repository.dart';

class NotificationPrefsScreen extends StatefulWidget {
  const NotificationPrefsScreen({super.key});

  @override
  State<NotificationPrefsScreen> createState() =>
      _NotificationPrefsScreenState();
}

class _NotificationPrefsScreenState extends State<NotificationPrefsScreen> {
  static const _keyMaster = 'notif_master';
  static const _keyExpenseAdded = 'notif_expense_added';
  static const _keySettlement = 'notif_settlement';
  static const _keyContactJoined = 'notif_contact_joined';
  static const _keyReminders = 'notif_reminders';

  bool _masterOn = true;
  bool _expenseAdded = true;
  bool _settlement = true;
  bool _contactJoined = true;
  bool _reminders = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _masterOn = prefs.getBool(_keyMaster) ?? true;
        _expenseAdded = prefs.getBool(_keyExpenseAdded) ?? true;
        _settlement = prefs.getBool(_keySettlement) ?? true;
        _contactJoined = prefs.getBool(_keyContactJoined) ?? true;
        _reminders = prefs.getBool(_keyReminders) ?? true;
      });
    }
  }

  Future<void> _setMaster(bool value) async {
    setState(() => _masterOn = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyMaster, value);
    if (value) {
      await PushNotificationRepository().registerToken();
    }
  }

  Future<void> _setIndividual(String key, bool value,
      void Function(bool) setter) async {
    setState(() => setter(value));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        centerTitle: false,
      ),
      body: ListView(
        children: [
          // ── Master toggle ─────────────────────────────────────────────────
          SwitchListTile(
            secondary: const Icon(Icons.notifications_rounded),
            title: const Text(
              'All notifications',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              _masterOn
                  ? 'Turn off to customise'
                  : 'Choose which to receive',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.generalText.withValues(alpha: 0.6),
              ),
            ),
            value: _masterOn,
            onChanged: _setMaster,
            activeThumbColor: AppColors.primary,
          ),

          const Divider(height: 1, color: AppColors.border),

          // ── Individual rows ───────────────────────────────────────────────
          IgnorePointer(
            ignoring: _masterOn,
            child: AnimatedOpacity(
              opacity: _masterOn ? 0.4 : 1.0,
              duration: const Duration(milliseconds: 200),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Expense added'),
                    subtitle: const Text(
                        'When someone adds an expense with you'),
                    value: _expenseAdded,
                    onChanged: (v) => _setIndividual(
                        _keyExpenseAdded, v, (b) => _expenseAdded = b),
                    activeThumbColor: AppColors.primary,
                  ),
                  const Divider(height: 1, indent: 72),
                  SwitchListTile(
                    title: const Text('Settlement recorded'),
                    subtitle: const Text(
                        'When someone records a settlement with you'),
                    value: _settlement,
                    onChanged: (v) => _setIndividual(
                        _keySettlement, v, (b) => _settlement = b),
                    activeThumbColor: AppColors.primary,
                  ),
                  const Divider(height: 1, indent: 72),
                  SwitchListTile(
                    title: const Text('Contact joined'),
                    subtitle: const Text(
                        'When a contact of yours joins SplitRight'),
                    value: _contactJoined,
                    onChanged: (v) => _setIndividual(
                        _keyContactJoined, v, (b) => _contactJoined = b),
                    activeThumbColor: AppColors.primary,
                  ),
                  const Divider(height: 1, indent: 72),
                  SwitchListTile(
                    title: const Text('Overdue reminders'),
                    subtitle: const Text(
                        'Nudge when a balance is 30+ days outstanding'),
                    value: _reminders,
                    onChanged: (v) => _setIndividual(
                        _keyReminders, v, (b) => _reminders = b),
                    activeThumbColor: AppColors.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
