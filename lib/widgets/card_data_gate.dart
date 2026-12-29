import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/card_repository.dart';
import 'common.dart';

/// Shows [child] once card data exists, and the first download before that.
class CardDataGate extends StatelessWidget {
  const CardDataGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final status = context.select<CardRepository, CardDataStatus>(
      (r) => r.status,
    );
    return switch (status) {
      CardDataStatus.ready => child,
      CardDataStatus.loading => const Center(
        child: CircularProgressIndicator(),
      ),
      _ => const _Setup(),
    };
  }
}

class _Setup extends StatelessWidget {
  const _Setup();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final repo = context.watch<CardRepository>();
    final busy = repo.status == CardDataStatus.downloading;
    final receiving = busy && repo.step == DownloadStep.receiving;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.style, size: 48, color: context.colors.primary),
                  const SizedBox(height: 24),
                  Text(
                    busy ? l.setupBusyTitle : l.setupTitle,
                    style: context.text.headlineMedium,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    busy ? l.setupBusyBody : l.setupBody,
                    style: context.text.bodyLarge,
                  ),
                  const SizedBox(height: 32),
                  if (busy) ...[
                    LinearProgressIndicator(
                      value: receiving ? repo.received : null,
                    ),
                    const SizedBox(height: 12),
                    Text(switch (repo.step) {
                      DownloadStep.connecting => l.connecting,
                      DownloadStep.receiving => l.downloading(
                        (repo.received * 100).round(),
                      ),
                      DownloadStep.preparing => l.processing,
                    }),
                  ] else ...[
                    if (repo.lastDownloadFailed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          l.setupFailed,
                          style: TextStyle(color: context.colors.error),
                        ),
                      ),
                    FilledButton.icon(
                      onPressed: repo.download,
                      icon: const Icon(Icons.download),
                      label: Text(
                        repo.lastDownloadFailed ? l.retry : l.setupButton,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
