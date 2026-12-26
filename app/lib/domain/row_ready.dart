import 'dart:math' show max, min;

// What a Budget row says about its money (#764, phone #774): how much of a
// payment or goal is ready, and what the row still needs. The computer's
// Budget page and the phone's snapshot both read it from here, so the two
// say the same figures.

import 'budget.dart';
import 'ledger.dart';

/// How much of a payment is [ready] out of its [whole]; [unpaid] is the
/// date of an earlier payment the row stands on, not paid yet.
typedef RowReady = ({int ready, int whole, DateTime? unpaid});

/// A payment or goal being saved for now (#764): how much of the whole of
/// it is ready. Null for any other row, and for one paid or skipped this
/// period, ended, or not begun: those say what they did. A payment's is
/// never more than its Left: money spent from the category isn't there for
/// it (the two reviews). A goal's is what was set aside, since buying
/// early isn't falling behind (owner, 2026-11-13).
RowReady? readyOf(LedgerData data, Budget budget, int id) {
  final l = budget.lines[id];
  final p = l?.plan;
  final type = typeOf(data, id);
  if (l == null ||
      p == null ||
      (type != CategoryType.bill && type != CategoryType.goal)) {
    return null;
  }
  final whole = p.plan.amount;
  if (p.plan.kind != PlanKind.byDate ||
      whole <= 0 ||
      p.ended ||
      p.waiting ||
      p.finished ||
      p.pastDate ||
      p.noBills.isNotEmpty ||
      l.paidOn != null) {
    return null;
  }
  final toward = p.toward > 0 ? p.toward : 0;
  final held = l.left > 0 ? l.left : 0;
  final recurring = type == CategoryType.bill;
  // The payment before this one has no row yet and its money is still
  // here: the row stays on it until it's entered (owner, 2026-12-14). What
  // the category holds is what's ready for it. With nothing there it stays
  // too while that payment is still to make (#922).
  if (recurring && p.unpaidBefore != null && (held > 0 || p.owed > 0)) {
    return (ready: held, whole: whole, unpaid: p.unpaidBefore);
  }
  return (
    ready: recurring && held < toward ? held : toward,
    whole: whole,
    unpaid: null,
  );
}

/// What a plan's part still asks on the row and in the lists. A category
/// that isn't a payment, with money already in its part, doesn't ask for
/// the rest: taking some out for another category would have it ask for
/// that back all month (owner, 2026-12-14). A part with nothing in it yet
/// still asks. A [finished] period asks nothing (#468).
int planNeedOf(
  LedgerData data,
  Budget budget,
  int id, {
  required bool finished,
}) {
  final l = budget.lines[id];
  if (l == null || finished || l.toAssign <= 0) return 0;
  final type = typeOf(data, id);
  if (type != CategoryType.bill && type != CategoryType.goal) {
    final p = l.plan;
    final parts = p?.shares ?? const [];
    final begun = parts.isEmpty
        ? l.assigned > 0
        : !parts.indexed.any(
            (s) =>
                s.$2.amount > 0 &&
                (s.$1 >= p!.held.length || p.held[s.$1] <= 0),
          );
    if (begun) return 0;
  }
  return l.toAssign;
}

/// What a category needs now (#764): its plan's part for this period not
/// assigned yet, or what it's overspent. A [finished] period asks nothing
/// (#468), and spent ahead by a paycheck ([ahead]) is no shortfall.
int needOf(
  LedgerData data,
  Budget budget,
  int id, {
  required bool finished,
  required bool ahead,
}) {
  final l = budget.lines[id];
  if (l == null) return 0;
  final wants = planNeedOf(data, budget, id, finished: finished);
  if (wants > 0) return wants;
  // A repeating goal's spending past its date's money came out of the next
  // one's, whose part is worked out again (#425): not asked for at once.
  final over = -l.left - (l.plan?.overrun ?? 0);
  return l.left < 0 && !ahead && !finished && over > 0 ? over : 0;
}

/// What a row's figures say about its plan (#856): nothing to say, the
/// proper amount is in (green), or it's short and asks for the rest (gold).
enum RowTone { plain, enough, short }

/// The tone of a row's Assigned, and of what is set aside or saved in it.
/// A period that is over asks nothing, and neither does an As needed
/// category with some of its part in ([planNeedOf]): both are plain, not
/// green, since the part isn't all there.
RowTone toneOf(
  LedgerData data,
  Budget budget,
  int id, {
  required bool finished,
}) {
  final l = budget.lines[id];
  final p = l?.plan;
  if (l == null || p == null || p.waiting || p.ended) return RowTone.plain;
  if (l.toAssign <= 0) {
    return p.planned > 0 || p.toward > 0 || p.done
        ? RowTone.enough
        : RowTone.plain;
  }
  return planNeedOf(data, budget, id, finished: finished) > 0
      ? RowTone.short
      : RowTone.plain;
}

/// What is set aside in a row for a payment, or saved for a goal, as its
/// figure says it (#856): never more than the category holds ([left]), even
/// for a goal some of which is spent already. Its tone is Assigned's
/// ([tone]), but a payment all of which is there is green whoever's part is
/// short, and one that money was taken out of isn't, though its part went
/// in.
({int amount, RowTone tone}) asideOf(
  RowReady ready, {
  required int left,
  required int toward,
  required bool payment,
  required RowTone tone,
}) {
  final held = left > 0 ? left : 0;
  final amount = min(min(ready.ready, ready.whole), held);
  if (!payment) return (amount: amount, tone: tone);
  if (amount >= ready.whole) return (amount: amount, tone: RowTone.enough);
  final drawn = ready.unpaid == null && held < toward;
  return (
    amount: amount,
    tone: tone == RowTone.enough && drawn ? RowTone.plain : tone,
  );
}

/// What a gold row asks for: the rest of its part, or what it's overspent
/// when that is more, so assigning it really puts the row right (#856).
int restOf({required int part, required int over}) => max(part, over);

/// What this period was to assign to a row, the second figure in "₮100,000
/// of ₮217,700" (#856). Null with no plan, or one that asks nothing now.
int? askedOf(Budget budget, int id) {
  final p = budget.lines[id]?.plan;
  return p == null || p.waiting || p.ended || p.planned <= 0 ? null : p.planned;
}

/// How much of a category's money to spend is still there (#856; owner,
/// 2026-12-25): all of it (green, "Green means go"), some of it (gold), or
/// none, spent to zero or past it (coral). [ahead] is below zero, but this
/// month's money still covers it (#468), so it is no shortfall.
enum LeftTone { all, some, none, ahead }

/// The bar on an As needed row: its [tone], and the [share] of what it had
/// that is left, 0 to 1. [had] is what it had this period to spend
/// (`EnvelopeLine.had`). Null with nothing to picture: nothing in it, and
/// nothing [asked] of it either.
({LeftTone tone, double share})? leftBarOf({
  required int left,
  required int had,
  required bool asked,
  required bool ahead,
}) {
  if (left == 0 && had == 0 && !asked) return null;
  if (left < 0 && ahead) return (tone: LeftTone.ahead, share: 0);
  if (left <= 0) return (tone: LeftTone.none, share: 0);
  // A refund can leave more than it had.
  if (left >= had) return (tone: LeftTone.all, share: 1);
  return (tone: LeftTone.some, share: left / had);
}
