import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/card_repository.dart';
import '../../data/image_downloader.dart';
import '../../data/image_store.dart';
import '../../data/picture_source.dart';
import '../../data/ruling_repository.dart';
import '../../data/settings.dart';
import '../../l10n/app_localizations.dart';
import '../../models/card.dart';
import '../../models/game_format.dart';
import '../../widgets/common.dart';
import '../../widgets/update_check.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final settings = context.watch<Settings>();
    return Scaffold(
      appBar: AppBar(title: Text(l.tabSettings)),
      body: LayoutBuilder(
        builder: (context, size) => ListView(
          padding: EdgeInsets.fromLTRB(
            sideInset(size.maxWidth),
            0,
            sideInset(size.maxWidth),
            24,
          ),
          children: [
            _Choice<String>(
              title: l.language,
              value: settings.locale?.languageCode ?? '',
              options: {'': l.followPhone, 'vi': 'Tiếng Việt', 'en': 'English'},
              onChanged: (code) =>
                  settings.locale = code.isEmpty ? null : Locale(code),
            ),
            _Choice<ThemeMode>(
              title: l.theme,
              value: settings.themeMode,
              options: {
                ThemeMode.system: l.followPhone,
                ThemeMode.light: l.light,
                ThemeMode.dark: l.dark,
              },
              onChanged: (mode) => settings.themeMode = mode,
            ),
            _Choice<GameFormat>(
              title: l.defaultFormat,
              value: settings.format,
              options: {for (final f in GameFormat.values) f: f.label},
              onChanged: (format) => settings.format = format,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                l.formatHelp,
                style: context.text.bodySmall?.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ),
            const Divider(),
            const _CardData(),
            const Divider(),
            if (allPicturesFit) ...[const _OfflineImages(), const Divider()],
            _Heading(l.storage),
            _Storage(
              title: l.images,
              size: context.read<ImageStore>().size,
              clear: () async {
                final downloader = context.read<ImageDownloader>()..stop();
                final cards = context.read<CardRepository>().cards;
                await context.read<ImageStore>().clear();
                await downloader.measure(_withImages(cards));
              },
            ),
            _Storage(
              title: l.savedRulings,
              size: context.read<RulingRepository>().cacheSize,
              clear: context.read<RulingRepository>().clearCache,
            ),
            const Divider(),
            _Heading(l.about),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('${l.credits}\n\n${l.disclaimer}'),
            ),
            ListTile(
              title: Text(l.licenses),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showLicensePage(
                context: context,
                applicationName: l.appTitle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Newly revealed cards may have no image to download yet.
List<int> _withImages(List<YgoCard> cards) => [
  for (final c in cards)
    if (!c.early || c.wikiPicture != null) c.id,
];

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Text(text, style: context.text.titleSmall),
  );
}

class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String title;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleSmall),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<T>(
            showSelectedIcon: false,
            segments: [
              for (final MapEntry(:key, value: label) in options.entries)
                ButtonSegment(value: key, label: Text(label)),
            ],
            selected: {value},
            onSelectionChanged: (s) => onChanged(s.first),
          ),
        ),
      ],
    ),
  );
}

class _CardData extends StatefulWidget {
  const _CardData();

  @override
  State<_CardData> createState() => _CardDataState();
}

class _CardDataState extends State<_CardData> {
  bool _checking = false;

