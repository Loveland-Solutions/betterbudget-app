import 'budget.dart';
import 'forecast.dart';
import 'income_ask.dart';
import 'ledger.dart';
import 'loan_by_hand.dart';
import 'pay.dart';

// The money in a bank account that is put aside for later, for the Projected
// Balance bars (owner, 2026-12-25, #830): what each category holds today,
// what the plan sets aside out of each payday to come, and what is paid out
// of it. A bar takes it off, so where this isn't sure it errs high.

/// What is put aside from [date] on, by category.
typedef Aside = ({DateTime date, int amount, Map<int, int> of});

/// Money that leaves a category on [date]; [via] is the account that pays.
typedef _Spend = ({DateTime date, int category, int amount, int via});

/// A second bank account, as its own bars have it: the money still to come
/// into it, what its budget spends and what its cards owe today.
typedef FilledBank = ({
  List<({DateTime date, int amount})> comesIn,
  List<({int id, DateTime date, int amount})> spent,
  Map<int, int> owed,
});

/// What [account] holds for later from [today] through [horizon], the first
/// from today and then each day it changes.
///
/// - Today: what its categories hold ([builtUpIn]), never more than [most],
///   what the account has; the rest is somewhere else. What they hold for a
///   card's debt that is already taken out ([owed]) is not counted again.
/// - Each payday to come puts aside what the plan asks for its budget period,
///   never more than comes in. What this period is still short is in the next
///   money that comes in; what its pay already brought and nobody has assigned
///   yet is put aside today ([_fromHere], #924). A bill or a goal gets nothing
///   in the period it is due: its cost comes out on its date.
/// - A Safety net nothing says the account of is where there is most room for
///   it ([_netIn], #860).
/// - [banks] are the second bank accounts this one fills: what their
///   categories hold past what they have is here, and so is what their plans
///   ask for past what comes in there.
/// - A payment out of a category takes down what that category holds, and
///   only that. One made with a card or a wallet does so when the bank pays
///   the card or fills the wallet ([rows] and [spent]).
List<Aside> asidesOf(
  LedgerData data,
  AccountInfo account, {
  required DateTime today,
  required DateTime horizon,
  required int most,
  required List<({DateTime date, RegisterRow row})> rows,
  required List<({int id, DateTime date, int amount})> spent,
  required Map<int, int> owed,
  Map<int, FilledBank> banks = const {},
}) {
  final funding = fundingAccount(data, account) == account.id;
  // The cards, loans and wallets whose spending comes out of [bank].
  Set<int> fedBy(int bank) => {
    for (final a in data.openAccounts)
      if (fundedWith(a, account) && payerOf(data, a) == bank) a.id,
  };
  final feeds = fedBy(account.id);
  // A loan paid by hand is paid out of its category.
  List<_Spend> byHand(
    int bank,
    List<({int id, DateTime date, int amount})> spent,
  ) => [
    for (final x in spent)
      if (data.accounts[x.id] case final loan?
          when loan.isOwed && !isCard(data, loan))
        if (Budget.loanCategory(data, x.id) case final id?)
          (date: x.date, category: id, amount: x.amount, via: bank),
  ];
  // What goes on a second bank's card is out of that bank when the card is
  // next paid.
  List<_Spend> ofBank(int bank) => [
    ..._spendsOf(data, [bank], today, horizon),
    ...byHand(bank, banks[bank]!.spent),
    for (final id in fedBy(bank))
      if (_spendsOf(data, [id], today, horizon) case final its
          when its.isNotEmpty)
        if (paymentsInto(
              data,
              data.accounts[id]!,
              start: today,
              until: horizon,
            ).map((p) => p.date).toList()
            case final paid)
          for (final s in its)
            (
              date:
                  (paid.where((d) => !d.isBefore(s.date)).toList()..sort())
                      .firstOrNull ??
                  s.date,
              category: s.category,
              amount: s.amount,
              via: bank,
            ),
  ];
  final spends = [
    ..._spendsOf(data, [account.id, ...feeds], today, horizon),
    ...byHand(account.id, spent),
    for (final bank in banks.keys) ...ofBank(bank),
  ];

  /// What the categories of [bank] hold for later, less what is already
  /// taken out for the cards and loans they pay ([owed]).
  Map<int, int> keptIn(AccountInfo bank, Map<int, int> owed) {
    final kept = <int, int>{
      ...?builtUpIn(
        data,
        bank,
        today: today,
        until: today,
        funds: false,
      )?.byCategory,
    };
    for (final id in kept.keys.toList()) {
      final loans = loansOfCategory(data, id);
      if (loans.isEmpty) continue;
      var less = loans.fold(0, (a, l) => a + (owed[l.id] ?? 0));
      for (final s in spends) {
        if (s.category == id && !s.date.isAfter(today)) less += s.amount;
      }
      _take(kept, id, less);
    }
    return kept;
  }

  /// What each category has for later, wherever the money is.
  final saved = keptIn(account, owed);
  // The part of it that is here.
  final here = {...saved};
  final net = _netIn(data, account, today);
  if (net != null) {
    saved[net.id] = net.whole;
    here[net.id] = net.here;
  }
  for (final MapEntry(key: id, value: bank) in banks.entries) {
    var fits = data.summaryFor(id).working;
    for (final e in keptIn(data.accounts[id]!, bank.owed).entries) {
      final has = fits <= 0 ? 0 : (e.value < fits ? e.value : fits);
      fits -= has;
      saved[e.key] = e.value;
      if (e.value > has) here[e.key] = e.value - has;
    }
  }
  // Never more than this account has, the largest first.
  final held = <int, int>{};
  var room = most;
  for (final e
      in here.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) {
    final fits = e.value < room ? e.value : room;
    if (fits <= 0) break;
    held[e.key] = fits;
    room -= fits;
  }

  final out = <Aside>[];
  void note(DateTime day) {
    final of = {...held};
    out.add((date: day, amount: of.values.fold(0, (a, v) => a + v), of: of));
  }

  final plans = _savingPlans(
    data,
    account,
    feeds: {
      ...feeds,
      for (final bank in banks.keys) ...{bank, ...fedBy(bank)},
    },
    funding: funding,
  );

  // What a card owes today and is still to be paid by a scheduled payment
  // comes before what is charged to it later.
  final debt = {
    for (final id in feeds)
      if (data.accounts[id]!.isOwed)
        id: -data.summaryFor(id).working - (owed[id] ?? 0),
  };
  // Charged to a card or paid from a wallet, not yet out of the bank.
  final waiting = <int, List<({int category, int amount})>>{};

  void paidOut(DateTime day) {
    for (final s in spends) {
      if (s.date != day) continue;
      _take(saved, s.category, s.amount);
      if (s.via == account.id) {
        _take(held, s.category, s.amount);
      } else if (banks.containsKey(s.via)) {
        // What that bank couldn't pay itself is moved there the same day
        // ([spent]): what is kept here is what the category still has.
        final has = held[s.category] ?? 0, still = saved[s.category] ?? 0;
        if (has > still) _take(held, s.category, has - still);
      } else {
        (waiting[s.via] ??= []).add((category: s.category, amount: s.amount));
      }
    }
    final into = <int, int>{};
    for (final r in rows) {
      final to = r.row.otherAccountId;
      if (r.date != day || r.row.amount >= 0 || !feeds.contains(to)) continue;
      var amount = -r.row.amount;
      final owes = debt[to] ?? 0;
      if (owes > 0) {
        final part = amount < owes ? amount : owes;
        debt[to!] = owes - part;
        amount -= part;
      }
      into[to!] = (into[to] ?? 0) + amount;
    }
    for (final x in spent) {
      if (x.date == day && feeds.contains(x.id)) {
        into[x.id] = (into[x.id] ?? 0) + x.amount;
      }
    }
    for (final MapEntry(key: id, value: amount) in into.entries) {
      var left = amount;
      final queue = waiting[id] ?? [];
      while (left > 0 && queue.isNotEmpty) {
        final w = queue.removeAt(0);
        final part = w.amount < left ? w.amount : left;
        _take(held, w.category, part);
        left -= part;
        if (part < w.amount) {
          queue.insert(0, (category: w.category, amount: w.amount - part));
        }
      }
    }
  }

  // The second bank each category is paid from.
  final bankOf = <int, int>{
    for (final p in plans)
      if (data.paidFrom[p.categoryId] case final from?)
        for (final bank in banks.keys)
          if (from == bank || fedBy(bank).contains(from)) p.categoryId: bank,
  };
  final by = data.periodSchedule;
  final incomes = <DateTime, int>{};
  for (final r in rows) {
    if (r.row.amount > 0 && r.date.isAfter(today)) {
      incomes[r.date] = (incomes[r.date] ?? 0) + r.row.amount;
    }
  }
  final days = <DateTime>{
    ...incomes.keys,
    for (final s in spends)
      if (s.date.isAfter(today)) s.date,
    for (final r in rows)
      if (r.date.isAfter(today) && feeds.contains(r.row.otherAccountId)) r.date,
    for (final x in spent)
      if (x.date.isAfter(today) && feeds.contains(x.id)) x.date,
  }.toList()..sort();

  // What a Fund's plan asked and no money came in for.
  final missed = <int, int>{};
  var next = 0;
  for (
    var p = budgetPeriod(today, by);
    !p.start.isAfter(horizon);
    p = nextBudgetPeriod(p, by)
  ) {
    final paydays = [
      for (final d in incomes.keys)
        if (!d.isBefore(p.start) && !d.isAfter(p.end)) d,
    ]..sort();
    final comesIn = paydays.fold(0, (a, d) => a + incomes[d]!);
    final asked = _asked(data, plans, p, saved: saved, today: today);
    final first = !p.start.isAfter(today);
    // A second bank puts aside for its own what comes in there, as its own
    // bars have it ([fits] below); the rest is asked of this one.
    for (final MapEntry(key: bank, value: its) in banks.entries) {
      final comes = its.comesIn
          .where((x) => !x.date.isBefore(p.start) && !x.date.isAfter(p.end))
          .fold(0, (a, x) => a + x.amount);
      final ids = [
        for (final id in asked.keys)
          if (bankOf[id] == bank) id,
      ];
      final all = ids.fold(0, (a, id) => a + asked[id]!);
      if (comes <= 0 || all <= 0) continue;
      for (final id in ids) {
        final there = comes >= all
            ? asked[id]!
            : (asked[id]! * (comes / all)).floor();
        saved[id] = (saved[id] ?? 0) + there;
        asked[id] = asked[id]! - there;
      }
    }
    for (final e in missed.entries) {
      asked[e.key] = (asked[e.key] ?? 0) + e.value;
    }
    missed.clear();
    final now = !first
        ? const <int, int>{}
        : _fromHere(
            data,
            account,
            p,
            asked: {
              for (final e in asked.entries)
                // Its own bank's pay is in: that one puts it aside.
                if (bankOf[e.key] == null ||
                    _cameIn(data, bankOf[e.key]!, p, today) == 0)
                  e.key: e.value,
            },
            comesIn: comesIn,
            funding: funding,
            today: today,
          );
    for (final MapEntry(key: id, value: v) in now.entries) {
      asked[id] = asked[id]! - v;
      saved[id] = (saved[id] ?? 0) + v;
      final fits = v < room ? v : room;
      if (fits <= 0) continue;
      held[id] = (held[id] ?? 0) + fits;
      room -= fits;
    }
    if (first) note(today);
    final whole = asked.values.fold(0, (a, v) => a + v);
    final fits = whole <= comesIn ? 1.0 : comesIn / whole;
    final toGive = <int, int>{};
    for (final MapEntry(key: id, value: v) in asked.entries) {
      final given = fits == 1 ? v : (v * fits).floor();
      if (given > 0) toGive[id] = given;
      // What a second bank is short of is this one's to put aside, above.
      if (funding && given < v && typeOf(data, id) == CategoryType.fund) {
        missed[id] = v - given;
      }
    }
    final rest = {...toGive};
    while (next < days.length && !days[next].isAfter(p.end)) {
      final day = days[next++];
      if (incomes[day] case final came?) {
        for (final MapEntry(key: id, value: v) in toGive.entries) {
          final part = day == paydays.last
              ? rest[id]!
              : (v * (came / comesIn)).floor();
          rest[id] = rest[id]! - part;
          if (part <= 0) continue;
          saved[id] = (saved[id] ?? 0) + part;
          held[id] = (held[id] ?? 0) + part;
        }
      }
      paidOut(day);
      note(day);
    }
    if (!nextBudgetPeriod(p, by).start.isAfter(p.start)) break;
  }
  return out;
}

