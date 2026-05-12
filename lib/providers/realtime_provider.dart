import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/client.dart';
import 'home_provider.dart';
import 'ledger_provider.dart';

final realtimeProvider = Provider<void>((ref) {
  final myId = supabase.auth.currentUser?.id;
  if (myId == null) return;

  final channel = supabase
      .channel('ledger-$myId')
      .onPostgresChanges(
        event: PostgresChangeEvent.insert,
        schema: 'public',
        table: 'ledger_entries',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'to_user_id',
          value: myId,
        ),
        callback: (_) {
          ref.invalidate(sharesWithContextProvider);
          ref.invalidate(homeDataProvider);
          ref.invalidate(ledgerEntriesProvider);
        },
      )
      .subscribe();

  ref.onDispose(() {
    supabase.removeChannel(channel);
  });
});