  Future<void> _check() async {
    setState(() => _checking = true);
    await checkForCards(context);
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final repo = context.watch<CardRepository>();
    final ready = repo.status == CardDataStatus.ready;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Text(l.cardData),
          subtitle: ready
              ? Text(
                  [
                    l.dataVersion(repo.cards.length, repo.version!),
                    if (repo.updated case final date?)
                      l.dataDate(dateText(context, date)),
                    if (repo.earlyCheckedAt case final at?)
                      l.earlyCount(
                        repo.earlyCount,
                        dateText(context, at.toIso8601String()),
                      ),
                  ].join('\n'),
                )
              : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton(
            onPressed: _checking || !ready ? null : _check,
            child: _checking
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l.checkUpdate),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// One button that fetches every card image for use without a connection.
class _OfflineImages extends StatefulWidget {
  const _OfflineImages();

  @override
  State<_OfflineImages> createState() => _OfflineImagesState();
}

class _OfflineImagesState extends State<_OfflineImages> {
  List<YgoCard>? _measured;

  Future<void> _start(ImageDownloader downloader, List<int> ids) async {
    final l = context.l10n;
    final sure = await confirm(
      context,
      title: l.offlineImages,
      body: l.offlineConfirm(
        numberText(context, downloader.remaining),
        _megabytes(downloader.remaining),
      ),
      action: l.download,
    );
    if (sure) downloader.start(ids);
  }

  String _megabytes(int images) {
    final size = images * ImageDownloader.averageBytes / 1e6;
    return size < 1 ? '1' : size.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cards = context.select<CardRepository, List<YgoCard>>((r) => r.cards);
    final downloader = context.watch<ImageDownloader>();
    final ids = _withImages(cards);
    if (cards.isNotEmpty && !identical(cards, _measured)) {
      _measured = cards;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => downloader.measure(ids),
      );
    }
    final known = downloader.total > 0;
    final complete = known && downloader.remaining == 0;
    final timeLeft = downloader.timeLeft;
    final progress = l.offlineProgress(
      numberText(context, downloader.done),
      numberText(context, downloader.total),
    );
    final problem = switch (downloader.problem) {
      DownloadProblem.offline => l.offlineStopped,
      DownloadProblem.blocked => l.offlineBlocked,
      DownloadProblem.storage => l.offlineNoSpace,
      null when downloader.failed > 0 && !downloader.running => l.offlineFailed(
        downloader.failed,
      ),
      null => null,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Text(l.offlineImages),
          subtitle: !known
              ? null
              : Text(
                  complete
                      ? l.offlineComplete
                      : [
                          progress,
                          if (!downloader.running)
                            l.offlineLeft(_megabytes(downloader.remaining))
                          else if (timeLeft != null)
                            l.offlineTime(_time(l, timeLeft)),
                        ].join(' · '),
                ),
        ),
        if (downloader.running)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: LinearProgressIndicator(
              value: known ? downloader.done / downloader.total : null,
              semanticsLabel: l.offlineImages,
            ),
          ),
        if (problem != null || downloader.running)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              problem ?? l.offlineKeepOpen,
              style: context.text.bodySmall?.copyWith(
                color: problem == null
                    ? context.colors.onSurfaceVariant
                    : context.colors.error,
              ),
            ),
          ),
        if (!complete)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: downloader.running
                ? OutlinedButton.icon(
                    onPressed: downloader.stop,
                    icon: const Icon(Icons.stop),
                    label: Text(l.stopDownload),
                  )
                : FilledButton.tonalIcon(
                    onPressed: known ? () => _start(downloader, ids) : null,
                    icon: const Icon(Icons.download),
                    label: Text(l.downloadImages),
                  ),
          ),
      ],
    );
  }

  String _time(AppLocalizations l, Duration left) => left.inMinutes < 60
      ? l.minutes(left.inMinutes + 1)
      : l.hoursMinutes(left.inHours, left.inMinutes % 60);
}

class _Storage extends StatefulWidget {
  const _Storage({
    required this.title,
    required this.size,
    required this.clear,
  });
  final String title;
  final Future<int> Function() size;
  final Future<void> Function() clear;

  @override
  State<_Storage> createState() => _StorageState();
}

class _StorageState extends State<_Storage> {
  int? _bytes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _measure();
  }

  /// The home screen rebuilds this when its tab is opened.
  @override
  void didUpdateWidget(_Storage old) {
    super.didUpdateWidget(old);
    _measure();
  }

  Future<void> _measure() async {
    final bytes = await widget.size();
    if (mounted && bytes != _bytes) setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final bytes = _bytes;
    return ListTile(
      title: Text(widget.title),
      subtitle: Text(
        bytes == null
            ? '…'
            : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB',
      ),
      trailing: TextButton(
        onPressed: bytes == null || bytes == 0
            ? null
            : () async {
                final sure = await confirm(
                  context,
                  title: l.clearTitle,
                  body: l.clearBody,
                  action: l.clear,
                );
                if (!sure) return;
                await widget.clear();
                await _measure();
              },
        child: Text(l.clear),
      ),
    );
  }
}
