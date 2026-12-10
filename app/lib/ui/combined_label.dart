// The line that says what another computer's changes brought in: the
// computer's popup and the phone's snack bar say it in the same words
// (ADR 0005, "The phone joins as another computer", #526 piece 4).
import '../domain/sync.dart';
import 'language.dart';

/// "4 transactions from Tom’s MacBook Air": [transactions] came in, [others]
/// other changes with them, one transaction by its [payee], [from] being the
/// name of the computer that made them when it has one.
String combinedLabel(
  Words t, {
  required int transactions,
  required int others,
  String? payee,
  String? from,
}) {
  final n = transactions;
  return switch (from) {
    // One transaction came: by its payee.
    final name? when n == 1 && payee != null && others == 0 =>
      t.ledgerCombinedPayeeFrom(payee, name),
    final name? when n == 1 && payee != null => t.ledgerCombinedPayeeMoreFrom(
      payee,
      others,
      name,
    ),
    null when n == 1 && payee != null && others == 0 => t.ledgerCombinedPayee(
      payee,
    ),
    null when n == 1 && payee != null => t.ledgerCombinedPayeeMore(
      payee,
      others,
    ),
    final name? when n == 0 => t.ledgerCombinedOtherFrom(name),
    final name? when others == 0 => t.ledgerCombinedFrom(n, name),
    final name? => t.ledgerCombinedMoreFrom(n, name),
    null when n == 0 => t.ledgerCombinedOther,
    null when others == 0 => t.ledgerCombined(n),
    null => t.ledgerCombinedMore(n),
  };
}

/// "Tom’s MacBook Air erased everything": what another computer's changes
/// were, when they were an erase, a restore of this ledger or the undo of
/// one (#451); null for any other changes, which [combinedLabel] says.
String? actLabel(Words t, PersonAct? act, {String? from}) {
  final made = act?.made == null ? null : sayFullDate(t, act!.made!);
  return switch ((act?.act, act?.undone, made, from)) {
    (actErase, false, _, final name?) => t.ledgerOthersErased(name),
    (actErase, false, _, null) => t.ledgerOthersErasedUnnamed,
    (actErase, true, _, final name?) => t.ledgerOthersUndidErase(name),
    (actErase, true, _, null) => t.ledgerOthersUndidEraseUnnamed,
    (actRestore, false, final day?, final name?) => t.ledgerOthersRestored(
      name,
      day,
    ),
    (actRestore, false, final day?, null) => t.ledgerOthersRestoredUnnamed(day),
    (actRestore, true, final day?, final name?) => t.ledgerOthersUndidRestore(
      name,
      day,
    ),
    (actRestore, true, final day?, null) => t.ledgerOthersUndidRestoreUnnamed(
      day,
    ),
    _ => null,
  };
}

/// "Cash wallet is back: …": accounts and categories deleted here that came
/// back because another computer added to them since (#451); null when
/// none did.
String? cameBackLine(Words t, List<String> names, {String? from}) =>
    switch ((names, from)) {
      ([], _) => null,
      ([final one], final name?) => t.ledgerCameBack(one, name),
      ([final one], null) => t.ledgerCameBackUnnamed(one),
      (final all, final name?) => t.ledgerCameBackMany(all.length, name),
      (final all, null) => t.ledgerCameBackManyUnnamed(all.length),
    };

/// "Cash wallet stays, …": accounts and categories another computer's
/// erase or restore took out that stay here, holding what was added to
/// them here before it came (#451); null when none did.
String? stayedLine(Words t, List<String> names) => switch (names) {
  [] => null,
  [final one] => t.ledgerStayed(one),
  final all => t.ledgerStayedMany(all.length),
};
