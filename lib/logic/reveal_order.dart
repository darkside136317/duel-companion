import '../models/card.dart';
import 'text_normalizer.dart';

/// Works out in which order cards were made public.
///
/// No source tells the day. But the Yugipedia wiki gives a card its page within
/// hours, and page numbers only go up. Pages from before 2024 were partly made
/// in bulk, so older cards go by their first release instead.
class RevealOrder {
  const RevealOrder({
    this.pages = const {},
    this.names = const {},
    this.days = const [],
    this.madeOn = '',
  });

  /// Page numbers that say when a card was revealed, by Konami id.
  final Map<int, int> pages;

  /// The same by name, for cards that had no Konami id yet.
  final Map<String, int> names;

  /// Pages with the latest day they can be from, both going up.
  final List<(int, String)> days;

  /// Day of this list. Later pages are newer than that.
  final String madeOn;

  factory RevealOrder.fromJson(Map<String, dynamic> json) => RevealOrder(
    pages: {
      for (final MapEntry(:key, :value) in (json['pages'] as Map).entries)
        int.parse(key as String): value as int,
    },
    names: {
      for (final MapEntry(:key, :value) in (json['names'] as Map).entries)
        compactText(key as String): value as int,
    },
    days: [
      for (final [page, day] in (json['days'] as List).cast<List<dynamic>>())
        (page as int, day as String),
    ],
    madeOn: json['made'] as String,
  );

  /// Sets [YgoCard.revealedOn] and [YgoCard.revealPage]. [page] was found since
  /// this list was made, on the day [seenOn].
  void apply(YgoCard card, {int? page, String? seenOn, required String today}) {
    final first = [?card.tcgDate, ?card.ocgDate].fold(
      '',
      (first, date) =>
          first.isEmpty || date.compareTo(first) < 0 ? date : first,
    );
    final number = page ?? pages[card.konamiId] ?? names[card.searchName];
    if (number != null && (days.isEmpty || number >= days.first.$1)) {
      card.revealPage = number;
      card.revealedOn = _dayOf(number, seenOn ?? today);
    } else {
      card.revealPage = 0;
      // Cards with a release still to come were revealed by now.
      card.revealedOn = first.compareTo(today) > 0 ? today : first;
    }
  }

  String _dayOf(int page, String seenOn) {
    if (days.isEmpty || page > days.last.$1) {
      return seenOn.compareTo(madeOn) < 0 ? madeOn : seenOn;
    }
    var low = 0, high = days.length - 1;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      days[middle].$1 < page ? low = middle + 1 : high = middle;
    }
    return days[low].$2;
  }
}

/// Newest reveal first.
int compareReveals(YgoCard a, YgoCard b) {
  final byDay = b.revealedOn.compareTo(a.revealedOn);
  return byDay != 0 ? byDay : b.revealPage.compareTo(a.revealPage);
}
