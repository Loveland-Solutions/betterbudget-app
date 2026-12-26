import 'ledger.dart';
import 'money.dart' show Currency;
import 'pay.dart';
import 'sync.dart' show MadeHow;

// "Is this your expected paycheck, or extra money?" (owner, 2026-12-26:
// "This should take the guess work out of it. If they enter anything under
// income for a given source, they should be asked if it's extra money or the
// expected paycheck"). Two facts about a row of income, kept apart: where it
// came from, and whether it is the paycheck expected on a payday. The
// paycheck is the row's pay ([RegisterRow.payScheduleId]); the rest is said
// by a setting on the row, by its id.

/// A paycheck typed by hand: the payday it is, whatever day it is dated.
/// The app's own scheduled payday has none, and is on its day.
const incomePaydayPrefix = 'income.payday.';
String incomePaydayKey(int txnId) => '$incomePaydayPrefix$txnId';

/// Extra money: the id of the pay it came from ("a bonus from Altan Gadas,
/// but not a scheduled paycheck"), or [incomeNoPay].
const incomeExtraPrefix = 'income.extra.';
String incomeExtraKey(int txnId) => '$incomeExtraPrefix$txnId';

/// A row already in that was marked as income and is still to be asked
/// about, with where it came from as [incomeExtraKey] has it.
const incomeAskPrefix = 'income.ask.';
String incomeAskKey(int txnId) => '$incomeAskPrefix$txnId';

/// Income from none of the pays set up: a gift.
const incomeNoPay = '0';

/// The setting's word for a pay, or for none.
String incomeSource(int? payId) => payId == null ? incomeNoPay : '$payId';

/// What 0.206 and 0.207 kept of a row typed ahead: the pay picked for it, or
/// [incomeNoPay] for "It's extra". Read, never written.
const _payForPrefix = 'income.payFor.';

/// That [txnId] was said to be extra money, and from which pay
/// ([incomeSource]), or null.
String? saidExtra(Map<String, String> prefs, int txnId) =>
    prefs[incomeExtraKey(txnId)] ??
    (prefs['$_payForPrefix$txnId'] == incomeNoPay &&
            prefs[incomeAskKey(txnId)] == null
        ? incomeNoPay
        : null);

/// Where income still to be asked about came from ([incomeSource]), or null
/// when nobody said.
String? incomeSourceAsked(Map<String, String> prefs, int txnId) =>
    prefs[incomeAskKey(txnId)] ?? prefs['$_payForPrefix$txnId'];

/// The payday [txnId] was said to be the paycheck of, or null.
DateTime? saidPayday(Map<String, String> prefs, int txnId) =>
    switch (prefs[incomePaydayKey(txnId)]) {
      final key? => parseDateKey(key),
      null => null,
    };

/// Whether [row] is a paycheck the person typed ahead for a payday, not the
/// app's own payday, which keeps its day too once it is dated far from it
/// (#910).
bool typedAhead(Map<String, String> prefs, RegisterRow row) =>
    row.madeHow != MadeHow.scheduled && saidPayday(prefs, row.txnId) != null;

/// The payday [row], a paycheck of [pay], is: the one it was said to be,
/// else the nearest to its date. Said before the pay's days were changed, it
/// is the nearest of the new ones.
DateTime paydayOf(LedgerData data, PaySchedule pay, RegisterRow row) =>
    switch (saidPayday(data.prefs, row.txnId)) {
      final said? => pay.paydaySaid(said),
      null => pay.plannedFor(row.date, paid: row.amount),
    };

/// The pay [row]'s money came from: its paycheck, extra money from it, or
/// still to be asked which.
int? incomeFrom(LedgerData data, RegisterRow row) =>
    row.payScheduleId ??
    (row.isIncome
        ? data
              .payScheduleById(
                int.tryParse(
                  saidExtra(data.prefs, row.txnId) ??
                      incomeSourceAsked(data.prefs, row.txnId) ??
                      '',
                ),
              )
              ?.id
        : null);

/// A paycheck the question offers: which pay's, on which payday.
typedef IncomeChoice = ({PaySchedule pay, DateTime payday});

