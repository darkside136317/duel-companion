import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/card.dart';
import '../models/game_format.dart';

extension AppContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;

  void toast(String message) => ScaffoldMessenger.of(this)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Space at the sides that keeps lines short enough to read on wide screens,
/// while the whole width still scrolls.
double sideInset(double width, {double max = 760}) =>
    width > max ? (width - max) / 2 : 0;

/// Colours of the printed card frames.
Color frameColor(YgoCard card) => switch (card.baseFrame) {
  'normal' => const Color(0xFFCBA35C),
  'effect' => const Color(0xFFC46F3C),
  'ritual' => const Color(0xFF5F86C9),
  'fusion' => const Color(0xFF8E5FAE),
  'synchro' => const Color(0xFFC9CDD2),
  'xyz' => const Color(0xFF44464D),
  'link' => const Color(0xFF2375B0),
  'spell' => const Color(0xFF1F9C78),
  'trap' => const Color(0xFFB24C8E),
  _ => const Color(0xFF8A8F94),
};

String banLabel(AppLocalizations l, BanStatus status) => switch (status) {
  BanStatus.forbidden => l.forbidden,
  BanStatus.limited => l.limited,
  BanStatus.semiLimited => l.semiLimited,
  BanStatus.unlimited => l.unlimited,
};

/// The red banlist mark: a bar for Forbidden, 1 or 2 for the others.
class BanBadge extends StatelessWidget {
  const BanBadge(this.status, {super.key, this.size = 20});
  final BanStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (status == BanStatus.unlimited) return const SizedBox.shrink();
    return Semantics(
      label: banLabel(context.l10n, status),
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: Color(0xFFC62828),
          shape: BoxShape.circle,
        ),
        child: status == BanStatus.forbidden
            ? Icon(Icons.block, size: size * 0.8, color: Colors.white)
            : Text(
                '${status.maxCopies}',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: size * 0.65,
                  height: 1,
                ),
              ),
      ),
    );
  }
}

/// Whether a "yyyy-MM-dd" date is still to come.
bool isUpcoming(String? date) =>
    date == null ||
    date.compareTo(DateTime.now().toIso8601String().substring(0, 10)) > 0;

String dateText(BuildContext context, String date) {
  final day = DateTime.tryParse(date);
  return day == null
      ? date
      : MaterialLocalizations.of(context).formatShortDate(day);
}

/// "Jan 23, 2027", marked when the card is not out yet. No date at all means it
/// was only just revealed.
String releaseText(BuildContext context, String? date) {
  if (date == null) return context.l10n.upcomingUndated;
  final text = dateText(context, date);
  return isUpcoming(date) ? context.l10n.upcoming(text) : text;
}

/// 14752 -> "14.752" in Vietnamese and "14,752" in English.
String numberText(BuildContext context, int number) =>
    MaterialLocalizations.of(context).formatDecimal(number);

String statText(int? value) => value == null || value < 0 ? '?' : '$value';

/// One line such as "DARK Cyberse · Link 3 · ATK 2300".
String cardSummary(YgoCard c) {
  if (c.kind != CardKind.monster) return c.type;
  return [
    [c.attribute, c.race].nonNulls.join(' '),
    if (c.isLink)
      'Link ${c.link}'
    else if (c.level != null)
      '${c.isXyz ? 'Rank' : 'Lv'} ${c.level}',
    if (c.isLink)
      'ATK ${statText(c.atk)}'
    else
      '${statText(c.atk)}/${statText(c.def)}',
  ].join(' · ');
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<String?> askText(
  BuildContext context, {
  required String title,
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextDialog(title: title, initial: initial),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, required this.initial});
  final String title;
  final String initial;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: 60,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: context.l10n.deckName),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.l10n.cancel),
      ),
      FilledButton(onPressed: _submit, child: Text(context.l10n.save)),
    ],
  );
}

class EmptyMessage extends StatelessWidget {
  const EmptyMessage(this.message, {super.key, this.action, this.icon});
  final String message;
  final Widget? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Icon(icon, size: 40, color: context.colors.outline),
            ),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.text.bodyLarge,
          ),
          if (action != null)
            Padding(padding: const EdgeInsets.only(top: 16), child: action),
        ],
      ),
    ),
  );
}