/// The part of [asked], what this period's plans are still short, that is
/// already here (#924): a share for the pay of the period that is in, and
/// what the pay to come ([comesIn]) can't cover. Without it, confirming the
/// pay would set the money for a goal free while Budget still asks for it.
/// Never more than is left to assign: money with another job is taken out as
/// that.
Map<int, int> _fromHere(
  LedgerData data,
  AccountInfo account,
  BudgetSpan p, {
  required Map<int, int> asked,
  required int comesIn,
  required bool funding,
  required DateTime today,
}) {
  final whole = asked.values.fold(0, (a, v) => a + v);
  if (whole <= 0) return const {};
  final came = _cameIn(data, account.id, p, today);
  if (!funding && came == 0) return const {};
  final later = comesIn <= 0
      ? 0.0
      : comesIn / (came + comesIn > whole ? came + comesIn : whole);
  final want = {
    for (final e in asked.entries) e.key: e.value - (e.value * later).ceil(),
  };
  final all = want.values.fold(0, (a, v) => a + v);
  if (all <= 0) return const {};
  final free =
      Budget.of(
            data.viewOfBudget(account.budgetId),
            start: p.start,
            end: p.end,
            today: today,
          ).pools
          .where((x) => x.currency == account.currency)
          .fold(0, (a, x) => a + x.notAssigned);
  if (free <= 0) return const {};
  final fits = free >= all ? 1.0 : free / all;
  return {
    for (final e in want.entries)
      if ((e.value * fits).floor() case final v when v > 0) e.key: v,
  };
}