/// The paychecks income of [amount] on [date] into [accountId] could be:
/// for each pay that goes into it (only [from], when the person said which),
/// one gone by that is still waiting for its pay, else the payday nearest to
/// the date, or the one after it when that one's pay has come. Empty when nothing is expected there, so nothing is asked.
///
/// [but]: the row itself, when it is in the ledger already. [taken]:
/// paydays, by pay, answered for on this phone and not in the ledger yet.
List<IncomeChoice> incomeChoices(
  LedgerData data, {
  required int accountId,
  required DateTime date,
  required DateTime today,
  int? amount,
  int? from,
  int? but,
  Set<(int, DateTime)> taken = const {},
}) {
  final pays = [
    for (final p in data.paySchedules)
      if (p.accountId == accountId && (from == null || p.id == from)) p,
  ];
  if (pays.isEmpty) return const [];
  final register = data.registerFor(accountId);
  final ahead = dateOnly(date).isAfter(dateOnly(today));
  return [
    for (final p in pays)
      if (() {
            final came = {
              for (final (id, day) in taken)
                if (id == p.id) day,
              for (final r in register.posted)
                if (r.payScheduleId == p.id && r.txnId != but)
                  paydayOf(data, p, r),
              // One typed ahead holds its payday against another typed
              // ahead; money that is in is that same paycheck, arrived.
              if (ahead)
                for (final r in register.scheduled)
                  if (r.payScheduleId == p.id && r.txnId != but)
                    if (typedAhead(data.prefs, r)) paydayOf(data, p, r),
            };
            var near = p.plannedFor(date, paid: amount);
            // Not one that isn't coming: the first payday is later.
            if (p.beforeFirst(near) && !near.isBefore(dateOnly(today))) {
              near = p.comingAfter(near);
            }
            // One kept from before the First payday is none of the paydays
            // above, and is this one when it is nearer.
            int away(DateTime d) => d.difference(dateOnly(date)).inHours.abs();
            final kept = [
              for (final r in register.scheduled)
                if (r.payScheduleId == p.id && r.txnId != but)
                  if (saidPayday(data.prefs, r.txnId) case final d?
                      when p.wellBeforeFirst(d) && !came.contains(d))
                    d,
            ]..sort((a, b) => away(a).compareTo(away(b)));
            if (kept.isNotEmpty && away(kept.first) <= away(near)) {
              return kept.first;
            }
            if (!ahead && near != dateOnly(date)) {
              // Pay that comes late is the late one's, not the next's.
              final late = [
                for (final r in register.scheduled)
                  if (r.payScheduleId == p.id && r.txnId != but)
                    if (paydayOf(data, p, r) case final d
                        when d.isBefore(dateOnly(date)) && !came.contains(d))
                      d,
              ]..sort();
              if (late.isNotEmpty) return late.last;
            }
            if (!came.contains(near)) return near;
            final next = p.comingAfter(near);
            return next == payNever || came.contains(next) ? null : next;
          }()
          case final payday?)
        (pay: p, payday: payday),
  ];
}

/// What to ask about [row], or empty when there is nothing to: income typed
/// ahead that nobody has said is the paycheck or extra, or income marked on
/// a row already in ([incomeAskKey]).
List<IncomeChoice> incomeAsked(
  LedgerData data,
  RegisterRow row, {
  required DateTime today,
}) {
  final ask = incomeSourceAsked(data.prefs, row.txnId);
  if (row.payScheduleId != null ||
      row.planCategoryId != null ||
      row.projected ||
      !row.isIncome ||
      !(row.scheduled || data.prefs.containsKey(incomeAskKey(row.txnId))) ||
      saidExtra(data.prefs, row.txnId) != null) {
    return const [];
  }
  return incomeChoices(
    data,
    accountId: row.accountId,
    date: row.date,
    today: today,
    amount: row.amount,
    from: data.payScheduleById(int.tryParse(ask ?? ''))?.id,
    but: row.txnId,
  );
}

/// The earliest of [ids], rows a bank file brought into [accountId], that
/// asks whether it is the paycheck; null when none does.
RegisterRow? firstAsked(
  LedgerData data,
  int accountId,
  List<int> ids,
  DateTime today,
) => ([
  for (final r in data.registerFor(accountId).posted)
    if (ids.contains(r.txnId) && incomeAsked(data, r, today: today).isNotEmpty)
      r,
]..sort((a, b) => a.date.compareTo(b.date))).firstOrNull;

/// [rows] scheduled in an account, without income still to be asked about:
/// it may be the paycheck already expected, and counting both would show
/// more money than there is.
List<RegisterRow> withoutAsked(
  LedgerData data,
  List<RegisterRow> rows, {
  required DateTime today,
}) => data.paySchedules.isEmpty
    ? rows
    : [
        for (final r in rows)
          if (incomeAsked(data, r, today: today).isEmpty) r,
      ];

/// [rows] without the paydays whose pay may be in already: money in the
/// account that is still to be asked about. Of two it could be, the larger.
/// The paydays after them are worked out from [rows] first.
List<RegisterRow> withoutMaybeIn(
  LedgerData data,
  int accountId,
  List<RegisterRow> rows, {
  required DateTime today,
}) {
  if (data.paySchedules.isEmpty ||
      !data.prefs.keys.any((k) => k.startsWith(incomeAskPrefix))) {
    return rows;
  }
  final maybe = <(int, DateTime)>{};
  for (final r in data.registerFor(accountId).posted) {
    final all = incomeAsked(data, r, today: today);
    if (all.isEmpty) continue;
    // A pay that hasn't started when the money came is the less likely.
    final begun = [
      for (final c in all)
        if (!c.pay.beforeFirst(c.pay.plannedFor(r.date, paid: r.amount))) c,
    ];
    final most = (begun.isEmpty ? all : begun).reduce(
      (a, b) => b.pay.amountOn(b.payday) > a.pay.amountOn(a.payday) ? b : a,
    );
    maybe.add((most.pay.id, most.payday));
  }
  return [
    for (final r in rows)
      if (data.payScheduleById(r.payScheduleId) case final p?
          when r.amount > 0 && maybe.contains((p.id, paydayOf(data, p, r))))
        ...const <RegisterRow>[]
      else
        r,
  ];
}

/// Paychecks of [pay] still waiting in Scheduled from before [first], oldest
/// first: what "Remove the paychecks before 12.25?" asks about.
List<TxnData> paychecksBefore(
  LedgerData data,
  PaySchedule pay,
  DateTime first,
) => [
  for (final t in data.txns)
    if (t.scheduled &&
        t.payScheduleId == pay.id &&
        t.date.isBefore(dateOnly(first)))
      t,
]..sort((a, b) => a.date.compareTo(b.date));

/// What [t], a paycheck, brings in and in which currency.
({int amount, Currency currency}) paycheckAmount(LedgerData data, TxnData t) {
  final e = t.entries.firstWhere(
    (e) => data.accounts[e.accountId]?.isBalanceSheet ?? false,
    orElse: () => t.entries.first,
  );
  return (amount: e.amount, currency: e.currency);
}
