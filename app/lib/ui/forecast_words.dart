import 'dart:math';

import '../domain/forecast.dart';
import '../domain/forecast_bars.dart';
import '../domain/ledger.dart';
import 'data_words.dart';
import 'language.dart';

/// The sentences a forecast says about itself, as the computer's account
/// header says them and the phone's does: the [headline] (when it runs out,
/// its lowest day, what a card will owe) and the [detail] (the bills and
/// money in before its end). [money] writes an amount.
({String headline, String detail}) forecastSays(
  Words t,
  Forecast f,
  String Function(int) money,
) {
  final payday = f.payday;
  final String headline;
  String detail;
  if (f.owed) {
    // A card: what will be owed once scheduled charges and payments land.
    // A savings goal's money is no charge scheduled (#418): the key says
    // it apart.
    final rows = [
      for (final s in f.rowSteps)
        if (!f.isGoal(s.row)) s,
    ];
    final payments = rows.where((s) => s.row.amount > 0).length;
    final bal = f.endBalance;
    // The budget's spending on the card counts too (#179).
    headline = f.steps.isEmpty
        ? t.planNothingScheduled
        : bal < 0
        ? t.planCreditAfter(money(bal), sayDate(t, f.steps.last.date))
        : t.planOwedAfterDate(money(bal), sayDate(t, f.steps.last.date));
    final end = sayDate(t, f.end);
    detail = rows.isEmpty && f.spendingTotal == 0
        ? t.planCardNothing
        : rows.isEmpty
        ? t.planNoBillsBefore(end)
        : f.billCount > 0 && payments > 0
        ? t.planCardChargesPayments(
            f.billCount,
            money(f.billTotal),
            payments,
            money(f.inTotal),
            end,
          )
        : f.billCount > 0
        ? t.planCardCharges(f.billCount, money(f.billTotal), end)
        : t.planCardPayments(payments, money(f.inTotal), end);
  } else {
    // Money due today that hasn't landed: on payday the warning is
    // conditional, not news.
    final dueToday = f.late
        .where((r) => !r.date.isBefore(f.start))
        .fold(0, (s, r) => s + r.amount);
    final unless = dueToday > 0 ? money(dueToday) : null;
    if (f.shortNow) {
      // Already under: say so, not a future "runs out" date. The amount is
      // the Working total beside it, so it isn't repeated.
      headline = unless != null
          ? t.planBelowZeroUnless(unless)
          : f.low < f.startBalance
          ? t.planBelowZeroShort(money(f.low))
          : t.planBelowZeroNow;
    } else if (f.isShort) {
      final on = sayDate(t, f.firstShort!);
      headline = unless != null
          ? t.planRunsOutUnless(on, unless)
          : f.low == 0
          ? t.planRunsOutZero(on)
          : t.planRunsOut(on, money(f.low));
    } else if (f.takeOutBy case final by?) {
      // Cash the budget's spending would take below zero: filled from
      // the bank, said in ordinary ink (owner, 2026-10-28).
      headline = t.planTakeOut(money(f.takeOut), sayDate(t, by));
    } else if (f.steps.isEmpty) {
      // The budget's spending lowers the line too (#179).
      headline = t.planNothingScheduled;
    } else if (f.low >= f.startBalance) {
      headline = t.planLowestToday(money(f.startBalance));
    } else if (f.paydayCounted &&
        f.lowDate.isAfter(
          f.rowSteps.firstWhere((s) => identical(s.row, payday)).date,
        )) {
      // That low leans on the paycheck coming on time, in full.
      headline = t.planLowestAfterPay(money(f.low), sayDate(t, f.lowDate));
    } else {
      headline = t.planLowest(money(f.low), sayDate(t, f.lowDate));
    }
    // No payee names here: they can be any length. The count opens the list.
    // Money moved in from another account, refunds: they lift the line.
    final end = sayDate(t, f.end);
    detail = f.rowSteps.isEmpty
        ? payday == null
              ? t.planNoBillsOrIncome
              : t.planNoBillsBefore(end)
        // Through a pay period the paycheck is a step, not "money in".
        : f.billCount == 0 && f.inTotal == 0
        ? t.planNoBillsBefore(end)
        : f.billCount == 0
        ? t.planInBefore(money(f.inTotal), end)
        : f.inTotal > 0
        ? t.planBillsBeforeIn(
            f.billCount,
            money(f.billTotal),
            end,
            money(f.inTotal),
          )
        : t.planBillsBefore(f.billCount, money(f.billTotal), end);
  }
  return (headline: headline, detail: detail);
}

