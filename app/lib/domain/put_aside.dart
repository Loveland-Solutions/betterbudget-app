import 'budget.dart';
import 'forecast.dart';
import 'ledger.dart';
import 'pay.dart';

// The money in a bank account that is put aside for later, for the Projected
// Balance bars (owner, 2026-12-25, #830): what each category holds today,
// what the plan sets aside out of each payday to come, and what is paid out
// of it. A bar takes it off, so where this isn't sure it errs high.

/// What is put aside from [date] on, by category.
typedef Aside = ({DateTime date, int amount, Map<int, int> of});

/// Money that leaves a category on [date]; [via] is the account that pays.
typedef _Spend = ({DateTime date, int category, int amount, int via});

/// What [account] holds for later from [today] through [horizon], the first
/// from today and then each day it changes.
///
/// - Today: what its categories hold ([builtUpIn]), never more than [most],
///   what the account has; the rest is somewhere else. What they hold for a
///   card's debt that is already taken out ([owed]) is not counted again.
/// - Each payday to come puts aside what the plan asks for its budget period,
///   never more than comes in. What this period is still short is in the next
///   money that comes in. A bill or a goal gets nothing in the period it is
///   due: its cost comes out on its date.
/// - A Safety net nothing says the account of is where there is most room for
///   it ([_netIn], #860).
/// - [banks] are the second bank accounts this one fills, true for those no
///   money is expected in: what their categories hold past what they have is
///   here, and so is what their plans put aside when nothing comes in there.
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
  Map<int, bool> banks = const {},
}) {
  final funding = fundingAccount(data, account.currency) == account.id;
  // The cards and wallets whose spending comes out of this account.
  final feeds = {
    for (final a in data.openAccounts)
      if (a.currency == account.currency && payerOf(data, a) == account.id)
        a.id,
  };
  final spends = _spendsOf(
    data,
    [account.id, ...feeds, ...banks.keys],
    today,
    horizon,
  );
  // A loan paid by hand is paid out of its category.
  for (final x in spent) {
    final loan = data.accounts[x.id];
    if (loan == null || !loan.isOwed || isCard(loan)) continue;
    if (Budget.loanCategory(data, x.id) case final id?) {
      spends.add((
        date: x.date,
        category: id,
        amount: x.amount,
        via: account.id,
      ));
    }
  }

  /// What each category has for later, wherever the money is.
  final saved = <int, int>{
    ...?builtUpIn(
      data,
      account,
      today: today,
      until: today,
      funds: false,
    )?.byCategory,
  };
  for (final id in saved.keys.toList()) {
    final loan = Budget.loanOfCategory(data, id);
    if (loan == null) continue;
    var less = owed[loan] ?? 0;
    for (final s in spends) {
      if (s.category == id && !s.date.isAfter(today)) less += s.amount;
    }
    _take(saved, id, less);
  }
  // The part of it that is here.
  final here = {...saved};
  final net = _netIn(data, account, today);
  if (net != null) {
    saved[net.id] = net.whole;
    here[net.id] = net.here;
  }
  for (final bank in banks.keys) {
    var fits = data.summaryFor(bank).working;
    final there = builtUpIn(
      data,
      data.accounts[bank]!,
      today: today,
      until: today,
      funds: false,
    );
    for (final e in (there?.byCategory ?? const <int, int>{}).entries) {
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

  note(today);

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

  final plans = _savingPlans(
    data,
    account,
    feeds: {
      ...feeds,
      for (final MapEntry(key: id, value: alone) in banks.entries)
        if (alone) id,
    },
    funding: funding,
  );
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
    for (final e in missed.entries) {
      asked[e.key] = (asked[e.key] ?? 0) + e.value;
    }
    missed.clear();
    final whole = asked.values.fold(0, (a, v) => a + v);
    final fits = whole <= comesIn ? 1.0 : comesIn / whole;
    final toGive = <int, int>{};
    for (final MapEntry(key: id, value: v) in asked.entries) {
      final given = fits == 1 ? v : (v * fits).floor();
      if (given > 0) toGive[id] = given;
      if (given < v && typeOf(data, id) == CategoryType.fund) {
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
            typeOf(data, c.id) != CategoryType.dayToDay)
      if (data.paidFrom[c.id] case final from
          when from == account.id ||
              funding && from == null ||
              feeds.contains(from))
        p,
];

/// The part of a Safety net with no Paid from that [account] is taken to
/// hold, where there are several bank accounts: the one with the most room
/// past what its own categories hold comes first, then the next, so none of
/// it is counted as free anywhere, and an account it isn't in isn't said to
/// run out. Null with none, or when there is a Paid from.
({int id, int whole, int here})? _netIn(
  LedgerData data,
  AccountInfo account,
  DateTime today,
) {
  final funding = fundingAccount(data, account.currency);
  if (funding == null) return null;
  BuiltUp? builtUp(AccountInfo a) =>
      builtUpIn(data, a, today: today, until: today, funds: false);
  final net = builtUp(data.accounts[funding]!)?.noAccount;
  if (net == null) return null;
  final rooms =
      [
        for (final a in data.openAccounts)
          if (a.type == AccountType.asset &&
              !a.isCash &&
              a.currency == account.currency)
            (
              id: a.id,
              room: data.summaryFor(a.id).working - (builtUp(a)?.amount ?? 0),
            ),
      ]..sort((a, b) {
        final o = b.room.compareTo(a.room);
        if (o != 0) return o;
        // The one pay goes into first: a bar there errs low.
        return (a.id == funding ? 0 : 1) - (b.id == funding ? 0 : 1);
      });
  var left = net.amount;
  for (final r in rooms) {
    final fits = r.room <= 0 ? 0 : (r.room < left ? r.room : left);
    if (r.id == account.id) return (id: net.id, whole: net.amount, here: fits);
    left -= fits;
  }
  return null;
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
        var n = 1;
        for (
          var q = p;
          q.end.isBefore(due) && n < 5200;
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
