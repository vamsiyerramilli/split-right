import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/settlement_repository.dart';

final settlementRepositoryProvider = Provider<SettlementRepository>(
  (_) => SettlementRepository(),
);
