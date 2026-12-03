import '../domain/ledger.dart' show RegisterRow, payeeKey;
import '../domain/payee_rules.dart';
import 'language.dart';

// What a payee's card says under each way it is written (#488), shared by
// the computer's card (`payees.dart`) and the phone's (`phone_payees.dart`)
// so both say the same.

/// What a way of looking for a spelling does, under its name in the list.
String howSays(Words t, PayeeMatch how) => switch (how) {
  PayeeMatch.contains => t.payeesHowContainsSays,
  PayeeMatch.starts => t.payeesHowStartsSays,
  PayeeMatch.exactly => t.payeesHowExactlySays,
};

/// The lines under spelling [s], given what [fitting] finds for a
/// spelling: the different ways its rows are written, when there are
/// several, so a short word that takes in another shop shows it (reviews
/// of #488: "Номин" also takes "Номин Даатгал"); and, when a wider way of
/// looking would find more, how many and which (is exactly → starts with,
/// starts with → contains).
List<String> spellingNotes(
  Words t,
  PayeeSpelling s,
  List<RegisterRow> Function(PayeeSpelling) fitting,
) {
  final rows = fitting(s);
  final words = s.text.trim();
  final notes = <String>[];
  final ways = waysWritten(s, rows);
  if (ways.length > 1) {
    const most = 3;
    final first = ways.take(most).map((x) => '«$x»').join(' · ');
    notes.add(
      ways.length > most
          ? t.payeesSpellingWaysMore(ways.length, first, ways.length - most)
          : t.payeesSpellingWays(ways.length, first),
    );
  }
  for (final wider in [
    if (s.how == PayeeMatch.exactly) PayeeMatch.starts,
    if (s.how != PayeeMatch.contains) PayeeMatch.contains,
  ]) {
    final more = fitting(PayeeSpelling(wider, s.text)).length - rows.length;
    if (more <= 0) continue;
    final none = rows.isEmpty;
    notes.add(switch (wider) {
      PayeeMatch.starts =>
        none
            ? t.payeesSpellingStartsAll(more, words)
            : t.payeesSpellingStartsMore(more, words),
      _ =>
        none
            ? t.payeesSpellingFurther(more, words)
            : t.payeesSpellingFurtherMore(more, words),
    });
    break;
  }
  return notes;
}

/// The different ways [rows] are written, as [s] finds them, the rarest
/// first (a stray shop is the one to see). A way is the payee as the bank
/// wrote it, or the memo when only the memo has the words (a TDB card
/// row's shop), with any word holding a digit left out (a terminal, a
/// reference, a card number) and the person's own note after " · ". Two
/// that differ only in alphabet ("Nomin", "НОМИН") are one way.
List<String> waysWritten(PayeeSpelling s, List<RegisterRow> rows) {
  final w = s.words;
  final shown = <String, String>{};
  final count = <String, int>{};
  for (final r in rows) {
    final payee = (r.payeeWritten ?? '').trim();
    final memo = r.memo.split(' · ').first.trim();
    final from =
        w.isNotEmpty &&
            !payeeWords(payee).contains(w) &&
            payeeWords(memo).contains(w)
        ? memo
        : payee;
    final way = [
      for (final word in from.split(RegExp(r'\s+')))
        if (word.isNotEmpty && !word.contains(RegExp(r'\d'))) word,
    ].join(' ').replaceAll(RegExp(r'^[^\p{L}]+|[^\p{L}]+$', unicode: true), '');
    final key = payeeKey(way);
    if (key.isEmpty) continue;
    shown.putIfAbsent(key, () => way);
    count[key] = (count[key] ?? 0) + 1;
  }
  // Fewest rows first; among equals, as the rows came (a sort may not
  // keep their order by itself).
  final order = shown.keys.toList();
  final keys = [...order]
    ..sort((a, b) {
      final by = count[a]!.compareTo(count[b]!);
      return by != 0 ? by : order.indexOf(a).compareTo(order.indexOf(b));
    });
  return [for (final k in keys) shown[k]!];
}