/// The income and money moved in that [bank] got in [p] through [today].
int _cameIn(LedgerData data, int bank, BudgetSpan p, DateTime today) {
  var sum = 0;
  for (final t in data.txns) {
    final d = dateOnly(t.date);
    if (t.scheduled || d.isBefore(p.start) || d.isAfter(today)) continue;
    if (t.entries.any((e) {
      final type = data.accounts[e.accountId]?.type;
      return type == AccountType.equity || type == AccountType.expense;
    })) {
      continue;
    }
    for (final e in t.entries) {
      if (e.accountId == bank && e.amount > 0) sum += e.amount;
    }
  }
  return sum;
}

void _take(Map<int, int> from, int id, int amount) {
  final has = from[id] ?? 0;
  if (amount >= has) {
    from.remove(id);
  } else {
    from[id] = has - amount;
  }
}

/// Everything known to be paid out of a category from one of [accounts]:
/// scheduled rows, the later copies of its bill, and savings goals.
List<_Spend> _spendsOf(
  LedgerData data,
  List<int> accounts,
  DateTime today,
  DateTime horizon,
) {
  final txns = {
    for (final t in data.txns)
      if (t.scheduled) t.id: t,
  };
  final out = <_Spend>[];
  for (final via in accounts) {
    void add(DateTime date, int category, int amount) {
      if (amount <= 0 || date.isAfter(horizon)) return;
      out.add((
        date: date.isBefore(today) ? today : dateOnly(date),
        category: category,
        amount: amount,
        via: via,
      ));
    }

    final scheduled = data.registerFor(via).scheduled;
    for (final r in scheduled) {
      if (r.amount >= 0) continue;
      var filed = false;
      for (final e in txns[r.txnId]?.entries ?? const <EntryData>[]) {
        if (data.accounts[e.accountId]?.type != AccountType.expense) continue;
        filed = true;
        add(r.date, e.accountId, e.amount);
      }
      // A payment into a card or loan has no category of its own.
      if (!filed && r.planCategoryId != null) {
        add(r.date, r.planCategoryId!, -r.amount);
      }
    }
    for (final r in projectScheduled(
      scheduled,
      until: horizon,
      payById: data.payScheduleById,
      planOf: (id) =>
          data.accounts[id]?.deleted ?? false ? null : data.plans[id],
      skipped: (plan) => Budget.skippedBills(data, plan),
      said: (id) => saidPayday(data.prefs, id),
      pays: data.paySchedules,
    )) {
      if (r.planCategoryId case final id?) add(r.date, id, -r.amount);
    }
    for (final g in projectGoals(
      data,
      accountId: via,
      today: today,
      until: horizon,
      funds: false,
    )) {
      add(g.date, g.category, -g.amount);
    }
  }
  return out;
}

