import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/settings.dart';
import '../data/storage.dart';
import 'common.dart';

/// Tells people who opened the web version in Safari to add it to their home
/// screen. Safari deletes the data of ordinary pages after a week without use,
/// and the app on the home screen starts with data of its own.
class InstallHint extends StatelessWidget {
  const InstallHint({super.key, this.needed});

  /// By default, asks the browser.
  final bool? needed;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    if (settings.installHintSeen || !(needed ?? mayLoseData)) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    return SafeArea(
      bottom: false,
      child: MaterialBanner(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 0),
        forceActionsBelow: true,
        leading: const Icon(Icons.ios_share),
        content: Text(l.installHint),
        actions: [
          TextButton(
            onPressed: () => settings.installHintSeen = true,
            child: Text(l.understood),
          ),
        ],
      ),
    );
  }
}
