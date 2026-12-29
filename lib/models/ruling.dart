/// Text that exists in English, Japanese, or both.
class RulingText {
  const RulingText(this.text, {required this.isJapanese});
  final String text;
  final bool isJapanese;

  static RulingText? pick(Object? en, Object? ja) {
    if (en is String && en.trim().isNotEmpty) {
      return RulingText(en, isJapanese: false);
    }
    if (ja is String && ja.trim().isNotEmpty) {
      return RulingText(ja, isJapanese: true);
    }
    return null;
  }
}

/// Official notes on one card, plus the ids of its Q&A entries.
class CardRulings {
  const CardRulings({required this.faq, required this.qaIds});

  /// Groups of notes, in the order of the effects they talk about.
  final List<List<RulingText>> faq;

  /// Newest first.
  final List<int> qaIds;

  bool get isEmpty => faq.isEmpty && qaIds.isEmpty;

  factory CardRulings.fromJson(Map<String, dynamic> j) {
    final faqData = j['faqData'];
    final entries = faqData is Map ? faqData['entries'] : null;
    final groups = <List<RulingText>>[];
    if (entries is Map) {
      final keys = entries.keys.cast<String>().toList()
        ..sort((a, b) {
          final x = int.tryParse(a), y = int.tryParse(b);
          return x != null && y != null ? x.compareTo(y) : a.compareTo(b);
        });
      for (final key in keys) {
        final group = [
          for (final line in entries[key] as List)
            ?RulingText.pick(line['en'], line['ja']),
        ];
        if (group.isNotEmpty) groups.add(group);
      }
    }
    final ids = List<int>.from(j['qaIndex'] as List? ?? const [])
      ..sort((a, b) => b.compareTo(a));
    return CardRulings(faq: groups, qaIds: ids);
  }
}

class QaEntry {
  const QaEntry({
    required this.id,
    required this.title,
    required this.question,
    required this.answer,
    required this.isJapanese,
    this.date,
  });

  final int id;
  final String title;
  final String question;
  final String answer;
  final bool isJapanese;
  final String? date;

  factory QaEntry.fromJson(int id, Map<String, dynamic> j) {
    final data = j['qaData'] as Map<String, dynamic>;
    bool usable(Object? v) =>
        v is Map && ((v['answer'] as String?) ?? '').trim().isNotEmpty;
    final english = usable(data['en']);
    final text = (english ? data['en'] : data['ja']) as Map<String, dynamic>;
    return QaEntry(
      id: id,
      title: text['title'] as String? ?? '',
      question: text['question'] as String? ?? '',
      answer: text['answer'] as String? ?? '',
      isJapanese: !english,
      date: (text['thisSrc'] as Map?)?['date'] as String?,
    );
  }
}

/// Splits ruling text into plain strings and `<<id>>` card references.
List<Object> splitCardReferences(String text) {
  final parts = <Object>[];
  var start = 0;
  for (final match in RegExp(r'<<(\d+)>>').allMatches(text)) {
    if (match.start > start) parts.add(text.substring(start, match.start));
    parts.add(int.parse(match[1]!));
    start = match.end;
  }
  if (start < text.length) parts.add(text.substring(start));
  return parts;
}