/// The plans that put money aside in [account] for later: those paid from
/// it and, when pay goes into it, from its cards and wallets or from no
/// account the person has named.
List<CategoryPlan> _savingPlans(
  LedgerData data,
  AccountInfo account, {
  required Set<int> feeds,
  required bool funding,
}) => [
  for (final p in data.plans.values)
    if (data.accounts[p.categoryId] case final c?
        when c.type == AccountType.expense &&
            !c.deleted &&
            !c.archived &&
            c.currency == account.currency &&
            c.budgetId == account.budgetId &&
            typeOf(data, c.id) != CategoryType.dayToDay)
      if (data.paidFrom[c.id] case final from
          when from == account.id ||
              funding && from == null ||
              feeds.contains(from))
        p,
];

/// The part of a Safety net with no Paid from that [account] is taken to
/// hold, where there are several bank accounts: the one with the most room
/// comes first, then the next, so none of it is counted as free anywhere,
/// and an account it isn't in isn't said to run out. Room is what is left
/// before more money comes in ([_roomIn]), not today's balance, or the net
/// would seem to move into Checking each payday; what fits nowhere is taken
/// from the balances all the same. Null with none, or when there is a Paid
/// from.
({int id, int whole, int here})? _netIn(
  LedgerData data,
  AccountInfo account,
  DateTime today,
) {
  final funding = fundingAccount(data, account);
  if (funding == null) return null;
  BuiltUp? builtUp(AccountInfo a) =>
      builtUpIn(data, a, today: today, until: today, funds: false);
  final net = builtUp(data.accounts[funding]!)?.noAccount;
  if (net == null) return null;
  final banks = [
    for (final a in data.openAccounts)
      if (a.type == AccountType.asset && !a.isCash && fundedWith(a, account)) a,
  ];
  final here = <int, int>{};
  var left = net.amount;
  void fill(int Function(AccountInfo a) roomIn) {
    final rooms =
        [for (final a in banks) (id: a.id, room: roomIn(a) - (here[a.id] ?? 0))]
          ..sort((a, b) {
            final o = b.room.compareTo(a.room);
            if (o != 0) return o;
            // The one pay goes into first: a bar there errs low.
            return (a.id == funding ? 0 : 1) - (b.id == funding ? 0 : 1);
          });
    for (final r in rooms) {
      final fits = r.room <= 0 ? 0 : (r.room < left ? r.room : left);
      here[r.id] = (here[r.id] ?? 0) + fits;
      left -= fits;
    }
  }

  fill((a) => _roomIn(data, a, today));
  fill((a) => data.summaryFor(a.id).working - (builtUp(a)?.amount ?? 0));
  return (id: net.id, whole: net.amount, here: here[account.id] ?? 0);
}

