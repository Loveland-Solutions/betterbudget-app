import '../domain/budget.dart' show categoryTakes;
import '../domain/ledger.dart';
import '../domain/money.dart';

/// One line of a row's Category list: a category, a pay (filed under
/// Income, [payId] its pay), or an account money moves to ("→ Savings").
typedef CategoryLine = ({String label, AccountInfo account, int? payId});

/// How a row's Category list names money moved to [a]: "→ Savings", and
/// with its currency's code after it while another of [among] has its name
/// ("→ Cash · USD" beside "→ Cash · MNT", #656), so the two can be told
/// apart in the list and in the box.
String transferLabel(AccountInfo a, Iterable<AccountInfo> among) {
  final name = a.name.toLowerCase();
  final twin = among.any(
    (o) =>
        o.id != a.id &&
        o.isBalanceSheet &&
        !o.archived &&
        !o.deleted &&
        o.name.toLowerCase() == name,
  );
  return twin ? '→ ${a.name} · ${a.currency.code}' : '→ ${a.name}';
}

/// The accounts of [accounts] a row in [currency] can move money to or
/// from: those in its currency (owner, 2026-12-26: "We don't mess with
/// conversions"). [keepId] stays either way: the other side of a move
/// between currencies made before that.
List<AccountInfo> transfersIn(
  Iterable<AccountInfo> accounts,
  Currency currency, {
  int? keepId,
}) => [
  for (final a in accounts)
    if (a.currency == currency || a.id == keepId) a,
];

/// What a row's Category list offers, in its order, wherever it opens: in
/// the row's editor and in the quick list on its category (owner,
/// 2026-11-25: "Those two lists should be the same!"). New category and
/// Split sit above these in both.
///
/// Not archived categories, nor ones in another currency than the row's
/// ([keepId], the row's own, stays either way). With money in, the pays
/// and Income come first; otherwise the spending categories do (owner,
/// 2026-10-06). The accounts come last, never the row's own
/// ([fromAccountId]), and only those in the row's currency
/// ([transfersIn]).
List<CategoryLine> categoryLines({
  required Iterable<AccountInfo> categories,
  required Iterable<AccountInfo> transfers,
  required Iterable<({int id, String label})> pays,
  required Currency currency,
  required bool moneyIn,
  int? keepId,
  int? keepTransferId,
  int? fromAccountId,
}) {
  final targets = transfersIn(transfers, currency, keepId: keepTransferId);
  final offered = [
    for (final c in categories)
      if (!c.archived && (c.id == keepId || categoryTakes(c, currency))) c,
  ];
  final income = offered.where((c) => c.isIncome);
  final payLines = switch (income.firstOrNull) {
    final into? => [
      for (final p in pays) (label: p.label, account: into, payId: p.id),
    ],
    null => const <CategoryLine>[],
  };
  CategoryLine line(AccountInfo c) => (label: c.name, account: c, payId: null);
  final incomeLines = [...payLines, ...income.map(line)];
  final spending = offered.where((c) => !c.isIncome).map(line);
  return [
    if (moneyIn) ...[
      ...incomeLines,
      ...spending,
    ] else ...[
      ...spending,
      ...incomeLines,
    ],
    for (final a in targets)
      if (!a.archived && a.isBalanceSheet && a.id != fromAccountId)
        (label: transferLabel(a, targets), account: a, payId: null),
  ];
}
