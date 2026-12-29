import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/card_repository.dart';
import 'common.dart';

/// Looks for new cards because the user asked to, and says what came of it.
Future<void> checkForCards(BuildContext context) async {
  final repo = context.read<CardRepository>();
  final result = await repo.checkForUpdate();
  if (!context.mounted) return;
  final l = context.l10n;
  context.toast(switch (result) {
    UpdateResult.upToDate => l.upToDate,
    UpdateResult.updated when repo.addedCards > 0 => l.newCards(
      repo.addedCards,
    ),
    UpdateResult.updated => l.updated,
    UpdateResult.failed => l.updateFailed,
  });
}