/// What is left in the bank account [a] before more money is expected in,
/// a month at most: everything planned until then is out, and so is what its
/// own categories hold for later.
int _roomIn(LedgerData data, AccountInfo a, DateTime today) {
  final scheduled = data.registerFor(a.id).scheduled;
  var end = DateTime(today.year, today.month + 1, today.day);
  for (final r in scheduled) {
    final d = dateOnly(r.date);
    if (r.amount > 0 && d.isAfter(today) && !d.isAfter(end)) {
      end = DateTime(d.year, d.month, d.day - 1);
    }
  }
  var room = data.summaryFor(a.id).working;
  for (final r in scheduled) {
    if (r.amount < 0 && !dateOnly(r.date).isAfter(end)) room += r.amount;
  }
  final owed = <int, int>{};
  for (final x in forecastSpending(
    data,
    a,
    today: today,
    until: end,
    atOnce: false,
    funds: false,
    wholeLeft: true,
    owedToday: owed,
  )) {
    room += x.amount;
  }
  room -= owed.values.fold(0, (a, v) => a + v);
  return room -
      (builtUpIn(data, a, today: today, until: end, funds: false)?.amount ?? 0);
}

/// What [plans] ask to be put aside in the budget period [p], by category.
Map<int, int> _asked(
  LedgerData data,
  List<CategoryPlan> plans,
  BudgetSpan p, {
  required Map<int, int> saved,
  required DateTime today,
}) {
  if (plans.isEmpty) return {};
  final now = !p.start.isAfter(today);
  Budget? budget;
  EnvelopeLine? line(int id) => (budget ??= Budget.of(
    data,
    start: p.start,
    end: p.end,
    today: today,
  )).lines[id];
  final out = <int, int>{};
  for (final plan in plans) {
    final id = plan.categoryId;
    int want;
    if (plan.kind == PlanKind.each) {
      final l = line(id);
      want = now ? l?.toAssign ?? 0 : l?.plan?.planned ?? 0;
      if (plan.upTo case final top?) {
        final short = top - (saved[id] ?? 0);
        if (want > short) want = short;
      }
    } else {
      final due = _nextDue(data, plan, p.start);
      if (due == null || !due.isAfter(p.end)) continue;
      if (now) {
        want = line(id)?.toAssign ?? 0;
      } else {
        final short = plan.amount - (saved[id] ?? 0);
        // Through the pay it is asked of, as Budget counts it: one due 02.01
        // is paid from January's.
        final by = _payBefore(data, due);
        var n = 1;
        for (
          var q = p;
          q.end.isBefore(by) && n < 5200;
          q = nextBudgetPeriod(q, data.periodSchedule)
        ) {
          n++;
        }
        want = short <= 0 ? 0 : (short / n).ceil();
      }
    }
    if (want > 0) out[id] = want;
  }
  return out;
}

/// The last payday on or before [due]; [due] itself with no pay set up.
DateTime _payBefore(LedgerData data, DateTime due) {
  DateTime? last;
  for (final s in data.paySchedules) {
    final d = s.lastOnOrBefore(due);
    if (d != null && (last == null || d.isAfter(last))) last = d;
  }
  return last ?? due;
}

/// The first date [plan] is due on or after [from], if it still is.
DateTime? _nextDue(LedgerData data, CategoryPlan plan, DateTime from) {
  final pay = data.payScheduleById(plan.payScheduleId);
  final skip = Budget.skippedBills(data, plan);
  for (var n = 0; n < 5200; n++) {
    final d = Budget.dueAfter(plan, n, pay: pay);
    if (Budget.over(plan, d, pay: pay)) return null;
    if (!d.isBefore(from) && !skip.contains(d)) return d;
    if (!plan.repeats) return null;
  }
  return null;
}