/// The money put aside for later that the forecast's line counts as there
/// (#417), a sentence to a line: how much and in which categories, or that
/// it is more than [account] has ([holds]); then a Safety net nothing says
/// the account of.
String builtUpSays(
  Words t,
  BuiltUp b, {
  required String account,
  required int holds,
  required String Function(int) money,
}) => [
  if (b.amount > holds)
    t.forecastPutAsideMore(money(b.amount), namesSaid(t, b.names), account)
  else if (b.amount > 0)
    t.forecastPutAside(money(b.amount), namesSaid(t, b.names)),
  if (b.noAccount case final n?)
    t.forecastPutAsideNoAccount(money(n.amount), n.name),
].join('\n');

/// Category names as the worst-case switches say them (#760): "Groceries",
/// "Groceries and Gas", "Groceries, Gas and Household", then the first three
/// and how many more.
String namesSaid(Words t, List<String> names) => names.length <= 1
    ? names.join()
    : names.length <= 3
    ? t.planNamesAnd(names.take(names.length - 1).join(', '), names.last)
    : t.planNamesMore(names.take(3).join(', '), names.length - 3);

/// A shortfall only the worst-case switches make, as the card says it:
/// by what was ticked, the Funds alone named as such (#760).
String worstShortSays(
  Words t, {
  required bool atOnce,
  required String amount,
  required String date,
}) => atOnce
    ? t.planWorstShort(amount, date)
    : t.planWorstShortFunds(amount, date);

// What the Projected Balance bars say (#405), for the computer's Ledger and
// the phone's: the two never word one thing two ways.

/// A date in the bars' words, with its year once it could be this year's.
String barDay(Words t, DateTime d, DateTime today) =>
    d.isBefore(DateTime(today.year + 1, today.month, today.day))
    ? sayDate(t, d)
    : sayFullDate(t, d);

/// "Runs out on 09.03", as the card and the sidebar say it.
String runsOutSays(Words t, DateTime on, DateTime today) =>
    on == today ? t.planRunsOutToday : t.planRunsOutZero(barDay(t, on, today));

/// The one warning the bars give, however far they look: below zero now,
/// the day the account runs out, or ([short] false) the day it goes under
/// the amount set for it, [floor]; null with nothing to warn about. [bar]
/// is the one whose sum shows why. [money] writes an amount.
({String says, bool short, ForecastBar bar})? barsWarn(
  Words t,
  ForecastBars bars,
  int floor,
  String Function(int) money,
) {
  if (bars.working < 0) {
    return (says: t.planBelowZeroNow, short: true, bar: bars.stretches.first);
  }
  if (bars.runsOut case final r?) {
    return (
      says: runsOutSays(t, r.date, bars.today),
      short: true,
      bar: bars.shortBar!,
    );
  }
  return _underWarn(t, bars, floor, money);
}

({String says, bool short, ForecastBar bar})? _underWarn(
  Words t,
  ForecastBars bars,
  int floor,
  String Function(int) money,
) => switch (bars.goesUnder(floor)) {
  null => null,
  final u => (
    says: u.date == bars.today
        ? t.forecastUnderToday(money(floor))
        : t.forecastUnderOn(money(floor), barDay(t, u.date, bars.today)),
    short: false,
    bar: bars.stretches.firstWhere((b) => b.has(u.date)),
  ),
};

/// [barsWarn], after the day the account goes under [floor] when that comes
/// first: "Runs out on" can be most of a year off, and the nearer day is the
/// one the person asked to be told.
List<({String says, bool short, ForecastBar bar})> barsWarns(
  Words t,
  ForecastBars bars,
  int floor,
  String Function(int) money,
) {
  final gravest = barsWarn(t, bars, floor, money);
  if (gravest == null) return const [];
  final out = bars.runsOut, under = bars.goesUnder(floor);
  return [
    if (out != null && under != null && under.date.isBefore(out.date))
      _underWarn(t, bars, floor, money)!,
    gravest,
  ];
}

/// A dated line of a bar's sum. A payment by its category's name, as Budget
/// has it; anything else by its payee, or which way a transfer goes.
String barRowName(Words t, RegisterRow r, {required bool goal}) =>
    (goal || r.planCategoryId != null) &&
        r.kind != RowKind.transfer &&
        r.categoryLabel.isNotEmpty
    ? r.categoryLabel
    : r.kind != RowKind.transfer
    ? rowPayee(t, r)
    : r.amount < 0
    ? t.planTransferTo(rowPayee(t, r))
    : t.planTransferFrom(rowPayee(t, r));

/// A line of a bar's sum that is no dated row.
String barLineFor(Words t, LedgerData data, BarLine l) {
  final names = [for (final id in l.of) data.accounts[id]?.name].nonNulls;
  switch (l.kind) {
    case BarLineKind.owed:
      return t.barsOwed(names.first);
    case BarLineKind.putAside:
      return t.barsPutAside(names.join(', '));
    case BarLineKind.fromPutAside:
      return t.barsFromPutAside(names.join(', '));
    case BarLineKind.row || BarLineKind.goal || BarLineKind.spending:
      final account = data.accounts[l.of.first];
      if (account != null && account.isBalanceSheet) {
        return account.isCash
            ? t.barsWallet(account.name)
            : isCard(data, account)
            ? t.barsCard(account.name)
            // A loan's payment, or what a second bank needs: money moved.
            : t.planTransferTo(account.name);
      }
      return t.barsSpending(names.join(', '));
  }
}

/// What a bar's sum leaves out until the person says, and the row each is
/// put right on.
List<({String key, String says, RegisterRow? row})> barNotes(
  Words t,
  LedgerData data,
  AccountInfo account,
  ForecastBars bars,
  ForecastBar bar,
  String Function(int) money,
) {
  final first = bar.from == bars.today;
  // Only what the lines above can't say: more put aside than the account
  // holds, or a Safety net nothing says the account of.
  final kept = !first
      ? null
      : builtUpIn(
          data,
          account,
          today: bars.today,
          until: bars.today,
          funds: false,
        );
  final aside = kept == null
      ? ''
      : builtUpSays(
          t,
          kept.amount > bars.working
              ? kept
              : (
                  amount: 0,
                  names: const [],
                  byCategory: const {},
                  noAccount: kept.noAccount,
                ),
          account: account.name,
          holds: max(0, bars.working),
          money: (v) => money(v.abs()),
        );
  return [
    if (aside.isNotEmpty) (key: 'forecast-put-aside', says: aside, row: null),
    if (bars.needsPay case final l? when bar.has(l.date))
      (
        key: 'forecast-needs-pay',
        says: t.barsNeedsPay(
          barRowName(t, l.row!, goal: l.kind == BarLineKind.goal),
          barDay(t, l.date, bars.today),
        ),
        row: l.row,
      ),
    if (first)
      for (final r in bars.late)
        (
          key: 'forecast-late',
          says: t.barsLate(rowPayee(t, r), money(r.amount), sayDate(t, r.date)),
          row: r,
        ),
  ];
}
