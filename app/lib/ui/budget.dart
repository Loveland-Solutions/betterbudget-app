part of 'ledger_screen.dart';

// The Budget section: envelopes, each spending category reading Assigned ·
// Spent · Left for the period on screen, under the money not assigned yet
// (ADR 0004 rule 26), with its plan under its name (rule 27). Also the one
// place categories are added, edited, archived and deleted (rule 22):
// double-click a row, or Edit in its menu, opens everything about it under
// the row (rule 29).

/// What Edit saves for a category: everything it has, changed or not.
typedef _CategoryEdit = ({
  String name,
  Currency currency,
  // The account it's paid from (#180); null only with none in its currency.
  int? paidFrom,
  CategoryPlan? plan,
  // Counts in Savings' month of expenses ([inMonthOfExpenses]).
  bool inMonth,
  // Shown on Savings as a goal ([isGoal]): an amount by a date.
  bool goal,
  // Picked as a Fund with no amount set ([BudgetKeys.fund], #429).
  bool fund,
  // How important it is, for when money is short ([importanceOf], #901).
  Importance importance,
  // Its group on the Budget page and its note (#100): null for none.
  String? group,
  String? note,
});

class _BudgetPage extends StatefulWidget {
  const _BudgetPage({
    super.key,
    required this.data,
    required this.today,
    required this.onSave,
    required this.onArchive,
    required this.onDelete,
    required this.onEmoji,
    required this.onPay,
    required this.onDeletePay,
    required this.onAskAgain,
    required this.onAdd,
    required this.nameNote,
    required this.onUnarchive,
    required this.onShowRows,
    required this.onShowAllRows,
    required this.onShowPeriodRows,
    required this.onSetAmount,
    required this.onGoalMoved,
    required this.onKeysBack,
    required this.onStartLater,
    required this.onKeepStart,
    required this.onAssignPlanned,
    required this.onClearAssigned,
    required this.onSkipBill,
    required this.onBringBackBill,
    required this.onEditOpens,
    required this.keep,
    required this.onTakeBack,
    required this.onAddPaying,
    required this.onEmergency,
    required this.onNetAccount,
    required this.onWalkPass,
  });

  /// The walkthrough's Add the bill that pays a credit card or loan: the
  /// category made, and the account's payments come out of it, one undo.
  final Future<_Added> Function(AccountInfo loan, _CategoryEdit e) onAddPaying;

  /// The walkthrough's That's all or Not now: the setting it writes, and
  /// what undo calls it.
  final void Function(String key, String label) onWalkPass;
  final void Function(AccountInfo, AccountInfo) onNetAccount;

  /// The first step's money for emergencies: how much more goes in the
  /// Safety net.
  final Future<void> Function(Walk walk, BudgetSpan period, int amount)
  onEmergency;

  /// "Fix over-allocation", after its window: how much goes back from
  /// each category in the period.
  final void Function(BudgetSpan, Map<AccountInfo, int>) onTakeBack;

  /// What's typed in an open Edit, kept by the screen: leaving the page
  /// and coming back finds Edit open as it was (#163).
  final _EditKeep keep;

  /// A category's Edit opened: the popup in the page's corner would lie
  /// over its Cancel and Save, so it goes (⌘Z still undoes what it said).
  final VoidCallback onEditOpens;

  /// Edit was saved: the category as it should be now.
  final void Function(AccountInfo, _CategoryEdit) onSave;
  final ValueChanged<AccountInfo> onArchive;
  final ValueChanged<AccountInfo> onDelete;

  /// An emoji was picked before a category's name, or taken off (null):
  /// the category is renamed (#486).
  final void Function(AccountInfo c, String? emoji) onEmoji;

  /// Skip this bill, on a category's line: the bill's date and what the
  /// category has left (#357).
  final Future<void> Function(AccountInfo category, DateTime due, int left)
  onSkipBill;

  /// Bring it back, on a line that says there's no bill on a date.
  final Future<void> Function(AccountInfo category, DateTime date)
  onBringBackBill;

  /// Income tab: a pay's Edit, or Add pay (null).
  final ValueChanged<PaySchedule?> onPay;

  /// Income tab: a pay's right-click Delete, its form's stop (#339).
  final ValueChanged<PaySchedule> onDeletePay;

  /// Income tab: "Ask me again" after "I don't have regular pay".
  final VoidCallback onAskAgain;

  /// "Assign what's planned": each category's new Assigned for the period.
  final void Function(BudgetSpan, Map<AccountInfo, int>, Map<PaydayShare, int>)
  onAssignPlanned;

  /// "Clear October's Assigned", after its window: these categories'
  /// amounts in the period go back to Not assigned (#100). [done] is what
  /// the popup and undo say.
  final void Function(_ClearWrites, Map<String, String>, String done)
  onClearAssigned;

  /// The first-period offer: start the budget in the next period instead.
  final void Function(BudgetSpan period, BudgetSpan next) onStartLater;
  final VoidCallback onKeepStart;

  final LedgerData data;
  final DateTime today;

  /// Typing ended: ⌘Z and the other keys go back to the screen.
  final VoidCallback onKeysBack;

  /// Spent was clicked: the category's rows in that period, in All accounts.
  final void Function(AccountInfo, BudgetSpan) onShowRows;

  /// The usage in Edit was picked: every row, all time.
  final ValueChanged<AccountInfo> onShowAllRows;

  /// The totals row's Spent was clicked: every row in the period (#273).
  final ValueChanged<BudgetSpan> onShowPeriodRows;

  /// Add in the New category window: the category made with everything
  /// set in it, or the one already called that opened in Edit.
  final Future<_Added> Function(_CategoryEdit) onAdd;

  /// What the window says under a name that's taken.
  final ({String text, bool blocks})? Function(String name) nameNote;
  final ValueChanged<AccountInfo> onUnarchive;

  /// A Put in amount was typed for the period starting on the date.
  final void Function(AccountInfo, BudgetSpan, int) onSetAmount;

  /// "I'm done spending on Christmas this year" (#425): counts what's left
  /// from a repeating goal's date gone by toward its next date, with a
  /// toast and undo ([ReadyKeys.goalMoved]).
  final void Function(String key, String value, String label) onGoalMoved;

  @override
  State<_BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<_BudgetPage> {
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    // Back on the page with an Edit left open: it opens again.
    final id = widget.keep.draft?.id;
    if (id != null && widget.data.categories.any((c) => c.id == id)) {
      _open = id;
    }
  }

  /// Each row's ⋯, by category: an Edit that closes gives focus back to
  /// its row's, not to the top of the window (#163).
  final _dots = <int, FocusNode>{};

  /// The Spending list's, which the section names over its rows follow.
  final _listScroll = ScrollController();
  FocusNode _dotsOf(int id) =>
      _dots.putIfAbsent(id, () => FocusNode(debugLabel: 'category-menu'));

  @override
  void dispose() {
    for (final f in _dots.values) {
      f.dispose();
    }
    _listScroll.dispose();
    super.dispose();
  }

  /// Spending (the categories) or Income (the pay, and what came in):
  /// the owner's call, 2026-10-05, from Cynthia's notes.
  _BudgetTab _tab = _BudgetTab.spending;

  /// The period on screen; null for the one today is in.
  BudgetSpan? _period;

  /// The category whose Assigned is being typed.
  int? _editing;
  PaydayShare? _editingAhead;

  /// The category open in Edit under its row.
  int? _open;

  /// Edit was opened from the plan's note: the cursor starts in its amount.
  bool _openAtPlan = false;

  BudgetSpan get _current =>
      budgetPeriod(widget.today, widget.data.periodSchedule);

  /// Opens [id]'s Edit under its row, in the period today is in: asked for
  /// from the popup that says a phone made the category.
  void openEdit(int id) => setState(() {
    _tab = _BudgetTab.spending;
    _period = null;
    _editing = null;
    _openAtPlan = false;
    _open = id;
  });

  /// ⌘N: the add box for a category, or Add pay on the Income tab.
  void addNew() {
    if (_tab == _BudgetTab.income) {
      widget.onPay(null);
      return;
    }
    // Over an open Edit, which keeps what was typed in it (#163).
    setState(() => _editing = null);
    _newCategory();
  }

  /// The New category window (owner, 2026-10-22, #237): everything a new
  /// category can have, set before it's made, and Add another for the
  /// next. Made, its row is in the list behind; nothing opens under it.
  /// [type] is the card it opens on; [paying] a credit card or loan whose
  /// payments come out of what's made (#475).
  void _newCategory({CategoryType? type, AccountInfo? paying}) {
    final data = widget.data;
    final currencies = [
      for (final c in Currency.values)
        if (data.openAccounts.any((a) => a.currency == c)) c,
    ];
    final budget = Budget.currencyOf(data);
    showDialog<void>(
      context: context,
      builder: (_) => _NewCategoryWindow(
        data: () => widget.data,
        period: _period ?? _current,
        today: widget.today,
        currencies: currencies,
        // In a currency there's an account in: the budget's own, unless
        // its accounts are gone (owner, 2026-10-07: a new category came
        // out in dollars with only a tugrik account left).
        currency: currencies.isEmpty || currencies.contains(budget)
            ? budget
            : currencies.first,
        nameNote: widget.nameNote,
        startType: type,
        offerAnother: paying == null,
        onAdd: paying == null
            ? widget.onAdd
            : (e) => widget.onAddPaying(paying, e),
      ),
    );
  }

  /// Esc reached the screen with Edit open (the click before it was
  /// outside the panel): it closes, as from inside. False with none open.
  bool closeEdit() {
    if (_open == null) return false;
    setState(() => _open = null);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final data = widget.data;
    final by = data.periodSchedule;
    // Edit closed, or another opened: what was typed in it goes.
    if (widget.keep.draft?.id != _open) widget.keep.clear();
    // Switching between months and pay periods in Settings starts over at
    // today's period.
    var period = _period ?? _current;
    // So does a period that no longer is one (the pay schedule changed):
    // amounts typed there would land between periods.
    if (period.label != _current.label ||
        budgetPeriod(period.start, by).start != period.start) {
      period = _current;
    }
    final isCurrent =
        !widget.today.isBefore(period.start) &&
        !widget.today.isAfter(period.end);
    final budget = Budget.of(
      data,
      start: period.start,
      end: period.end,
      today: widget.today,
    );
    // "Not categorized" holds no money: its rows count in the top line.
    // The safety net is money kept, not spent: last, under "Saved" (owner,
    // 2026-10-09: "we should probably create some type of visual
    // separation").
    final saved = fundCategoryIds(data, savingsCurrency(data));
    final listed = data.categories
        .where((c) => !c.isIncome && !isUncategorized(c))
        .toList();
    // In sections by type (owner, 2026-11-15, #469): As needed (money spent
    // each month and money built up, one section as they are one card),
    // Recurring payments, Savings goals; the safety net last, under Saved
    // (#274).
    CategoryType typeIn(AccountInfo c) => typeOf(data, c.id);
    bool isBill(AccountInfo c) {
      final type = typeIn(c);
      return type == CategoryType.bill || type == CategoryType.goal;
    }

    String typeName(CategoryType type) => switch (type) {
      CategoryType.dayToDay || CategoryType.fund => t.planTypeDay,
      CategoryType.bill => t.phoneBills,
      CategoryType.goal => t.goalsTitle,
    };

    // As needed: the ones in no group first, then each group the person
    // made under its name (#100), A to Z; inside each, by name.
    final everyday = listed
        .where((c) => !saved.contains(c.id) && isAsNeeded(typeIn(c)))
        .toList();
    // "Food" and "food" (two computers) are one heading, as first spelt.
    String? groupOf(AccountInfo c) => c.budgetGroup?.toLowerCase();
    final groups = <String, String>{
      for (final g in [for (final c in everyday.reversed) ?c.budgetGroup])
        g.toLowerCase(): g,
    };
    final groupKeys = groups.keys.toList()..sort();
    // Bills and goals (#466): one behind first, then by the day this
    // period saves for, soonest first; paid, reached or ended last, as
    // there's nothing more to do for them (budget review). Then by name.
    List<AccountInfo> byDue(CategoryType type) {
      final xs = listed
          .where((c) => !saved.contains(c.id) && typeIn(c) == type)
          .toList();
      int rank(AccountInfo c) {
        final line = budget.lines[c.id];
        final p = line?.plan;
        if (line == null || p == null) return 2;
        if (line.short > 0) return 0;
        if (line.paidOn != null || p.done || p.ended) return 2;
        return 1;
      }

      DateTime? dueOf(AccountInfo c) => budget.lines[c.id]?.plan?.due;
      return xs..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        if (r != 0) return r;
        final (da, db) = (dueOf(a), dueOf(b));
        if (da != null && db != null && da != db) return da.compareTo(db);
        if ((da == null) != (db == null)) return da == null ? 1 : -1;
        return compareNames(a.name, b.name);
      });
    }

    // Recurring payments (owner, 2026-12-02, sketch A): grouped by how often
    // they come, every month first; inside a group by the day of the month,
    // or the date this period waits on, so a row keeps its place all month
    // and nothing moves while money is assigned down the list (the
    // committee). Its state is said in its spot: paid, Late, Skipped.
    CategoryPlan? planOf(AccountInfo c) => budget.lines[c.id]?.plan?.plan;
    List<AccountInfo> byRepeat() {
      final xs = listed
          .where((c) => !saved.contains(c.id) && typeIn(c) == CategoryType.bill)
          .toList();
      return xs..sort((a, b) {
        final (pa, pb) = (planOf(a), planOf(b));
        // One with no plan to group by goes first, before any heading
        // (code review).
        if (pa == null || pb == null) {
          if ((pa == null) != (pb == null)) return pa == null ? -1 : 1;
          return compareNames(a.name, b.name);
        }
        final g = compareRepeat(repeatOf(pa), repeatOf(pb));
        if (g != 0) return g;
        final at = repeatPlace(
          pa,
          due: budget.lines[a.id]?.plan?.due,
        ).compareTo(repeatPlace(pb, due: budget.lines[b.id]?.plan?.due));
        if (at != 0) return at;
        return compareNames(a.name, b.name);
      });
    }

    final sections = [
      (
        CategoryType.dayToDay,
        [
          ...everyday.where((c) => c.budgetGroup == null),
          for (final g in groupKeys) ...everyday.where((c) => groupOf(c) == g),
        ],
      ),
      (CategoryType.bill, byRepeat()),
      (CategoryType.goal, byDue(CategoryType.goal)),
    ];
    final spending = [
      for (final (_, xs) in sections) ...xs,
      ...listed.where((c) => saved.contains(c.id)),
    ];
    final shares = paydayShares(
      data,
      period,
      sections.first.$2,
      today: widget.today,
    );
    // Where each group's heading goes.
    final groupAt = {
      for (final g in groupKeys)
        spending.indexWhere((c) => everyday.contains(c) && groupOf(c) == g):
            groups[g]!,
    };
    // A heading over each how-often group, only with two or more: one
    // alone would say nothing the section's name doesn't.
    final bills = sections.firstWhere((s) => s.$1 == CategoryType.bill).$2;
    final repeatAt = <int, String>{};
    {
      final keys = [
        for (final c in bills)
          if (planOf(c) case final p?) repeatOf(p) else null,
      ];
      if (keys.nonNulls.toSet().length > 1) {
        RepeatKey? last;
        for (final (i, c) in bills.indexed) {
          final k = keys[i];
          if (k == null || k == last) continue;
          last = k;
          repeatAt[spending.indexOf(c)] = repeatGroupLabel(t, data, k);
        }
      }
    }
    // What this period's recurring payments still ask to be assigned,
    // beside their heading (owner's pick, sketch A with the total).
    var stillToSetAside = 0, laterTotal = 0;
    // Name the destination month only when the entire amount is for it.
    // Fill categories funds earlier bills before the later portion.
    final fundingMonths = <DateTime>{};
    if (!period.end.isBefore(dateOnly(widget.today))) {
      for (final c in bills) {
        if (c.currency != budget.currency) continue;
        // One already paid: what it still asks covers money gone, which
        // Not assigned has already counted (budget review), so it isn't
        // money still to set aside before the next paycheck.
        final line = budget.lines[c.id];
        if (line == null || line.paidOn != null || line.toAssign <= 0) continue;
        final need = line.plan!.billsLeft && line.nextAssigned > 0
            ? min(line.toAssign, line.laterNeed)
            : line.toAssign;
        if (need == 0) continue;
        stillToSetAside += need;
        laterTotal += min(need, line.laterNeed);
        final plan = line.plan!;
        if (need > line.laterNeed) fundingMonths.add(period.start);
        if (line.laterNeed > 0) {
          final dates = plan.bills.isEmpty
              ? [if (plan.due != null) plan.due!]
              : plan.bills.where((b) => b.amount > 0).map((b) => b.date);
          for (final date in dates) {
            if (date.isAfter(period.end)) {
              fundingMonths.add(DateTime(date.year, date.month));
            }
          }
        }
      }
    }
    final firstSaved = spending.indexWhere((c) => saved.contains(c.id));
    // Where each section's heading goes: only with two sections or more
    // (Saved one of them), as one alone would be a label that says
    // nothing (budget review).
    final filled = sections.where((s) => s.$2.isNotEmpty).toList();
    // Saved alone keeps its name, which says what the Safety net is.
    final headed =
        filled.length + (firstSaved < 0 ? 0 : 1) > 1 ||
        (filled.isEmpty && firstSaved >= 0);
    final sectionAt = {
      if (headed)
        for (final (type, xs) in filled) spending.indexOf(xs.first): type,
    };
    final income = data.income;
    final archived = data.archivedCategories;
    final began = budget.began;

    String money(int v, [Currency? c]) =>
        formatMoney(v, currency: c ?? budget.currency);
    // A plan's amounts, as its note says them: cents only when there are
    // some.
    String planMoney(int v, Currency c) => formatShort(v, currency: c);
    // Tugrik and dollar accounts both: a category says which it's in.
    final currencies = [
      for (final c in Currency.values)
        if (data.openAccounts.any((a) => a.currency == c)) c,
    ];

    void edit(int? id) {
      setState(() {
        _editingAhead = null;
        _editing = id;
      });
      if (id == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onKeysBack();
        });
      }
    }

    /// Tab goes on to the next row's Assigned, Shift+Tab back to the one
    /// before (#163).
    void editNext(AccountInfo c, int by) {
      final i = spending.indexWhere((x) => x.id == c.id) + by;
      edit(i >= 0 && i < spending.length ? spending[i].id : null);
    }

    // Over the amounts on the right. They stand still at the top of the
    // list while it scrolls, on the line of whichever section's name is
    // there (#856).
    final assignedHead = t.planAssigned;
    // What the amounts after the names are: there to spend, set aside for a payment, or saved.
    String leftHead(CategoryType? type) => switch (type) {
      CategoryType.bill => t.budgetSetAsideSoFar,
      CategoryType.goal || null => t.budgetSavedSoFar,
      _ => t.budgetAvailable,
    };

    // The tabs, folder-style (owner, 2026-11-14, #435): the one you're on is
    // the panel's own color and joins it; the other sits lowered behind its
    // edge. A blue dot on Income says pay wants attention (not set up, or an
    // estimate to update).
    Widget tabStrip() => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PageTab(
          key: const ValueKey('budget-tab-spending'),
          label: t.planSpending,
          hue: Mid.blue,
          active: _tab == _BudgetTab.spending,
          onTap: () => setState(() => _tab = _BudgetTab.spending),
        ),
        _PageTab(
          key: const ValueKey('budget-tab-income'),
          label: t.planIncomeTab,
          hue: Mid.green,
          active: _tab == _BudgetTab.income,
          dot: _payNote(t, data).nudge,
          // The Spending list stays mounted under Income, so an Edit
          // open there keeps what was typed (code review, 2026-10-05).
          onTap: () => setState(() => _tab = _BudgetTab.income),
        ),
      ],
    );

    // This period's pay, by currency: what the schedules expect in it,
    // and what has come.
    final pay = periodPay(
      data,
      start: period.start,
      end: period.end,
      today: widget.today,
    );
    final expectedPay = pay.expected, fromPay = pay.came;
    final payToCome = pay.toCome;

    void open(int? id, {bool atPlan = false}) {
      final was = _open;
      setState(() {
        _open = id;
        _openAtPlan = atPlan;
        if (id != null) {
          _editing = null;
        }
      });
      if (id != null) widget.onEditOpens();
      if (id == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          // Back on the row it was opened from, when it's still there.
          final dots = _dots[was];
          if (dots != null && dots.context != null) {
            dots.requestFocus();
          } else {
            widget.onKeysBack();
          }
        });
      }
    }

    final grow = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    // Spent ahead (owner, 2026-11-16, #468): not red, and counted with
    // Assigned on the top card ([spentAhead]).
    final aheadBy = spentAhead(
      data,
      budget,
      periodEnd: period.end,
      today: widget.today,
    );
    int? aheadOf(AccountInfo c) => aheadBy[c.id];

    // A finished period only shows what happened (owner, 2026-11-15,
    // #468): no Assign on a row, no Assign what's planned. Typing an
    // amount still works.
    final finished = period.end.isBefore(dateOnly(widget.today));
    // More given out or spent than there is: what the rows say is Left
    // isn't all there (owner, 2026-12-24: "the absolute worst" a budget can
    // do is make them think they have more money than they do). The top says
    // so in red; what's Available and its bar keep their colors (owner,
    // 2026-12-25).
    final shortIn = {
      for (final p in budget.pools)
        if (p.notAssigned < 0) p.currency,
    };
    bool isShort(Currency c) => shortIn.contains(c);
    // Count actual due dates. A monthly plan can include a second bill
    // for next payday, or several installments within this month.
    final coverage = <bool>[];
    if (shortIn.isEmpty &&
        period.label != payPeriodLabel &&
        !period.end.isBefore(dateOnly(widget.today))) {
      for (final c in bills) {
        final line = budget.lines[c.id];
        final plan = line?.plan;
        if (line == null || plan == null || plan.plan.amount <= 0) continue;
        final ready = shared.readyOf(data, budget, c.id);
        var held =
            ready == null || (ready.unpaid?.isBefore(period.start) ?? false)
            ? 0
            : ready.ready;
        for (final paid in line.billPaymentsDue.values) {
          coverage.add(paid || held >= plan.plan.amount);
          if (!paid) held -= plan.plan.amount;
        }
      }
    }
    final funding = shortIn.isEmpty
        ? paydayProgress(
            data,
            budget,
            period,
            sections.first.$2,
            shares,
            today: widget.today,
          )
        : null;
    // With two months visible, name the gap where it can be edited.
    final aheadGaps = <int, int>{};
    for (final share in shares) {
      final id = share.category.id;
      aheadGaps[id] =
          (aheadGaps[id] ?? 0) + max(0, share.target - share.assigned);
    }
    final goals = <bool>[];
    if (shortIn.isEmpty && !finished) {
      for (final c in sections.last.$2) {
        final line = budget.lines[c.id];
        final p = line?.plan;
        if (line == null ||
            p == null ||
            p.waiting ||
            p.ended ||
            p.finished ||
            (p.planned <= 0 && !p.done && p.toward <= 0)) {
          continue;
        }
        goals.add(
          line.left >= 0 &&
              line.toAssign == 0 &&
              (!p.pastDate || p.toward >= p.plan.amount),
        );
      }
    }
    Widget? progress(CategoryType? type) {
      final items = switch (type) {
        CategoryType.dayToDay =>
          funding?.gaps.values.map((gap) => gap == 0).toList(),
        CategoryType.goal => goals,
        CategoryType.bill => coverage,
        _ => null,
      };
      if (items == null || items.isEmpty) return null;
      final total = items.length;
      final count = items.where((v) => v).length;
      final done = count == total;
      final month = monthName(t, period.start.month);
      final label = switch (type) {
        CategoryType.dayToDay =>
          done
              ? total == 1
                    ? t.budgetFundedOne
                    : t.budgetFundedAll(total)
              : total == 1
              ? t.budgetFundingOne(
                  monthName(t, funding!.through.month),
                  funding.through.day,
                )
              : t.budgetFundedThrough(
                  count,
                  total,
                  monthName(t, funding!.through.month),
                  funding.through.day,
                ),
        CategoryType.goal =>
          total == 1
              ? done
                    ? t.budgetGoalCurrent
                    : t.budgetGoalBehind
              : done
              ? t.budgetGoalsOnTrack
              : t.budgetGoalCount(count, total),
        _ =>
          total == 1
              ? done
                    ? t.budgetOneCovered(month)
                    : t.budgetOneNeeded(month)
              : done
              ? t.budgetBillsCovered(month, total)
              : t.budgetBillsProgress(month, count, total),
      };
      final meter = _SectionProgress(
        name: type == CategoryType.bill ? 'bills' : type!.name,
        label: label,
        coverage: items,
      );
      if (type != CategoryType.dayToDay || funding == null || done) {
        return meter;
      }
      return Tooltip(
        key: const ValueKey('funding-gaps'),
        message: [
          for (final entry in funding.gaps.entries)
            if (entry.value > 0)
              t.budgetCategoryGap(
                entry.key.name,
                formatGlance(
                  entry.value,
                  up: true,
                  currency: entry.key.currency,
                ),
              ),
        ].join('\n'),
        child: meter,
      );
    }

    // The first steps after setup (#475): in the Savings band's spot, in
    // the period today is in, until they're done.
    final walking = isCurrent ? walkOf(data, budget, widget.today) : null;
    final walk =
        walking?.step == WalkStep.assign && budget.pools.any((p) => p.later > 0)
        ? null
        : walking;
    // What the budget is once a row's Assign is clicked, by currency.
    final once = <Currency, OnceAssigned>{};
    AssignRoom roomOf(AccountInfo c) => assignRoomOf(
      once.putIfAbsent(
        c.currency,
        () =>
            onceAssigned(data, budget, period, c.currency, today: widget.today),
      ),
      period,
      c.id,
      today: widget.today,
      byAccount: true,
    );
    Widget row(AccountInfo c, {required bool striped}) {
      final line = budget.lines[c.id];
      final planLine = line?.plan;
      final toAssign = finished ? 0 : line?.toAssign ?? 0;
      final currency = c.currency;
      final usage = data.categoryUsage[c.id];
      final pool = budget.pools.where((p) => p.currency == currency);
      // A payment or goal being saved for now (#764): how much of the
      // whole of it is ready. Not one paid or skipped this period, ended,
      // or not begun: those say what they did. A payment's is never more
      // than its Left: money spent from the category isn't there for it
      // (the two reviews). A goal's is what was set aside, since buying
      // early isn't falling behind (owner, 2026-11-13).
      _Ready? readyOf(AccountInfo x) => shared.readyOf(data, budget, x.id);

      // A bill's row is one line (#365): its amount, one word when
      // something is up, and Assign while this period's part isn't in.
      // Skipped comes first, then paid, late, its account put away. Short
      // is said by its amounts, in gold (#856).
      final paidAccount = data.accounts[data.paidFrom[c.id]];
      final paidGone =
          paidAccount != null && (paidAccount.archived || paidAccount.deleted);
      final said = line == null || planLine == null
          ? null
          : planNote(
              t,
              line,
              period,
              widget.today,
              currency,
              payName: ownPayName(t, data, planLine.plan),
              own: data.payScheduleById(planLine.plan.payScheduleId),
              // Only seen by its own period (a set amount's month or
              // pay; a dated plan divides over the view's): by another,
              // Assigned is that period's.
              besideAssigned:
                  planLine.plan.kind != PlanKind.each ||
                  planLine.plan.payScheduleId == data.periodSchedule?.id,
              onRow: true,
            );
      // Nothing left to say once Assigned says it (#467): no line.
      final note =
          said != null &&
              said.text.isEmpty &&
              said.state == null &&
              toAssign == 0
          ? null
          : said;
      final billOne = isBill(c) && note != null;
      final String? billState = !billOne
          ? null
          : planLine!.noBills.isNotEmpty
          ? t.planBillSkipped
          : line!.paidOn != null
          ? t.planPaidOn(sayDate(t, line.paidOn!))
          : planLine.late
          ? t.planBillLate
          : null;
      // The bills of this period that can be skipped or brought back,
      // each a switch in Edit (#365): the one due here, and the skipped.
      final due = planLine?.due;
      final skippable =
          planLine != null &&
          due != null &&
          planLine.plan.kind == PlanKind.byDate &&
          planLine.plan.repeats &&
          planLine.dueHere &&
          !planLine.ended &&
          !planLine.waiting &&
          line?.paidOn == null &&
          (!period.end.isBefore(widget.today) ||
              data.txns.any(
                (x) => x.scheduled && x.planCategoryId == c.id && x.date == due,
              ));
      final switches = <({DateTime date, bool skipped})>[
        if (skippable) (date: due, skipped: false),
        for (final d in planLine?.noBills ?? const <DateTime>[])
          (date: d, skipped: true),
      ]..sort((a, b) => a.date.compareTo(b.date));
      // How much of this row's payment is ready, as a bar and in words.
      final readyNow = billOne ? readyOf(c) : null;
      final saving = readyNow != null;
      final whole = readyNow?.whole ?? 0;
      final toward = min(readyNow?.ready ?? 0, whole);
      // The payment the row stands on, when it isn't this period's: one
      // before it, not paid yet.
      final owed = readyNow?.unpaid;
      // Its date has gone by and no payment is in: no tick beside a date
      // that's past, which would read as done (budget app review).
      final stoodOn =
          owed ?? (planLine?.dueHere ?? false ? planLine!.due : null);
      final notPaid =
          saving &&
          typeIn(c) == CategoryType.bill &&
          stoodOn != null &&
          stoodOn.isBefore(dateOnly(widget.today));
      // What its figures say about its plan, and what this period was to
      // assign (#856).
      final tone = shared.toneOf(data, budget, c.id, finished: finished);
      final asked = shared.askedOf(budget, c.id);
      final heldNow = readyNow == null
          ? null
          : shared.asideOf(
              readyNow,
              left: line!.left,
              toward: planLine!.toward,
              payment: typeIn(c) == CategoryType.bill,
              tone: tone,
            );
      // A repeating goal after a date (#425, sketch A): what's left from
      // the date gone by, kept apart from what's saved for the next one,
      // said on a line under the row with the button that moves it.
      // What the forecast still expects spent of that date (#819): the
      // line and its button stay for it once nothing of it is left here.
      final still = typeIn(c) == CategoryType.goal && planLine != null
          ? goalStillExpected(widget.data, c.id, today: widget.today)
          : null;
      final goneBy = planLine?.goalLeftOf ?? still?.date;
      final nextDue = planLine?.due;
      final pair =
          goneBy == null ||
              nextDue == null ||
              !((planLine?.goalShown ?? false) || still != null)
          ? null
          : goalPair(t, planLine!.plan, goneBy, nextDue, widget.today);
      final goalName = splitEmoji(c.name).rest.trim();
      final stillAccount =
          widget.data.accounts[widget.data.paidFrom[c.id]]?.name ?? '';
      final stillWords = still == null || pair == null
          ? null
          : t.goalStillExpected(
              pair.form,
              stillAccount,
              formatShort(still.amount, currency: currency),
              goalName,
              pair.last,
            );
      final room = tone == shared.RowTone.short ? roomOf(c) : null;
      final accountFunding = pool.isEmpty ? null : budget.byAccount(pool.first);
      // A surplus in a second bank can make the currency total look
      // sufficient. Name the bank that actually limits this suggestion.
      String? accountLimit() {
        if (room == null || accountFunding == null) return null;
        if (!accountFunding.complete) return t.budgetAccountIncomplete;
        final bank = data.accounts[accountFunding.sourceOf(c.id)];
        if (bank == null) return t.budgetAccountIncomplete;
        if (accountFunding.leftIn(bank.id)! >= pool.first.notAssigned ||
            room.of == RoomIs.covers) {
          return null;
        }
        return room.most <= 0
            ? t.budgetBankEmpty(bank.name)
            : t.budgetBankLimit(
                bank.name,
                formatGlance(room.most, currency: currency),
              );
      }

      // Separate the completed and upcoming assignments when
      // the period's spending belongs to one completed installment and
      // exactly one later installment remains. Carry-in pays the first one
      // before any of this period's assignment.
      final paid =
          isBill(c) &&
              line != null &&
              planLine != null &&
              planLine.billsLeft &&
              planLine.bills.length == 2 &&
              planLine.unpaidHere.length == 1 &&
              planLine.unpaidHere.single == planLine.bills.last.date &&
              planLine.noBills.isEmpty &&
              owed == null &&
              line.spent > 0 &&
              (line.nextAssigned > 0 ||
                  line.assigned >= line.spent - max(0, line.fromBefore)) &&
              line.assigned >= 0 &&
              line.counted == line.spent
          ? (
              date: planLine.bills.first.date,
              assigned: min(
                line.assigned,
                max<int>(0, line.spent - max(0, line.fromBefore)),
              ),
            )
          : null;
      final paidAssigned = paid?.assigned ?? 0;
      final separate = paid != null && line!.nextBill != null;
      final reserved = line?.nextAssigned ?? 0;
      final openBills =
          line?.billPaymentsDue.values.where((paid) => !paid).length ?? 0;
      final singleBill =
          typeIn(c) == CategoryType.bill &&
          coverage.isNotEmpty &&
          openBills == 1 &&
          stoodOn != null &&
          !stoodOn.isBefore(dateOnly(widget.today)) &&
          line?.billPaymentsDue[stoodOn] == false &&
          whole > 0;
      final row = _CategoryRow(
        paydayGap: switch (funding?.gaps[c]) {
          final gap? => gap - (aheadGaps[c.id] ?? 0),
          null => null,
        },
        splitFunding: aheadGaps.containsKey(c.id),
        readyThisMonth: singleBill && toward >= whole,
        missingThisMonth: singleBill && planLine!.later > 0 && toward < whole
            ? whole - toward
            : null,
        key: ValueKey('category-${c.id}'),
        category: c,
        menuFocus: _dotsOf(c.id),
        striped: striped,
        saved: saved.contains(c.id),
        tone: separate && reserved + line.carriedBill >= whole
            ? shared.RowTone.enough
            : tone,
        paidAssigned: paid?.assigned,
        asked: paid == null ? asked : null,
        shortBy: separate
            ? max(0, whole - reserved - line.carriedBill)
            : tone == shared.RowTone.short
            ? shared.restOf(
                part: toAssign,
                over: aheadOf(c) == null
                    ? -line!.left - (planLine?.overrun ?? 0)
                    : 0,
              )
            : 0,
        room: room,
        accountLimit: accountLimit(),
        // Overspent, with nothing left to assign (owner, 2026-12-26).
        cover:
            separate ||
                room == null ||
                room.of != RoomIs.covers ||
                room.most <= 0
            ? null
            : (
                overspent: -line!.left - (planLine?.overrun ?? 0),
                left: pool.firstOrNull?.notAssigned ?? 0,
              ),
        // A payment keeps its whole amount beside what's set aside: it has
        // to be paid in full. A goal says only what is saved (owner,
        // 2026-12-25: "You're showing the entire goal here. I'm not sure
        // that's useful").
        aside: !saving
            ? null
            : (
                amount: paid != null
                    ? min(whole, heldNow!.amount + reserved)
                    : heldNow!.amount,
                tone: paid != null && heldNow.amount + reserved >= whole
                    ? shared.RowTone.enough
                    : heldNow.tone,
                whole: typeIn(c) == CategoryType.bill ? whole : null,
              ),
        rollover:
            line != null &&
                line.fromBefore > 0 &&
                typeIn(c) == CategoryType.dayToDay &&
                period.label != payPeriodLabel
            ? (line.left >= line.fromBefore
                  ? t.budgetIncludesMonth
                  : t.budgetRolledMonth)(
                formatGlance(line.fromBefore, currency: currency),
                monthName(
                  t,
                  DateTime(period.start.year, period.start.month, 0).month,
                ),
              )
            : null,
        carried: switch (line?.fromBefore ?? 0) {
          > 0 && final v => t.budgetCarriedIn(
            formatGlance(v, currency: currency),
            shortDate(period.start),
          ),
          < 0 && final v => t.budgetCarriedShort(
            formatGlance(-v, up: true, currency: currency),
            shortDate(period.start),
          ),
          _ => null,
        },
        planNote: note,
        // A bill that comes again, due in this period and not paid yet,
        // in a period not over, or one still waiting in the ledger from a
        // month that's over (#363): a bill further ahead is skipped from
        // its own period's page.
        billState: owed != null && notPaid
            ? t.planNotPaidYet
            : billState ?? (notPaid ? t.planNotPaidYet : null),
        // The date it waits on, before its name, in the app's MM.DD
        // (the committee: "1st" can't say a yearly date, nor Mongolian).
        dueDay: !isBill(c)
            ? null
            // Skipped: the date skipped, not the next one, which beside
            // "Skipped" would read as the one skipped (the words member).
            : switch (planLine?.noBills.firstOrNull ??
                  owed ??
                  planLine?.due ??
                  planLine?.plan.due) {
                final d? => shortDate(d),
                null => '',
              },
        dueQuiet:
            line?.paidOn != null || (planLine?.noBills.isNotEmpty ?? false),
        open: _open == c.id,
        onOpen: () => open(c.id),
        onClose: () => open(null),
        onPlan: () => open(c.id, atPlan: true),
        onDelete: () => widget.onDelete(c),
        onEmoji: (e) => widget.onEmoji(c, e),
        flags: line == null
            ? const []
            : _lineFlags(
                t,
                data,
                c,
                line,
                paidGone: paidGone,
                onAccounts: () => open(c.id),
                onRows: () => widget.onShowRows(c, period),
                onAllRows: () => widget.onShowAllRows(c),
              ),
        onShowRows: () => widget.onShowRows(c, period),
        line: line,
        short: isShort(currency),
        bill: isBill(c),
        ahead: switch (aheadOf(c)) {
          final a? => t.planSpentAhead(
            money(a, currency),
            monthName(t, budgetPeriod(period.end, null).start.month),
          ),
          null => null,
        },
        currency: currency,
        editing: _editing == c.id,
        onEdit: () => edit(c.id),
        onAssign: (amount, {required int next}) {
          if (separate) {
            if (amount != null && amount != reserved + line.carriedBill) {
              if (line.carriedBill == 0) {
                widget.onSetAmount(c, line.nextBill!, amount);
              } else {
                widget.onAssignPlanned(
                  period,
                  {c: paidAssigned},
                  {
                    (
                      span: line.nextBill!,
                      category: c,
                      target: whole,
                      assigned: reserved,
                    ): amount - reserved,
                  },
                );
              }
            }
          } else if (amount != null &&
              amount + paidAssigned != (line?.assigned ?? 0)) {
            widget.onSetAmount(c, period, amount + paidAssigned);
          }
          next != 0 ? editNext(c, next) : edit(null);
        },
      );
      // Edit opens under the row, which grows like a register row.
      return SmoothHeight(
        key: ValueKey('category-row-${c.id}'),
        duration: grow,
        // The row stays in one place whether Edit is open or not, so it
        // keeps its state and its ⋯'s focus (#163).
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (paid != null)
              _PaidBillRow(
                key: ValueKey('paid-bill-${c.id}'),
                date: shortDate(paid.date),
                name: splitEmoji(c.name).rest,
                assigned: paid.assigned,
                spent: line!.spent,
                currency: currency,
                onShowRows: () => widget.onShowRows(c, period),
              ),
            row,
            if (!finished &&
                !isSafetyNet(c) &&
                accountFunding != null &&
                accountFunding.sourceOf(c.id) == null &&
                accountFunding.eligible.isNotEmpty &&
                paidAccount?.isOwed != true &&
                toAssign > 0 &&
                !accountFunding.unresolved.contains(c.id))
              Align(
                alignment: Alignment.centerLeft,
                child: _ChooseFundingAccount(
                  category: c,
                  funding: accountFunding,
                  choose: widget.onNetAccount,
                ),
              ),
            if (pair != null)
              _GoalLeftLine(
                key: ValueKey('goal-left-${c.id}'),
                categoryId: c.id,
                text: planLine!.goalLeft > 0
                    ? t.goalLeftToSpend(
                        pair.form,
                        formatShort(planLine.goalLeft, currency: currency),
                        goalName,
                        pair.last,
                      )
                    : planLine.overrun > 0 || still == null
                    ? t.goalRanOver(
                        pair.form,
                        goalName,
                        formatShort(planLine.overrun, currency: currency),
                        pair.last,
                        pair.next,
                      )
                    : stillWords!,
                // Ran over, and the forecast expects more: both are said.
                still: planLine.goalLeft <= 0 && planLine.overrun > 0
                    ? stillWords
                    : null,
                was: switch (planLine.wasEach) {
                  final was? when planLine.goalLeft <= 0 =>
                    period.label == payPeriodLabel
                        ? t.goalWasPay(
                            formatShort(planLine.each, currency: currency),
                            formatShort(was, currency: currency),
                          )
                        : t.goalWasMonth(
                            formatShort(planLine.each, currency: currency),
                            formatShort(was, currency: currency),
                          ),
                  _ => null,
                },
                // Said in today's period, where the move is dated.
                button: (planLine.goalLeft > 0 || still != null) && isCurrent
                    ? t.goalDoneSpending(pair.form, goalName, pair.last)
                    : null,
                onDone: () async {
                  final left = planLine.goalLeft;
                  if (left <= 0) {
                    // Nothing of that date is left to move: the forecast
                    // stops expecting the rest (#819).
                    widget.onGoalMoved(
                      ReadyKeys.goalMoved(c.id),
                      goalMovedValue(goneBy!, dateOnly(widget.today), 0),
                      t.goalDoneSpendingUndo(
                        pair.form,
                        stillAccount,
                        formatShort(still?.amount ?? 0, currency: currency),
                        goalName,
                        pair.last,
                      ),
                    );
                    return;
                  }
                  final now = planLine.eachIfMoved ?? planLine.each;
                  String m(int v) => formatShort(v, currency: currency);
                  final go = await showDialog<bool>(
                    context: context,
                    builder: (_) => _GoalMoveWindow(
                      title: t.goalMoveTitle(
                        pair.form,
                        goalName,
                        pair.last,
                        pair.next,
                      ),
                      body: t.goalMoveBody(
                        pair.form,
                        m(left),
                        goalName,
                        pair.last,
                        pair.next,
                        m(toward + left < whole ? toward + left : whole),
                        m(whole),
                      ),
                      needs: now == planLine.each
                          ? null
                          : period.label == payPeriodLabel
                          ? t.goalMoveNeedsPay(
                              pair.form,
                              goalName,
                              pair.next,
                              m(now),
                              m(planLine.each),
                            )
                          : t.goalMoveNeedsMonth(
                              pair.form,
                              goalName,
                              pair.next,
                              m(now),
                              m(planLine.each),
                            ),
                      button: t.goalMoveButton(
                        pair.form,
                        formatShort(left, currency: currency),
                        goalName,
                        pair.next,
                      ),
                    ),
                  );
                  if (go != true) return;
                  widget.onGoalMoved(
                    ReadyKeys.goalMoved(c.id),
                    goalMovedValue(goneBy!, dateOnly(widget.today), left),
                    t.goalLeftMovedUndo(
                      pair.form,
                      formatShort(left, currency: currency),
                      goalName,
                      pair.next,
                    ),
                  );
                },
              ),
            if (_open == c.id)
              _CategoryEditor(
                key: ValueKey('category-editor-${c.id}'),
                keep: widget.keep.of(c, widget.today),
                category: c,
                data: data,
                period: period,
                today: widget.today,
                assigned: line?.assigned ?? 0,
                holds: isCurrent ? line?.left ?? 0 : null,
                currencies: currencies,
                usage: usage == null ? null : _usageText(t, usage),
                atPlan: _openAtPlan,
                bills: switches,
                loan: Budget.loanOfCategory(data, c.id) != null,
                onBills: (skip, back) async {
                  for (final d in skip) {
                    await widget.onSkipBill(c, d, line?.left ?? 0);
                  }
                  for (final d in back) {
                    await widget.onBringBackBill(c, d);
                  }
                },
                onShowAllRows: () => widget.onShowAllRows(c),
                onArchive: () {
                  open(null);
                  widget.onArchive(c);
                },
                onCancel: () => open(null),
                onSave: (e) {
                  open(null);
                  widget.onSave(c, e);
                },
              ),
          ],
        ),
      );
    }

    // A group the person made, inside As needed: small gray capitals, so
    // section, group and row each look different (#482). Right under a
    // section's top it sits closer.
    Widget heading(String text, String key, {required bool first}) => Padding(
      padding: EdgeInsets.fromLTRB(12, first ? 4 : 14, 12, 4),
      child: Text(
        text.toUpperCase(),
        key: ValueKey(key),
        style: onest(11.5, weight: 600, color: Mid.ink3, letterSpacing: 0.5),
      ),
    );

    // Keep the next month separate even while this month is short.
    final laterMonths = fundingMonths
        .where((m) => m.isAfter(period.end))
        .toList();
    final splitStill =
        period.label != payPeriodLabel &&
        laterMonths.length == 1 &&
        laterTotal > 0 &&
        stillToSetAside > laterTotal;
    Widget stillLine() => Text(
      period.label == payPeriodLabel
          ? t.planRecurringToSetAsidePay(
              planMoney(stillToSetAside, budget.currency),
              // The next paycheck's own day, from the pay
              // schedule (a weekend can move it).
              shortDate(nextBudgetPeriod(period, by).start),
            )
          : fundingMonths.length == 1 &&
                fundingMonths.single.isAfter(period.end)
          ? t.planRecurringToSetAsideForMonth(
              planMoney(stillToSetAside, budget.currency),
              monthName(t, fundingMonths.single.month),
            )
          : t.planRecurringToSetAsideMonth(
              planMoney(
                splitStill ? stillToSetAside - laterTotal : stillToSetAside,
                budget.currency,
              ),
              monthName(t, period.start.month),
            ),
      key: const ValueKey('recurring-to-set-aside'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: onest(13.5, color: Mid.ink2, tabular: true),
    );
    // A type's section (#469), named above its rows (owner, 2026-11-16,
    // #489: "wasting it horizontally is a no-no. … Let's move those headers
    // above"; before it, #482's margin on the left). Bold and bigger than a
    // row's name ("Bill and Day-to-Day should look more like headers").
    // Saved, the safety net's (null), is a section too. No line under it
    // saying what Left is there: a subtitle, which the owner sent back the
    // same day (#471). The panel's color behind it, so rows scrolling
    // under it while it stays at the top don't show through.
    Widget sectionName(CategoryType? type) => Container(
      key: ValueKey(
        type == null ? 'budget-saved' : 'budget-section-${type.name}',
      ),
      color: Mid.panel,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: _headHeight,
            child: _HeadLine(
              name: type == null ? t.planSaved : typeName(type),
              left: leftHead(type),
            ),
          ),
          ?progress(type),
        ],
      ),
    );

    // Clear is scoped to a month and currency, independently of the
    // combined total. Keep the safety net and negative moves intact.
    final clearItems = <Widget>[];
    if (_tab == _BudgetTab.spending) {
      final periods = <BudgetSpan>{
        period,
        for (final s in shares) budgetPeriod(s.span.start, null),
        for (final l in budget.lines.values)
          if (l.nextBill != null && (l.nextAssigned > 0 || l.carriedBill > 0))
            budgetPeriod(l.nextBill!.start, null),
      };
      final legacy = _splitEarlierBills(data, budget, period);
      final view = legacy.data;
      final options =
          <
            ({
              BudgetSpan span,
              Currency currency,
              List<AccountInfo> categories,
              int total,
            })
          >[];
      for (final span in periods) {
        final b = span == period && identical(view, data)
            ? budget
            : Budget.of(
                view,
                start: span.start,
                end: span.end,
                today: widget.today,
              );
        for (final c in b.pools.map((p) => p.currency)) {
          final categories = spending
              .where(
                (x) =>
                    x.currency == c &&
                    !saved.contains(x.id) &&
                    (b.lines[x.id]?.assigned ?? 0) > 0,
              )
              .toList();
          if (categories.isEmpty) continue;
          final total = categories.fold<int>(
            0,
            (v, x) => v + b.lines[x.id]!.assigned,
          );
          options.add((
            span: span,
            currency: c,
            categories: categories,
            total: total,
          ));
        }
      }
      final multiple = options.map((o) => o.currency).toSet().length > 1;
      for (final o in options) {
        final span = o.span, c = o.currency;
        final month = span.label == payPeriodLabel
            ? null
            : monthName(t, span.start.month);
        final label = month == null ? t.planClearPay : t.planClearMonth(month);
        final key = span == period
            ? 'clear-assigned'
            : 'clear-assigned-${dateKey(span.start)}';
        clearItems.add(
          _menuItem(
            multiple ? t.budgetClearCurrency(label, c.code) : label,
            c == budget.currency ? key : '$key-${c.code}',
            () async {
              edit(null);
              final keep = [
                for (final other in options)
                  if (other.currency == c && other.span != span)
                    t.budgetMonthKeeps(
                      monthName(t, other.span.start.month),
                      formatShort(other.total, currency: c),
                    ),
              ];
              final closed = <String, String>{};
              if (month != null && span == period) {
                for (final x in o.categories) {
                  final line = budget.lines[x.id]!;
                  final hasReserve =
                      shares.any(
                        (s) => s.category.id == x.id && s.assigned > 0,
                      ) ||
                      line.nextAssigned > 0 ||
                      line.carriedBill > 0;
                  if (!hasReserve) continue;
                  final covered = min(
                    line.assigned - line.carriedBill,
                    max(0, line.counted - max(0, line.fromBefore)),
                  );
                  if (covered > 0) {
                    final k = BudgetKeys.closed(x.id, span.end);
                    closed[k] =
                        '${max(covered, int.tryParse(data.prefs[k] ?? '') ?? 0)}';
                  }
                }
              }
              if (closed.isNotEmpty &&
                  data.prefs[BudgetKeys.began] == null &&
                  budget.began != null) {
                closed[BudgetKeys.began] = dateKey(budget.began!);
              }
              final go = await showDialog<bool>(
                context: context,
                builder: (_) => _ClearAssignedWindow(
                  sums: _clearSums(
                    t,
                    closed.isEmpty ? view : view.withPrefs(closed),
                    span,
                    o.categories,
                    c,
                    saved,
                    today: widget.today,
                  ),
                  month: month,
                  currency: c,
                  keep: keep,
                ),
              );
              if (go != true || !mounted) return;
              final amount = formatShort(o.total, currency: c);
              final ids = o.categories.map((x) => x.id).toSet();
              final writes =
                  <BudgetSpan, Map<int, List<({DateTime date, int amount})>>>{
                    span: {for (final id in ids) id: []},
                  };
              for (final entry in legacy.writes.entries) {
                if (entry.key == span) continue;
                for (final row in entry.value.entries) {
                  if (ids.contains(row.key)) {
                    (writes[entry.key] ??= {})[row.key] = row.value;
                  }
                }
              }
              widget.onClearAssigned(
                writes,
                closed,
                month == null
                    ? t.planClearedPay(amount)
                    : t.planClearedMonth(month, amount),
              );
            },
          ),
        );
      }
    }

    // Under the everyday categories and the bills: this period's Assigned
    // Spent and Left added up, a row per currency, only with two or more
    // rows to add (#273). The Safety net's is in it: last on the page, the
    // row is the total of all of them (owner's pick, 2026-12-24).
    List<Widget> totals() {
      final sums = <Currency, (int, int, int, int)>{};
      for (final c in spending) {
        final l = budget.lines[c.id];
        if (l == null) continue;
        final (a, s, left, n) = sums[c.currency] ?? (0, 0, 0, 0);
        // What Clear uncovered was already spent. It stays on its
        // month's row and cannot reduce the following month's reserve.
        final protected =
            int.tryParse(
              data.prefs[BudgetKeys.closed(c.id, period.end)] ?? '',
            ) ??
            0;
        final spentBeforeClear = min<int>(
          max(0, -l.left),
          max(0, protected - max(0, l.assigned)),
        );
        sums[c.currency] = (
          a + l.assigned + l.nextAssigned,
          s + l.spent,
          left + l.left + l.nextAssigned + spentBeforeClear,
          n + 1,
        );
      }
      for (final share in shares) {
        final c = share.category.currency;
        final (a, s, left, n) = sums[c] ?? (0, 0, 0, 0);
        sums[c] = (a + share.assigned, s, left + share.assigned, n + 1);
      }
      return [
        for (final MapEntry(key: c, value: (a, s, left, n)) in sums.entries)
          if (n >= 2)
            _TotalsRow(
              key: ValueKey('budget-total-${c.code}'),
              assigned: a,
              spent: s,
              left: left,
              short: isShort(c),
              currency: c,
              onShowRows: () => widget.onShowPeriodRows(period),
            ),
      ];
    }

    // The Spending tab's list. With sections, each is a [HeadedSection]:
    // its name over its rows stays at the top of the list while they
    // scroll, and a line across parts it from the one before. With one section there
    // are no names and the rows run across the panel. Stripes restart at
    // every section and group, first row plain, so the row under a
    // heading looks the same in each.
    List<Widget> spendingRows() {
      final starts = {...sectionAt.keys, if (firstSaved >= 0) firstSaved};
      final out = <Widget>[];
      var body = <Widget>[];
      CategoryType? type;
      var named = false;
      var n = 0;
      if (!headed) {
        if (progress(filled.firstOrNull?.$1) case final meter?) body.add(meter);
      }
      void close() {
        if (body.isEmpty) return;
        if (!named) {
          out.addAll(body);
        } else {
          if (out.isNotEmpty) {
            out.add(
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
                child: Container(height: 1, color: Mid.rule),
              ),
            );
          }
          out.add(
            HeadedSection(
              key: ValueKey('section-${type?.name ?? 'saved'}'),
              scroll: _listScroll,
              name: sectionName(type),
              body: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: body,
              ),
            ),
          );
        }
        body = [];
      }

      for (final (i, c) in spending.indexed) {
        if (starts.contains(i)) {
          close();
          type = i == firstSaved ? null : sectionAt[i];
          named = true;
          n = 0;
        }
        if (shares.isNotEmpty && i == 0) {
          body.add(
            heading(
              monthName(t, period.start.month),
              'as-needed-current',
              first: true,
            ),
          );
        }
        if (groupAt[i] case final g?) {
          body.add(heading(g, 'budget-group-$g', first: body.isEmpty));
          n = 0;
        }
        if (repeatAt[i] case final g?) {
          body.add(heading(g, 'budget-repeat-$g', first: body.isEmpty));
          n = 0;
        }
        body.add(row(c, striped: n.isOdd));
        if (c == bills.lastOrNull && stillToSetAside > 0) {
          body.add(
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 24,
                  children: [
                    stillLine(),
                    if (splitStill)
                      Text(
                        t.planRecurringToSetAsideForMonth(
                          planMoney(laterTotal, budget.currency),
                          monthName(t, laterMonths.single.month),
                        ),
                        style: onest(13.5, color: Mid.ink2, tabular: true),
                      ),
                  ],
                ),
              ),
            ),
          );
        }
        n++;
        if (i == everyday.length - 1 && shares.isNotEmpty) {
          DateTime? through;
          for (final share in shares) {
            if (through != share.span.end) {
              through = share.span.end;
              body.add(
                heading(
                  t.budgetThroughMonth(
                    monthName(t, through.month),
                    shortDate(through),
                  ),
                  'as-needed-${dateKey(through)}',
                  first: false,
                ),
              );
            }
            body.add(
              _PaydayShareRow(
                key: ValueKey(
                  'ahead-${dateKey(share.span.start)}-${share.category.id}',
                ),
                share: share,
                showProgress:
                    funding?.gaps.containsKey(share.category) ?? false,
                editing: _editingAhead == share,
                onEdit: () => setState(() {
                  _editing = null;
                  _editingAhead = share;
                }),
                onDone: (amount, {required next}) {
                  if (amount != null && amount != share.assigned) {
                    widget.onSetAmount(share.category, share.span, amount);
                  }
                  edit(null);
                },
              ),
            );
          }
        }
      }
      body.addAll(totals());
      close();
      return out;
    }

    // Started partway through a period, with spending in categories
    // nothing was assigned to: offer the next period instead (owner's
    // call). Answered once, it goes.
    final offerStart =
        began != null &&
        data.prefs[BudgetKeys.keptStart] == null &&
        !began.isBefore(period.start) &&
        !began.isAfter(period.end) &&
        widget.today.isAfter(period.start) &&
        budget.unassignedSpent.count > 0;

    // Assign what's planned, in the order the money should run out in: what's
    // most important first (#901), and among those alike the payments by
    // their date, then what's spent as needed, then goals. The Safety net
    // is last of all, however important the rest.
    List<AccountInfo> fillOrder(Currency c) {
      final xs = spending.where((x) => x.currency == c).toList();
      final billsByDue =
          xs.where((x) => typeIn(x) == CategoryType.bill).toList()
            ..sort((a, b) {
              final da = budget.lines[a.id]?.plan?.due;
              final db = budget.lines[b.id]?.plan?.due;
              if (da != null && db != null && da != db) return da.compareTo(db);
              if ((da == null) != (db == null)) return da == null ? 1 : -1;
              return compareNames(a.name, b.name);
            });
      final open = xs.where((x) => !saved.contains(x.id));
      return {
        ...byImportance(
          data,
          {
            ...billsByDue.where((x) => !saved.contains(x.id)),
            ...open.where((x) => isAsNeeded(typeIn(x))),
            ...open,
          }.toList(),
        ),
        ...xs,
      }.toList();
    }

    // Fill categories, beside Add category (owner, 2026-12-24): what's
    // planned, in every currency with money left, for as long as there is
    // money. Empty when there's nothing it could do.
    final toFill = <AccountInfo, int>{};
    final reserve = <PaydayShare, int>{};
    if (!finished) {
      for (final p in budget.pools) {
        if (p.notAssigned <= 0) continue;
        final order = fillOrder(p.currency);
        final give = assignPlannedWithin(
          data,
          budget,
          period,
          p.currency,
          [for (final x in order) x.id],
          today: widget.today,
          ahead: shares,
          byAccount: true,
          reserve: (share, add) => reserve[share] = add,
        );
        for (final x in order) {
          final amount = give[x.id];
          if (amount == null) continue;
          final l = budget.lines[x.id]!;
          final span = l.nextBill;
          if (span == null) {
            toFill[x] = amount;
            continue;
          }
          // Fund this month's portion first, then store the payment
          // due next month on the first of that month.
          final now = max(l.assigned, l.plan!.planned - l.plan!.later);
          final later = max(0, amount - now);
          if (amount - later != l.assigned) toFill[x] = amount - later;
          if (later > 0) {
            reserve[(
                  span: span,
                  category: x,
                  target: l.plan!.later,
                  assigned: l.nextAssigned,
                )] =
                later;
          }
        }
      }
    }

    // Fix over-allocation, in the same place while a currency is
    // over-allocated (owner, 2026-12-24): the window that takes money back.
    Widget? reduceButton(BudgetPool p, {required bool several}) {
      final c = p.currency;
      final tag = c == budget.currency ? '' : '-${c.code}';
      final found = [
        for (final x in [
          ...spending,
          ...data.archivedCategories.where((x) => !spending.contains(x)),
        ])
          if (budget.lines[x.id] case final l?
              when x.currency == c && l.left > 0)
            (
              category: x,
              left: l.left,
              importance: importanceOf(data, x.id),
              due: l.paidOn == null && isBill(x) ? l.plan?.due : null,
            ),
      ];
      if (found.isEmpty) return null;
      // What can wait comes first and what's a must last (#901). Among
      // those alike, payments not made yet come last, the soonest at the
      // very end: that money is the least free to take.
      final from = [
        for (final level in Importance.values.reversed) ...[
          ...found.where((x) => x.importance == level && x.due == null),
          ...found.where((x) => x.importance == level && x.due != null).toList()
            ..sort((a, b) => b.due!.compareTo(a.due!)),
        ],
      ];
      return _PrimaryButton(
        key: ValueKey('take-back$tag'),
        label: t.planReduce,
        icon: Icons.north_rounded,
        color: Mid.gold,
        ink: Mid.onAccent,
        tooltip: '',
        onTap: () async {
          setState(() => _editing = null);
          final took = await showDialog<Map<AccountInfo, int>>(
            context: context,
            builder: (_) => _TakeBackWindow(
              short: -p.notAssigned,
              currency: c,
              from: from,
              soon: period.end,
              several: several,
            ),
          );
          if (took == null || took.isEmpty) return;
          widget.onTakeBack(period, took);
        },
      );
    }

    // One button, however many currencies are over: it opens on the first
    // of them with money to take back, and stays for the next.
    Widget? reduce;
    if (!finished) {
      final over = budget.pools.where((p) => p.notAssigned < 0).toList();
      for (final p in over) {
        reduce ??= reduceButton(p, several: over.length > 1);
      }
    }

    // The page's top (owner, 2026-12-24: "This is cluttered and confusing,
    // and there's too much text", then: "Showing more information than they
    // need is not helpful"): the period and one number. Its buttons
    // stand by the list they change, beside Add category. What
    // made the number is on the rows below. Each currency has its own.
    final shown = [
      for (final p in budget.pools)
        if (p.currency == budget.currency ||
            p.income != 0 ||
            p.fromBefore != 0 ||
            p.hadBefore != 0 ||
            p.added != 0 ||
            p.exchanged != 0 ||
            p.adjusted != 0 ||
            p.assigned != 0 ||
            p.overspent != 0 ||
            p.loose != 0)
          p,
    ];

    Widget keyCard() {
      // The one thing to ask before any of that: the first period's offer,
      // else the walkthrough's step. Both are gone once answered.
      Widget? ask;
      var asks = false;
      // Keep setup until the first assignment. Once money is assigned,
      // let the result take the place of the instructions for filling.
      if (offerStart) {
        ask = _StartOffer(
          text: t.planStartOffer(
            money(budget.unassignedSpent.amount),
            budget.unassignedSpent.count,
          ),
          later: t.planStartLater(
            sayDate(t, nextBudgetPeriod(period, by).start),
          ),
          onLater: () {
            final next = nextBudgetPeriod(period, by);
            widget.onStartLater(period, next);
            setState(() {
              _editing = null;
              _period = next;
            });
          },
          onKeep: widget.onKeepStart,
        );
      } else if (!finished) {
        if (walk case final w?) {
          asks = true;
          ask = _WalkBand(
            walk: w,
            onEmergency: (v) {
              widget.onEmergency(w, period, v);
              widget.onKeysBack();
            },
            onAddBill: () => _newCategory(type: CategoryType.bill),
            onAddDay: () => _newCategory(type: CategoryType.dayToDay),
            onAddDebtBill: (a) =>
                _newCategory(type: CategoryType.bill, paying: a),
            onPass: (label) => widget.onWalkPass(w.passKey, label),
          );
        }
      }

      return Padding(
        key: const ValueKey('budget-key'),
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 56,
              runSpacing: 12,
              children: [
                for (final p in shown)
                  _AccountFigure(
                    pool: p,
                    funding: budget.byAccount(p),
                    budget: budget,
                    data: data,
                    choose: widget.onNetAccount,
                    tag: p.currency == budget.currency
                        ? ''
                        : '-${p.currency.code}',
                  ),
              ],
            ),
            if (ask case final ask?)
              Container(
                key: const ValueKey('budget-next'),
                margin: const EdgeInsets.only(top: 14),
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                decoration: BoxDecoration(
                  color: Mid.card,
                  borderRadius: BorderRadius.circular(14),
                  // The walkthrough's step is the one thing to do next: its
                  // edge is the color of what you click.
                  border: Border.all(
                    color: asks ? Mid.blue.withValues(alpha: 0.45) : Mid.rule,
                  ),
                ),
                child: ask,
              ),
            // Nothing assigned yet: why a row's Left is ₮0 beside what was
            // spent (owner, 2026-10-24). Gone with the first amount.
            if (budget.began == null)
              Padding(
                key: const ValueKey('budget-not-begun'),
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  t.planKeyNotBegun,
                  style: onest(13, color: Mid.ink2),
                ),
              )
            // The budget began inside the period on screen: Spent shows
            // all of it, Left only what came after (#163).
            else if (budget.began case final b?
                when b.isAfter(period.start) && !b.isAfter(period.end))
              Padding(
                key: const ValueKey('budget-began-inside'),
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  t.planKeyBeganInside(sayDate(t, b)),
                  style: onest(13, color: Mid.ink2),
                ),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 28),
      // As wide as the page, like an account's register.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 36,
            child: Row(
              children: [
                Text(
                  t.planBudget,
                  key: const ValueKey('budget-title'),
                  style: onest(22, weight: 600, letterSpacing: -0.3),
                ),
                const SizedBox(width: 20),
                _PeriodArrow(
                  key: const ValueKey('period-prev'),
                  icon: Icons.chevron_left_rounded,
                  tooltip: t.planPeriodPrev,
                  onTap: () => setState(() {
                    _editing = null;
                    // An open Edit stays, with what was typed in it, and its
                    // row is drawn for the new period (#163).
                    _period = previousBudgetPeriod(period, by);
                  }),
                ),
                // Month or paycheck is chosen at setup and in Settings,
                // not switched here (owner, 2026-11-16, #474).
                Text(
                  // A month by its name and year (owner, 2026-11-16: "Just
                  // write November 2026"); a pay period needs its dates.
                  period.label == payPeriodLabel
                      ? t.planPeriodTitle(
                          _spanName(t, period, widget.today),
                          shortDate(period.start),
                          shortDate(period.end),
                        )
                      : t.planMonthYear(
                          monthName(t, period.start.month),
                          '${period.start.year}',
                        ),
                  key: const ValueKey('period-title'),
                  style: onest(14.5, weight: 500, color: Mid.ink2),
                ),
                _PeriodArrow(
                  key: const ValueKey('period-next'),
                  icon: Icons.chevron_right_rounded,
                  tooltip: t.planPeriodNext,
                  onTap: () => setState(() {
                    _editing = null;
                    // An open Edit stays, with what was typed in it, and its
                    // row is drawn for the new period (#163).
                    _period = nextBudgetPeriod(period, by);
                  }),
                ),
                if (clearItems.isNotEmpty)
                  MenuAnchor(
                    style: _menuStyle,
                    menuChildren: focusFirstOnKeys(clearItems),
                    builder: (context, menu, child) => IconButton(
                      key: const ValueKey('period-menu'),
                      tooltip: t.budgetPeriodMenu,
                      icon: Icon(
                        Icons.more_horiz_rounded,
                        color: Mid.ink2,
                        size: 20,
                      ),
                      onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                    ),
                  ),
                if (!isCurrent) ...[
                  const SizedBox(width: 8),
                  Hoverable(
                    key: const ValueKey('period-today'),
                    onTap: () => setState(() {
                      _editing = null;
                      // An open Edit stays, with what was typed in it, and its
                      // row is drawn for the new period (#163).
                      _period = null;
                    }),
                    builder: (hover) => Text(
                      t.planBackToToday,
                      style: onest(13, color: hover ? Mid.blue : Mid.ink3),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          // The key and the income card, then the categories: these keep
          // room for a few rows, and the cards scroll when the window is too
          // short for all of them (#234).
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: (box.maxHeight - _categoriesRoom).clamp(
                        0,
                        box.maxHeight,
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [keyCard(), const SizedBox(height: 12)],
                      ),
                    ),
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        // The panel starts 1 point up under the tabs' feet, so
                        // the chosen tab covers its top edge and joins it.
                        Positioned.fill(
                          top: _tabFeet,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Mid.panel,
                              borderRadius: const BorderRadius.only(
                                topRight: Radius.circular(16),
                                bottomLeft: Radius.circular(16),
                                bottomRight: Radius.circular(16),
                              ),
                              border: Border.all(color: Mid.rule),
                            ),
                            // The columns' titles stay over the list
                            // (#482): they scrolled off with the first
                            // row.
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 6),
                                // One section has no name over it: the
                                // titles have the line to themselves.
                                if (_tab == _BudgetTab.spending && !headed)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: SizedBox(
                                      height: _headHeight,
                                      child: _HeadLine(
                                        name: '',
                                        left: leftHead(
                                          filled.firstOrNull?.$1 ??
                                              CategoryType.dayToDay,
                                        ),
                                        right: _ColumnTitles(
                                          assigned: assignedHead,
                                        ),
                                      ),
                                    ),
                                  ),
                                Expanded(
                                  child: _UnderTitles(
                                    titles:
                                        _tab == _BudgetTab.spending && headed
                                        ? _ColumnTitles(assigned: assignedHead)
                                        : null,
                                    child: ListView(
                                      controller: _listScroll,
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        0,
                                        12,
                                        14,
                                      ),
                                      children: [
                                        if (_tab == _BudgetTab.income)
                                          _IncomeTab(
                                            data: data,
                                            cameIn: income == null
                                                ? const []
                                                : _cameIn(
                                                    budget.cameIn[income.id],
                                                    budget.currency,
                                                  ),
                                            fromPay: fromPay,
                                            expectedPay: expectedPay,
                                            payToCome: payToCome,
                                            onShowRows: income == null
                                                ? null
                                                : () => widget.onShowRows(
                                                    income,
                                                    period,
                                                  ),
                                            waiting: [
                                              for (final (c, v) in _cameIn(
                                                budget.cameInUncategorized,
                                                budget.currency,
                                              ))
                                                if (v > 0) (c, v),
                                            ],
                                            onShowWaiting: switch (data
                                                .accounts
                                                .values
                                                .where(
                                                  (a) =>
                                                      !a.deleted &&
                                                      isUncategorized(a),
                                                )
                                                .firstOrNull) {
                                              final w? =>
                                                () => widget.onShowRows(
                                                  w,
                                                  period,
                                                ),
                                              null => null,
                                            },
                                            onPay: widget.onPay,
                                            onDeletePay: widget.onDeletePay,
                                            onAskAgain: widget.onAskAgain,
                                          ),
                                        Offstage(
                                          offstage: _tab == _BudgetTab.income,
                                          // Hidden, but kept so what was typed in it stays:
                                          // Tab mustn't walk through it (#163).
                                          child: ExcludeFocus(
                                            excluding:
                                                _tab == _BudgetTab.income,
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                ...spendingRows(),
                                                const SizedBox(height: 14),
                                                if (archived.isNotEmpty) ...[
                                                  Hoverable(
                                                    key: const ValueKey(
                                                      'show-archived-categories',
                                                    ),
                                                    onTap: () => setState(
                                                      () => _showArchived =
                                                          !_showArchived,
                                                    ),
                                                    builder: (hover) => Padding(
                                                      padding:
                                                          const EdgeInsets.fromLTRB(
                                                            12,
                                                            6,
                                                            12,
                                                            6,
                                                          ),
                                                      child: Text(
                                                        _showArchived
                                                            ? t.planHideArchived(
                                                                archived.length,
                                                              )
                                                            : t.planShowArchived(
                                                                archived.length,
                                                              ),
                                                        style: onest(
                                                          12.5,
                                                          color: hover
                                                              ? Mid.ink2
                                                              : Mid.ink3,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  if (_showArchived)
                                                    for (final c in archived)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 12,
                                                              vertical: 4,
                                                            ),
                                                        child: Row(
                                                          children: [
                                                            Expanded(
                                                              child: Text(
                                                                c.name,
                                                                style: onest(
                                                                  13.5,
                                                                  color:
                                                                      Mid.ink2,
                                                                ),
                                                              ),
                                                            ),
                                                            Text(
                                                              _usageText(
                                                                t,
                                                                data.categoryUsage[c
                                                                    .id],
                                                              ),
                                                              style: onest(
                                                                12.5,
                                                                color: Mid.ink3,
                                                              ),
                                                            ),
                                                            // Money can still sit in an archived one.
                                                            if (budget
                                                                    .lines[c.id]
                                                                    ?.left
                                                                case final left?
                                                                when left !=
                                                                    0) ...[
                                                              const SizedBox(
                                                                width: 16,
                                                              ),
                                                              Money(
                                                                left,
                                                                size: 13,
                                                                currency:
                                                                    c.currency,
                                                                color: left < 0
                                                                    ? Mid.coral
                                                                    : Mid.ink2,
                                                              ),
                                                            ],
                                                            const SizedBox(
                                                              width: 16,
                                                            ),
                                                            BarButton(
                                                              key: ValueKey(
                                                                'unarchive-category-${c.id}',
                                                              ),
                                                              label: t
                                                                  .planShowInMenus,
                                                              onTap: () => widget
                                                                  .onUnarchive(
                                                                    c,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(left: 0, top: 0, child: tabStrip()),
                        // Add category sits on the tabs' row, at the list it
                        // adds to (owner, 2026-11-14). It belongs to Spending:
                        // Income's button is under the incomes (#436).
                        if (_tab == _BudgetTab.spending)
                          Positioned(
                            right: 0,
                            top: 0,
                            // The row lets the button be as wide as its
                            // words; alone it would fill the tabs' row.
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (toFill.isNotEmpty ||
                                    reserve.isNotEmpty) ...[
                                  _PrimaryButton(
                                    key: const ValueKey('fill-categories'),
                                    label: t.planFill,
                                    icon: Icons.south_rounded,
                                    color: Mid.blue,
                                    ink: Mid.onAccent,
                                    tooltip: '',
                                    onTap: () {
                                      setState(() => _editing = null);
                                      widget.onAssignPlanned(
                                        period,
                                        toFill,
                                        reserve,
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                if (reduce case final button?) ...[
                                  button,
                                  const SizedBox(width: 10),
                                ],
                                _PrimaryButton(
                                  key: const ValueKey('add-category'),
                                  label: t.planAddCategory,
                                  icon: Icons.add_rounded,
                                  onTap: _newCategory,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The room an amount has where one is typed.
const double _amountWidth = 136;

/// An account choice changes only the category's Paid from setting.
class _ChooseFundingAccount extends StatelessWidget {
  const _ChooseFundingAccount({
    required this.category,
    required this.funding,
    required this.choose,
  });
  final AccountInfo category;
  final AccountFunding funding;
  final void Function(AccountInfo, AccountInfo) choose;
  @override
  Widget build(BuildContext context) => PopupMenuButton<AccountInfo>(
    key: ValueKey('choose-account-${category.id}'),
    tooltip: context.t.budgetChooseAccount,
    onSelected: (bank) => choose(category, bank),
    itemBuilder: (_) => [
      for (final a in funding.eligible)
        PopupMenuItem(value: a, child: Text(a.name)),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            context.t.budgetChooseAccount,
            style: onest(14, weight: 600, color: Mid.blue),
          ),
          Icon(Icons.arrow_drop_down, color: Mid.blue),
        ],
      ),
    ),
  );
}

class _AccountFigure extends StatelessWidget {
  const _AccountFigure({
    required this.pool,
    required this.budget,
    required this.funding,
    required this.tag,
    required this.data,
    required this.choose,
  });
  final BudgetPool pool;
  final Budget budget;
  final AccountFunding funding;
  final String tag;
  final LedgerData data;
  final void Function(AccountInfo, AccountInfo) choose;

  @override
  Widget build(BuildContext context) {
    final currency = pool.currency;
    final t = context.t;
    final total = _TopFigure(
      amount: pool.notAssigned,
      currency: currency,
      tag: tag,
    );
    if (funding.accounts.isEmpty) return total;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 408),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Shrink(total),
          const SizedBox(height: 5),
          if (funding.complete) ...[
            for (final account in funding.accounts)
              if (!account.archived || funding.leftIn(account.id) != 0)
                if (funding.leftIn(account.id) case final amount?)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            account.archived
                                ? t.ledgerArchivedName(account.name)
                                : account.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: onest(14, color: Mid.ink2),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Flexible(
                          child: Shrink(
                            Text(
                              formatShort(amount, currency: currency),
                              key: ValueKey('left-in-account-${account.id}'),
                              style: onest(
                                16,
                                weight: 650,
                                tabular: true,
                                color: amount < 0
                                    ? Mid.coral
                                    : amount == 0
                                    ? Mid.ink
                                    : Mid.green,
                              ),
                            ),
                            end: true,
                          ),
                        ),
                      ],
                    ),
                  ),
          ] else ...[
            Text(
              t.budgetAccountIncomplete,
              key: ValueKey('account-incomplete-${currency.code}'),
              style: onest(14, weight: 600, color: Mid.gold),
            ),
            for (final card in funding.unlinkedCards)
              Text(
                t.budgetCardPaymentAccount(data.accounts[card]!.name),
                style: onest(13, color: Mid.ink2),
              ),
            if (funding.unresolved.isEmpty && funding.unlinkedCards.isEmpty)
              Text(t.budgetAccountMismatch, style: onest(13, color: Mid.ink2))
            else
              for (final id in funding.unresolved)
                if (data.accounts[id] case final category?)
                  if (isSafetyNet(category) &&
                      (budget.lines[id]?.left ?? 0) > 0 &&
                      funding.eligible.where(hasForecastBars).length >= 2)
                    NetAccountQuestion(
                      data: data,
                      net: category,
                      amount: budget.lines[id]!.left,
                      choose: (bank) => choose(category, bank),
                    )
                  else if (funding.eligible.isNotEmpty)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            category.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: onest(14),
                          ),
                        ),
                        _ChooseFundingAccount(
                          category: category,
                          funding: funding,
                          choose: choose,
                        ),
                      ],
                    ),
          ],
        ],
      ),
    );
  }
}

/// One currency's figure at the top of the Budget page:
/// what's left to assign, green; nothing left, ordinary ink; or how far
/// short it is, coral.
class _TopFigure extends StatelessWidget {
  const _TopFigure({
    required this.amount,
    required this.currency,
    required this.tag,
  });
  final int amount;
  final Currency currency;

  /// Ends the keys of a currency that isn't the budget's own.
  final String tag;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final short = amount < 0;
    // Whole tugriks, never better than it is: up while over-allocated, down
    // while there is some left. Its size is for reading at a glance, and
    // two more digits doubled its width (owner, 2026-12-24: "the 'short'
    // font is huge"). The rows and the window that reduces amounts
    // have the rest.
    const whole = 100;
    final shown = currency != Currency.mnt
        ? amount.abs()
        : short
        ? (-amount + whole - 1) ~/ whole * whole
        : amount ~/ whole * whole;
    // On one line, the number first, so it reads as it's said (owner,
    // 2026-12-24: "let's not waste vertical space by putting
    // 'over-allocated' above the number").
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        _Highlightable(
          child: Text(
            formatShort(shown, currency: currency),
            key: ValueKey(short ? 'assigned-over$tag' : 'not-assigned$tag'),
            style: onest(
              32,
              height: 1.2,
              weight: 700,
              letterSpacing: -0.4,
              color: short
                  ? Mid.coral
                  : shown > 0
                  ? Mid.green
                  : null,
              tabular: true,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          short ? t.planKeyOverMixed : t.planKeyNotAssigned,
          key: ValueKey('top-label$tag'),
          style: onest(16, color: Mid.ink2),
        ),
      ],
    );
  }
}

/// Where the tabs end and the panel's top edge is: the chosen tab is one
/// point taller and covers that edge.
const double _tabFeet = 41;

/// What the categories keep under the cards at the top of the Budget page:
/// the tabs and a few rows (#234).
const double _categoriesRoom = 240;

/// Between what's left and its bar.
const double _barGap = 18;

/// How tall a section's name is, with the titles on its line.
const double _headHeight = 40;

/// Where a Budget row's amounts stand, from its inside width (#856): its name
/// and any words after it, then the amount that matters most close beside
/// it, a gap where the bar of what's left is drawn ([bar], inside
/// [assigned]; 0 where there's no room) or what a gold amount says is
/// shown, Assigned, and Spent. [end] is the ⋯ and the gap before it.
({
  double name,
  double left,
  double bar,
  double assigned,
  double spent,
  double end,
})
_rowWidths(double width) {
  const left = 200.0, spent = 136.0, end = 40.0, assignedLeast = 230.0;
  final room = width - end - spent - assignedLeast;
  final leftEnd = min(width * 0.47, room).clamp(left, double.infinity);
  final assigned = (width - end - spent - leftEnd).clamp(0.0, double.infinity);
  // As long as there is room for, up to 200.
  final bar = min(200.0, assigned - assignedLeast - _barGap);
  return (
    name: leftEnd - left,
    left: left,
    bar: bar < 40 ? 0 : bar,
    assigned: assigned,
    spent: spent,
    end: end,
  );
}

/// A section's name, what the amounts under it are, and on the right the
/// columns' titles or what the section has to say.
class _HeadLine extends StatelessWidget {
  const _HeadLine({required this.name, required this.left, this.right});
  final String name;
  final String left;
  final Widget? right;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = _rowWidths(box.maxWidth);
      return Row(
        children: [
          SizedBox(
            width: w.name + w.left,
            child: Row(
              children: [
                Text(name, style: onest(15, weight: 700, color: Mid.ink)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    left,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(14, weight: 600, color: Mid.ink),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: right is _ColumnTitles
                ? right!
                : Padding(
                    padding: EdgeInsets.only(left: 24, right: w.end),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: right,
                    ),
                  ),
          ),
        ],
      );
    },
  );
}

/// Assigned and Spent, over their columns.
class _ColumnTitles extends StatelessWidget {
  const _ColumnTitles({required this.assigned});
  final String assigned;

  @override
  Widget build(BuildContext context) {
    Text title(String text) => Text(
      text,
      textAlign: TextAlign.right,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: onest(13, color: Mid.ink2),
    );
    return Row(
      children: [
        Expanded(child: title(assigned)),
        SizedBox(width: 136, child: title(context.t.planSpent)),
        const SizedBox(width: 40),
      ],
    );
  }
}

/// The list, with the columns' [titles] still at its top right while it
/// scrolls: on the line of the section's name that stands there.
class _UnderTitles extends StatelessWidget {
  const _UnderTitles({required this.titles, required this.child});
  final Widget? titles;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = _rowWidths(box.maxWidth - 48);
      return Stack(
        children: [
          Positioned.fill(child: child),
          if (titles case final titles?)
            Positioned(
              top: 0,
              left: 24 + w.name + w.left,
              right: 12,
              height: _headHeight,
              child: IgnorePointer(
                child: Container(
                  key: const ValueKey('budget-titles'),
                  color: Mid.panel,
                  padding: const EdgeInsets.only(right: 12),
                  child: titles,
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// The room a recurring payment's or goal's date takes before its name.
const double _dueWidth = 48;

/// Under the categories: this period's Assigned, Spent and Left added up,
/// one row per currency among them (#273). Spent opens the
/// period's rows, as a category's Spent does.
class _TotalsRow extends StatelessWidget {
  const _TotalsRow({
    super.key,
    required this.assigned,
    required this.spent,
    required this.left,
    required this.short,
    required this.currency,
    required this.onShowRows,
  });
  final int assigned;
  final int spent;
  final int left;

  /// The budget is short in this currency: some of [left] isn't there.
  final bool short;
  final Currency currency;
  final VoidCallback onShowRows;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return LayoutBuilder(
      builder: (context, box) {
        final w = _rowWidths(box.maxWidth - 24);
        return Container(
          constraints: const BoxConstraints(minHeight: 40),
          // Set a little apart, so it reads as the list's foot and not as
          // the bills' own total (budget review).
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: Mid.rule)),
          ),
          child: Row(
            children: [
              SizedBox(
                width: w.name,
                child: Text(
                  t.planTotal,
                  style: onest(13, weight: 600, color: Mid.ink2),
                ),
              ),
              SizedBox(
                width: w.left,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Shrink(
                    Text(
                      left < 0
                          ? t.budgetOverspentBy(
                              formatGlance(-left, up: true, currency: currency),
                            )
                          : t.planMoveLeft(
                              formatGlance(left, currency: currency),
                            ),
                      key: ValueKey('total-left-${currency.code}'),
                      maxLines: 1,
                      style: onest(
                        14.5,
                        weight: 600,
                        tabular: true,
                        color: short || left < 0
                            ? Mid.coral
                            : left == 0
                            ? Mid.ink3
                            : Mid.ink2,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: w.assigned,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Shrink(
                    Text(
                      formatGlance(assigned, currency: currency),
                      key: ValueKey('total-assigned-${currency.code}'),
                      maxLines: 1,
                      style: onest(
                        14.5,
                        weight: 600,
                        tabular: true,
                        color: Mid.ink2,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: w.spent,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _SpentAmount(
                    spent,
                    key: ValueKey('total-spent-${currency.code}'),
                    currency: currency,
                    weight: 600,
                    onTap: onShowRows,
                  ),
                ),
              ),
              SizedBox(width: w.end),
            ],
          ),
        );
      },
    );
  }
}

/// Spent on a row or in the total: what went out, with no sign, or a plus
/// when more came back than was spent. A click shows its rows.
class _SpentAmount extends StatelessWidget {
  const _SpentAmount(
    this.spent, {
    super.key,
    required this.currency,
    required this.onTap,
    this.weight = 400,
  });
  final int spent;
  final Currency currency;
  final VoidCallback onTap;
  final int weight;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.t.planShowTheseRows,
    waitDuration: const Duration(milliseconds: 500),
    child: Hoverable(
      onTap: onTap,
      builder: (hover) => Shrink(
        Text(
          '${spent < 0 ? '+' : ''}'
          '${formatGlance(spent.abs(), up: spent > 0, currency: currency)}',
          maxLines: 1,
          style: onest(
            14.5,
            weight: weight,
            tabular: true,
            color: hover ? Mid.blue : (spent == 0 ? Mid.ink3 : Mid.ink2),
          ),
        ),
      ),
    ),
  );
}

enum _BudgetTab { spending, income }

/// A folder tab's outline: top corners rounded, sides and top stroked, the
/// bottom left open so the panel shows through, and for the chosen tab a
/// 3-point bar of its hue along the top. (A `Border` can't round corners
/// with sides of different colors.)
class _TabShape extends ShapeBorder {
  const _TabShape({required this.rule, this.bar});
  final Color rule;
  final Color? bar;

  static const _radius = Radius.circular(10);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()
    ..addRRect(
      RRect.fromRectAndCorners(rect, topLeft: _radius, topRight: _radius),
    );

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = rule;
    // Stroked half a point in, so the line lies inside the tab.
    final r = rect.deflate(0.5);
    canvas.drawPath(
      Path()
        ..moveTo(r.left, r.bottom)
        ..lineTo(r.left, r.top + _radius.x)
        ..arcToPoint(Offset(r.left + _radius.x, r.top), radius: _radius)
        ..lineTo(r.right - _radius.x, r.top)
        ..arcToPoint(Offset(r.right, r.top + _radius.x), radius: _radius)
        ..lineTo(r.right, r.bottom),
      edge,
    );
    if (bar case final c?) {
      canvas.save();
      canvas.clipPath(getOuterPath(rect));
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top, rect.width, 3),
        Paint()..color = c,
      );
      canvas.restore();
    }
  }

  @override
  ShapeBorder scale(double t) => this;
}

/// A folder tab on the panel's top edge (owner's pick B, 2026-11-14, #435).
/// The one you're on is the panel's own color, 42 tall, with a 3-point bar
/// of its [hue] across the top, and covers the panel's edge so the two are
/// one piece. The other is lowered, 36 tall, on the raised gray, with the
/// panel's edge running under it. Spending's hue is the blue of what you
/// click and Income's the green of money in.
class _PageTab extends StatelessWidget {
  const _PageTab({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    required this.hue,
    this.dot = false,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color hue;

  /// Something on the tab wants attention: a small blue dot after it.
  final bool dot;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(right: 4, top: active ? 0 : _tabFeet - 36),
    child: Hoverable(
      onTap: onTap,
      builder: (hover) => Container(
        height: active ? _tabFeet + 1 : 36,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: ShapeDecoration(
          color: active ? Mid.panel : (hover ? Mid.hover : Mid.raised),
          shape: _TabShape(rule: Mid.rule, bar: active ? hue : null),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: onest(
                14,
                color: active ? Mid.ink : Mid.ink2,
                weight: active ? 600 : 400,
              ),
            ),
            if (dot) ...[
              const SizedBox(width: 6),
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: Mid.blue,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// The Income tab (owner's call, 2026-10-05, from Cynthia's notes: pay
/// "in a highly visible place like the budget income tab, not the
/// settings menu"): this period's income, each currency on its own, with
/// how much of it came from pay; then one line per pay, as Settings used
/// to list them, each with Edit and a right-click menu of Edit… and
/// Delete (#339). Add regular income is under them.
class _IncomeTab extends StatelessWidget {
  const _IncomeTab({
    required this.data,
    required this.cameIn,
    required this.fromPay,
    required this.expectedPay,
    required this.payToCome,
    required this.onShowRows,
    required this.onPay,
    required this.onDeletePay,
    required this.onAskAgain,
    this.waiting = const [],
    this.onShowWaiting,
  });
  final LedgerData data;
  final List<(Currency, int)> cameIn;

  /// Money in this period still in Not categorized, which Income doesn't
  /// count: said under it, and a click shows the rows (#182).
  final List<(Currency, int)> waiting;
  final VoidCallback? onShowWaiting;

  /// This period's pay by currency: what has come, and what the
  /// schedules expect.
  final Map<Currency, int> fromPay;
  final Map<Currency, int> expectedPay;

  /// What the sum at the top counts as still to come, so the line adds up
  /// the same way (#461).
  final Map<Currency, int> payToCome;
  final VoidCallback? onShowRows;
  final ValueChanged<PaySchedule?> onPay;
  final ValueChanged<PaySchedule> onDeletePay;
  final VoidCallback onAskAgain;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final pays = data.paySchedules;
    String name(int id) {
      final a = data.accounts[id];
      if (a == null) return '';
      return a.deleted
          ? t.startDeletedAccount(a.name)
          : a.archived
          ? t.setupNameArchived(a.name)
          : a.name;
    }

    // "₮2,500,000 received · ₮2,100,000 still to come", one per currency
    // pay is set up in. It was "received of expected" (owner, 2026-10-05),
    // but expected keeps a payday that went by without pay, so the two
    // didn't add up to the sum at the top (#461, budget reviews).
    final split = [
      for (final c in expectedPay.keys)
        if ((payToCome[c] ?? 0) > 0)
          t.planIncomeToCome(
            formatShort(fromPay[c] ?? 0, currency: c),
            formatShort(payToCome[c]!, currency: c),
          )
        else
          t.planIncomeReceived(formatShort(fromPay[c] ?? 0, currency: c)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(
            children: [
              Tooltip(
                message: t.planShowTheseRows,
                waitDuration: const Duration(milliseconds: 500),
                child: Hoverable(
                  key: const ValueKey('income-line'),
                  onTap: onShowRows ?? () {},
                  builder: (hover) {
                    // Each currency's amount is its own piece, green only
                    // when money came in (#327); zero or less is ink.
                    final pieces = cameIn.isEmpty
                        ? [
                            (
                              formatMoney(0, currency: mainCurrency(data)),
                              false,
                            ),
                          ]
                        : [
                            for (final (c, v) in cameIn)
                              (formatMoney(v, currency: c), v > 0),
                          ];
                    final amounts = [for (final p in pieces) p.$1].join(' · ');
                    final line = t.planIncomeLine(amounts);
                    final at = line.indexOf(amounts);
                    return Text.rich(
                      at < 0
                          ? TextSpan(text: line)
                          : TextSpan(
                              children: [
                                TextSpan(text: line.substring(0, at)),
                                for (final (i, (text, green))
                                    in pieces.indexed) ...[
                                  if (i > 0) const TextSpan(text: ' · '),
                                  TextSpan(
                                    text: text,
                                    style: green
                                        ? TextStyle(color: Mid.green)
                                        : null,
                                  ),
                                ],
                                TextSpan(
                                  text: line.substring(at + amounts.length),
                                ),
                              ],
                            ),
                      style: onest(15, weight: 600, tabular: true).copyWith(
                        decoration: hover ? TextDecoration.underline : null,
                        decorationColor: Mid.ink,
                      ),
                    );
                  },
                ),
              ),
              if (split.isNotEmpty) ...[
                const SizedBox(width: 14),
                Flexible(
                  child: Text(
                    split.join(' · '),
                    key: const ValueKey('income-expected'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: onest(13, color: Mid.ink3, tabular: true),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (waiting.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Hoverable(
              key: const ValueKey('income-waiting'),
              onTap: onShowWaiting ?? () {},
              builder: (hover) => Text(
                t.planIncomeUncategorized(
                  [for (final (c, v) in waiting) formatMoney(v, currency: c)]
                      .join(' · '),
                ),
                style: onest(13, color: Mid.ink2, tabular: true).copyWith(
                  decoration: hover ? TextDecoration.underline : null,
                  decorationColor: Mid.ink2,
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        for (final (i, p) in pays.indexed)
          Builder(
            builder: (context) {
              final currency =
                  data.accounts[p.accountId]?.currency ?? Currency.mnt;
              final amounts = payAmounts(
                t,
                p,
                (v) => formatShort(v, currency: currency),
                dotted: true,
              );
              final next = data
                  .registerFor(p.accountId)
                  .scheduled
                  .where((r) => r.payScheduleId == p.id)
                  .firstOrNull
                  ?.date;
              final note = _payNoteOf(t, data, p, '');
              return _PayRowMenu(
                key: ValueKey('pay-row-${p.id}'),
                id: p.id,
                striped: i.isOdd,
                // Delete asks first only when categories are budgeted per
                // it: then the label says so with its "…".
                asks: data.plans.values.any((c) => c.payScheduleId == p.id),
                onEdit: () => onPay(p),
                onDelete: () => onDeletePay(p),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            // Its name; else the payer; two with neither
                            // are told apart by the account (budget
                            // review, 2026-10-05).
                            payTitle(t, data, p),
                            style: onest(14.5, weight: 600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            next == null
                                ? t.planPayInto(amounts, name(p.accountId))
                                : t.planPayIntoNext(
                                    amounts,
                                    name(p.accountId),
                                    sayDate(t, next),
                                  ),
                            style: onest(12.5, color: Mid.ink3, tabular: true),
                          ),
                          if (note.nudge) ...[
                            const SizedBox(height: 2),
                            Text(
                              note.text,
                              key: ValueKey('pay-nudge-${p.id}'),
                              style: onest(
                                12.5,
                                color: Mid.note,
                                tabular: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    BarButton(
                      key: ValueKey('edit-pay-${p.id}'),
                      label: t.setupEdit,
                      onTap: () => onPay(p),
                    ),
                  ],
                ),
              );
            },
          ),
        if (pays.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: data.prefs[noRegularPayKey] == '1'
                ? Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.setupSaidNoPay,
                          key: const ValueKey('income-no-pay'),
                          style: onest(13.5, color: Mid.ink2),
                        ),
                      ),
                      BarButton(
                        key: const ValueKey('income-ask-pay'),
                        label: t.setupAskAgain,
                        onTap: onAskAgain,
                      ),
                    ],
                  )
                : Text(
                    t.planPaydayNotSetUp,
                    key: const ValueKey('income-not-set-up'),
                    style: onest(13.5, color: Mid.note),
                  ),
          ),
        // With the incomes it adds to, not up in the page's top row (#436).
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              _PrimaryButton(
                key: const ValueKey('income-add-pay'),
                label: pays.isEmpty ? t.setupAddYourPay : t.setupAddOtherPay,
                icon: Icons.add_rounded,
                tooltip: t.setupAddPayTip,
                onTap: () => onPay(null),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A regular income's line on the Income tab, with its right-click menu
/// (owner, 2026-11-02, #339: "right-click things in this list to bring up
/// a quick-edit menu with things like Edit... and delete"). It looks and
/// works as a category's does: lit while the menu is open, opened where
/// the click was. Delete is the form's Stop counting on this income, the
/// owner's word for it in the menu; past paydays stay, and Undo puts it
/// back.
class _PayRowMenu extends StatefulWidget {
  const _PayRowMenu({
    super.key,
    required this.id,
    required this.striped,
    required this.asks,
    required this.onEdit,
    required this.onDelete,
    required this.child,
  });
  final int id;
  final bool striped;

  /// Delete opens a popup first (categories budgeted per it).
  final bool asks;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<_PayRowMenu> createState() => _PayRowMenuState();
}

class _PayRowMenuState extends State<_PayRowMenu> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return MenuAnchor(
      controller: _menu,
      style: _menuStyle,
      onOpen: () => setState(() {}),
      onClose: () {
        if (mounted) setState(() {});
      },
      menuChildren: focusFirstOnKeys([
        _menuItem(t.payMenuEdit, 'pay-menu-edit-${widget.id}', widget.onEdit),
        _menuItem(
          widget.asks ? t.payMenuDeleteAsks : t.payMenuDelete,
          'pay-menu-delete-${widget.id}',
          widget.onDelete,
          color: Mid.coral,
        ),
      ]),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: (d) => _menu.open(position: d.localPosition),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              _menu.isOpen ? Mid.rowHover : Colors.transparent,
              widget.striped ? Mid.stripe : Colors.transparent,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Words the mouse can highlight and ⌘C copies (owner, 2026-12-01, of the
/// Budget page's sum: "I want to be able to highlight these figures"). A
/// click anywhere else lets go of them, and Tab passes over: it is no
/// control.
class _Highlightable extends StatefulWidget {
  const _Highlightable({required this.child});
  final Widget child;

  @override
  State<_Highlightable> createState() => _HighlightableState();
}

class _HighlightableState extends State<_Highlightable> {
  final _focus = FocusNode(skipTraversal: true, debugLabel: 'highlight');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TapRegion(
    onTapOutside: (_) {
      if (_focus.hasFocus) _focus.unfocus();
    },
    child: SelectionArea(focusNode: _focus, child: widget.child),
  );
}

/// "This month" or "This pay period" for the one today is in; otherwise
/// the month's name (with its year when it isn't this year's), or "Pay
/// period". The dates beside it say which.
String _spanName(Words t, BudgetSpan p, DateTime today) {
  if (!today.isBefore(p.start) && !today.isAfter(p.end)) {
    return periodName(t, p);
  }
  if (p.label == payPeriodLabel) return t.planPayPeriod;
  final m = monthName(t, p.start.month);
  return p.start.year == today.year ? m : '$m ${p.start.year}';
}

class _PeriodArrow extends StatelessWidget {
  const _PeriodArrow({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    waitDuration: const Duration(milliseconds: 500),
    child: Hoverable(
      onTap: onTap,
      builder: (hover) => Container(
        width: 28,
        height: 28,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: hover ? Mid.raised : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 20, color: hover ? Mid.ink : Mid.ink2),
      ),
    ),
  );
}

/// What the Budget page says about pay, beside what came in: "Pay:
/// ₮2,100,000 or more on the 10th and 25th · next 09.25", or "Pay not set
/// up" (until it is). With more than one pay it's about the one that
/// wants its estimate updated, else the one the budget's period follows,
/// else the one that comes next; a click opens that one.
({String text, bool nudge, PaySchedule? schedule}) _payNote(
  Words t,
  LedgerData data,
) {
  final pays = data.paySchedules;
  if (pays.isEmpty) {
    // Said once in the pay setup: no regular pay, so nothing to nag about.
    return data.prefs[noRegularPayKey] == '1'
        ? (text: t.planPaydayNoRegular, nudge: false, schedule: null)
        : (text: t.planPaydayNotSetUp, nudge: true, schedule: null);
  }
  final more = pays.length > 1 ? t.planMorePay(pays.length - 1) : '';
  DateTime? next(PaySchedule p) => data
      .registerFor(p.accountId)
      .scheduled
      .where((r) => r.payScheduleId == p.id)
      .firstOrNull
      ?.date;
  final far = DateTime(9999);
  final soonest = [...pays]
    ..sort((a, b) => (next(a) ?? far).compareTo(next(b) ?? far));
  final notes = {for (final p in pays) p.id: _payNoteOf(t, data, p, more)};
  final lead =
      pays.where((p) => notes[p.id]!.nudge).firstOrNull ??
      data.periodSchedule ??
      soonest.first;
  final note = notes[lead.id] ?? notes[soonest.first.id]!;
  return (text: note.text, nudge: note.nudge, schedule: lead);
}

/// What there is to say about one pay. It suggests updating the amount from
/// the schedule's own paychecks, and never changes it itself:
/// - pay that varies: only when even the lowest of the last six beat the
///   estimate by 5% (a floor is meant to be beaten; one thin month mustn't
///   leave it too high);
/// - pay that's the same: when the last two came in alike and off the plan
///   (a raise, a tax change, a cut), louder when it's less.
({String text, bool nudge}) _payNoteOf(
  Words t,
  LedgerData data,
  PaySchedule p,
  String more,
) {
  String money(int v) => formatShort(
    v,
    currency: data.accounts[p.accountId]?.currency ?? Currency.mnt,
  );
  // Each paycheck beside what was planned for its own day: split pay's
  // advance is measured against the advance, not the rest.
  final came = data
      .registerAll(categoryId: p.categoryId)
      .posted
      .where((r) => r.payScheduleId == p.id && r.amount > 0)
      .map((r) => (amount: r.amount, plan: p.amountOn(paydayOf(data, p, r))))
      .toList()
      .reversed
      .toList();
  if (p.varies && came.length >= 6) {
    final last6 = came.take(6);
    if (last6.every((x) => x.amount * 20 > x.plan * 21)) {
      final low = last6.map((x) => x.amount).reduce((a, b) => a < b ? a : b);
      return (
        text: p.split
            ? '${t.planRaiseSplit}$more'
            : '${t.planRaiseLowest(money(low))}$more',
        nudge: true,
      );
    }
  }
  // Pay that's the same: the last two for the same day came in alike.
  final same = came.isEmpty
      ? const <({int amount, int plan})>[]
      : came.where((x) => x.plan == came[0].plan).take(2).toList();
  if (!p.varies && same.length == 2 && same[0].amount == same[1].amount) {
    final now = same[0].amount, plan = same[0].plan;
    // More than 2% off the plan either way.
    if ((now - plan).abs() * 50 > plan) {
      return (
        text: now < plan
            ? '${t.planLastTwoLess(money(now))}$more'
            : '${t.planLastTwoMore(money(now))}$more',
        nudge: true,
      );
    }
  }
  final next = data
      .registerFor(p.accountId)
      .scheduled
      .where((r) => r.payScheduleId == p.id)
      .firstOrNull;
  final pay = payAmounts(t, p, money);
  final note = next == null
      ? t.planPaydayPay(pay)
      : t.planPaydayPayNext(pay, sayDate(t, next.date));
  return (text: '$note$more', nudge: false);
}

/// "09.12" this year; the full date before, since a category last used in
/// another year is the one worth archiving.
String _lastDate(Words t, DateTime d) =>
    d.year == DateTime.now().year ? sayDate(t, d) : sayFullDate(t, d);

String _usageText(Words t, CategoryUsage? u) {
  if (u == null) return t.planNoRows;
  final parts = [
    if (u.rows > 0)
      u.last == null
          ? t.planUsageRows(u.rows)
          : t.planUsageRowsLast(u.rows, _lastDate(t, u.last!)),
    if (u.scheduled > 0) t.planUsageScheduled(u.scheduled),
  ];
  return parts.isEmpty ? t.planNoRows : parts.join(' · ');
}

/// [child], what a row is assigned, and before it why it asks for more than
/// one payment (owner, 2026-12-26, #911), in fewer words where there is less
/// room, or nothing.
class _WhyTwo extends StatelessWidget {
  const _WhyTwo({
    super.key,
    required this.months,
    required this.currency,
    required this.child,
  });

  final List<({int month, int amount})> months;
  final Currency currency;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final [a, b] = months.isEmpty
        ? const <({int month, int amount})?>[null, null]
        : months;
    if (a == null || b == null) {
      return Align(alignment: Alignment.centerRight, child: child);
    }
    String money(int v) => formatGlance(v, up: true, currency: currency);
    String says(String Function(int month) name) => t.planForMonths(
      money(a.amount),
      name(a.month),
      money(b.amount),
      name(b.month),
    );
    final short = t.monthShortNames.split('|');
    final style = onest(12, color: Mid.ink2, tabular: true);
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final base = DefaultTextStyle.of(context).style;
              bool fits(String text) {
                final painter = TextPainter(
                  text: TextSpan(text: text, style: base.merge(style)),
                  textDirection: TextDirection.ltr,
                  textScaler: MediaQuery.textScalerOf(context),
                  maxLines: 1,
                )..layout();
                final wide = painter.width.ceilToDouble() + 1;
                painter.dispose();
                return wide + _barGap <= box.maxWidth;
              }

              final text = [
                says((m) => monthName(t, m)),
                says((m) => short[m - 1]),
                t.planForMonthsShort(
                  money(a.amount),
                  short[a.month - 1],
                  money(b.amount),
                  short[b.month - 1],
                ),
              ].where(fits).firstOrNull;
              return text == null
                  ? const SizedBox.shrink()
                  : Text(
                      text,
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.end,
                      style: style,
                    );
            },
          ),
        ),
        const SizedBox(width: 14),
        child,
      ],
    );
  }
}

/// What [line] still wants, by the month its payments are due in, while it
/// is for payments in two months; empty otherwise.
List<({int month, int amount})> _twoMonths(EnvelopeLine? line) {
  if (line == null || line.toAssign <= 0) return const [];
  final byMonth = <int, int>{};
  for (final b in line.plan?.bills ?? const <({DateTime date, int amount})>[]) {
    if (b.amount <= 0) continue;
    byMonth[b.date.month] = (byMonth[b.date.month] ?? 0) + b.amount;
  }
  return byMonth.length != 2
      ? const []
      : [for (final e in byMonth.entries) (month: e.key, amount: e.value)];
}

/// Money reserved for the next month. No projected rollover is spendable
/// here and a purchase today only changes the current month's row.
class _PaydayShareRow extends StatelessWidget {
  const _PaydayShareRow({
    super.key,
    required this.share,
    required this.showProgress,
    required this.editing,
    required this.onEdit,
    required this.onDone,
  });
  final PaydayShare share;
  final bool showProgress;
  final bool editing;
  final VoidCallback onEdit;
  final void Function(int? amount, {required int next}) onDone;
  @override
  Widget build(BuildContext context) {
    final c = share.category;
    final color = share.assigned >= share.target
        ? Mid.green
        : share.assigned == 0
        ? Mid.ink3
        : Mid.gold;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = _rowWidths(box.maxWidth);
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              children: [
                SizedBox(
                  width: w.name,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 34),
                    child: Text(
                      splitEmoji(c.name).rest,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: onest(14.5, color: Mid.ink),
                    ),
                  ),
                ),
                SizedBox(
                  width: w.left,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Shrink(
                      Text(
                        formatGlance(share.assigned, currency: c.currency),
                        style: onest(
                          15,
                          weight: 700,
                          color: color,
                          tabular: true,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: w.assigned,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _AssignField(
                      key: ValueKey(
                        'reserve-${dateKey(share.span.start)}-${c.id}',
                      ),
                      amount: share.assigned,
                      asked: share.target,
                      paydayGap: showProgress
                          ? max(0, share.target - share.assigned)
                          : null,
                      splitFunding: true,
                      color: color,
                      currency: c.currency,
                      editing: editing,
                      onEdit: onEdit,
                      onDone: onDone,
                    ),
                  ),
                ),
                SizedBox(
                  width: w.spent,
                  child: Text(
                    '—',
                    textAlign: TextAlign.right,
                    style: onest(14.5, color: Mid.ink3),
                  ),
                ),
                SizedBox(width: w.end),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionProgress extends StatelessWidget {
  const _SectionProgress({
    required this.name,
    required this.label,
    required this.coverage,
  });
  final String name, label;
  final List<bool> coverage;
  @override
  Widget build(BuildContext context) {
    final count = coverage.where((v) => v).length;
    final total = coverage.length;
    final done = count == total;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          AnimatedSwitcher(
            duration: duration,
            child: done
                ? Icon(
                    Icons.check_circle_rounded,
                    key: ValueKey('$name-complete'),
                    color: Mid.green,
                    size: 18,
                  )
                : const SizedBox.shrink(),
          ),
          if (done) const SizedBox(width: 6),
          Flexible(
            child: Shrink(
              Text(
                label,
                key: ValueKey('$name-progress'),
                style: onest(
                  14,
                  weight: 650,
                  color: done ? Mid.green : Mid.ink,
                ),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: min(220.0, total * 32.0),
            height: 7,
            child: total > 24
                ? LinearProgressIndicator(
                    value: count / total,
                    color: Mid.green,
                    backgroundColor: Mid.rule,
                  )
                : Row(
                    children: [
                      for (final covered in coverage)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: AnimatedContainer(
                              duration: duration,
                              curve: Curves.easeOut,
                              decoration: BoxDecoration(
                                color: covered ? Mid.green : Mid.rule,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// The completed payment shares the category's columns and drill-down.
/// Only the next date has a menu and an editable assignment.
class _PaidBillRow extends StatelessWidget {
  const _PaidBillRow({
    super.key,
    required this.date,
    required this.name,
    required this.assigned,
    required this.spent,
    required this.currency,
    required this.onShowRows,
  });
  final String date, name;
  final int assigned, spent;
  final Currency currency;
  final VoidCallback onShowRows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: LayoutBuilder(
      builder: (context, box) {
        final w = _rowWidths(box.maxWidth);
        return SizedBox(
          height: 40,
          child: Row(
            children: [
              SizedBox(
                width: w.name,
                child: Row(
                  children: [
                    SizedBox(
                      width: _dueWidth,
                      child: Text(
                        date,
                        style: onest(13.5, color: Mid.ink3, tabular: true),
                      ),
                    ),
                    const SizedBox(width: 34),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: onest(14.5, color: Mid.ink2),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: w.left,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(Icons.check_rounded, color: Mid.green, size: 18),
                    const SizedBox(width: 5),
                    Text(
                      context.t.budgetBillPaid,
                      style: onest(14, color: Mid.ink2, weight: 600),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: w.assigned,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Shrink(
                    Text(
                      formatGlance(assigned, currency: currency),
                      style: onest(14.5, color: Mid.ink2, tabular: true),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: w.spent,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: _SpentAmount(
                    spent,
                    currency: currency,
                    onTap: onShowRows,
                  ),
                ),
              ),
              SizedBox(width: w.end),
            ],
          ),
        );
      },
    ),
  );
}

/// One category. A double-click opens it in Edit under the row; ⋯ or a
/// right-click has Edit and Delete.
class _CategoryRow extends StatefulWidget {
  const _CategoryRow({
    super.key,
    required this.category,
    required this.menuFocus,
    required this.striped,
    required this.onShowRows,
    required this.currency,
    required this.editing,
    required this.onEdit,
    required this.onAssign,
    required this.open,
    required this.onOpen,
    required this.onClose,
    required this.onPlan,
    required this.onDelete,
    required this.onEmoji,
    this.line,
    this.short = false,
    this.saved = false,
    this.tone = shared.RowTone.plain,
    this.asked,
    this.shortBy = 0,
    this.room,
    this.accountLimit,
    this.cover,
    this.aside,
    this.carried,
    this.rollover,
    this.paydayGap,
    this.splitFunding = false,
    this.ahead,
    this.planNote,
    this.billState,
    this.dueDay,
    this.dueQuiet = false,
    this.paidAssigned,
    this.readyThisMonth = false,
    this.missingThisMonth,
    this.flags = const [],
    this.bill = false,
  });
  final AccountInfo category;

  /// The Safety net's, under Saved.
  final bool saved;

  /// What its amounts say about its plan: gold is short of it by [shortBy],
  /// and [asked] is what this period was to assign (#856).
  final shared.RowTone tone;
  final int? asked;
  final int shortBy;

  /// The most its Assign button gives, while it's gold (#858).
  final AssignRoom? room;
  final String? accountLimit;

  /// It is overspent and nothing is left to assign.
  final _Cover? cover;

  /// What is set aside for a payment, of its [whole], or saved for a goal,
  /// whose whole isn't said here. Null on a row not saving for one now
  /// (paid, skipped, ended, not begun), which says what it holds.
  final ({int amount, shared.RowTone tone, int? whole})? aside;

  /// "Includes ₮300,000 from before 09.16", said when what's left is
  /// pointed at: Assigned less Spent isn't all of it.
  final String? carried;
  final String? rollover;
  final int? paydayGap;
  final bool splitFunding;

  /// Saving for a bill, listed under Bills: its Left is quieter, since
  /// that money is spoken for (owner, 2026-10-07, on the phone).
  final bool bill;

  /// It's open in Edit under the row.
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onClose;
  final VoidCallback onDelete;

  /// An emoji picked in the spot before the name, or null to take it off.
  final ValueChanged<String?> onEmoji;

  /// More to say under the name (the accounts it's limited to,
  /// rows that couldn't be counted), each with what a click does.
  final List<_LineFlag> flags;

  /// Its ⋯'s focus, kept by the page so a closed Edit comes back to it.
  final FocusNode menuFocus;

  /// With a plan: what it says under the name (rule 27).
  final PlanNote? planNote;

  /// A bill's one spot (#365): "Late", "Skipped", "paid 10.13"; null says
  /// nothing.
  final String? billState;

  /// A recurring payment's or goal's date, MM.DD, before its name; '' for none yet,
  /// null on any other row. [dueQuiet]: paid or skipped, in the quieter ink.
  final String? dueDay;
  final bool dueQuiet;
  final int? paidAssigned;
  final bool readyThisMonth;
  final int? missingThisMonth;

  /// The plan's note was clicked: Edit, at the plan.
  final VoidCallback onPlan;

  /// Every other row is tinted, as in the register: the name and its
  /// amounts sit a page apart.
  final bool striped;

  /// Spent was clicked: this period's rows.
  final VoidCallback onShowRows;

  /// Assigned, Spent and Left for the period on screen.
  final EnvelopeLine? line;

  /// The budget is short in this row's currency: Left isn't green.
  final bool short;

  /// "₮100,000 past this pay period's part, which November's money still
  /// covers": said when Left, which is then not red (#468), is pointed
  /// at. No line under Left, here or for what the period before left
  /// (owner, 2026-11-16: "I want each row to be the same height. Kill the
  /// text").
  final String? ahead;
  final Currency currency;

  /// Its Put in is being typed.
  final bool editing;
  final VoidCallback onEdit;

  /// Typing Put in ended: the amount (null when nothing valid was typed or
  /// it was cancelled), and whether Tab asked for the next category.
  final void Function(int? amount, {required int next}) onAssign;

  @override
  State<_CategoryRow> createState() => _CategoryRowState();
}

class _CategoryRowState extends State<_CategoryRow> {
  final _menu = MenuController();

  bool _hover = false;
  DateTime? _lastTap;

  /// The second click of two close together opens Edit, as in the
  /// register; on the row that's open, it closes it.
  void _tap() {
    final now = DateTime.now();
    final last = _lastTap;
    _lastTap = now;
    if (last == null ||
        now.difference(last) >= const Duration(milliseconds: 450)) {
      return;
    }
    _lastTap = null;
    widget.open ? widget.onClose() : widget.onOpen();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = widget.category;
    final oneLine = widget.bill && widget.planNote != null;
    final note = widget.planNote;
    final planText = (note?.text ?? '').isEmpty ? null : note!.text;
    // What the row says after its name, in the order it reads; `rank` is
    // which is kept when there's room for one: a warning, then Late, then
    // any other word (the committee, 2026-11-16).
    // Behind and on track are said by the amounts (#856).
    final state = oneLine ? widget.billState : null;
    // Green has money, coral is short (#326). A repeating goal's run over
    // is the next one's, worked out again: ordinary ink (#425).
    final line = widget.line;
    final overspent =
        widget.paidAssigned == null &&
        line != null &&
        line.left < 0 &&
        widget.ahead == null &&
        -line.left > (line.plan?.overrun ?? 0);
    // A gold amount says what would put it right, and a click on it opens
    // Assigned to do it.
    final fix = widget.shortBy <= 0
        ? null
        : t.budgetAssignMore(
            formatGlance(widget.shortBy, up: true, currency: widget.currency),
          );
    final said = <_Said>[
      for (final (i, f) in widget.flags.indexed)
        (
          key: ValueKey('line-flag-${c.id}-$i'),
          text: f.short,
          style: onest(12, weight: 600, color: Mid.ink, tabular: true),
          tip: f.text,
          onTap: f.onTap,
          rank: 0,
        ),
      if (state != null)
        (
          key: ValueKey('plan-state-${c.id}'),
          text: state,
          style: onest(12, color: Mid.ink2, tabular: true),
          tip: planText,
          onTap: null,
          rank: state == t.planBillLate ? 1 : 3,
        ),
      // It began the period overspent, so Assigned less Spent isn't what is
      // Available (owner, 2026-12-25). Money it began with isn't said here,
      // nor the overspending while Available still says the same amount.
      if (line != null && line.fromBefore < 0 && line.left != line.fromBefore)
        (
          key: ValueKey('started-${c.id}'),
          text: t.budgetStarted(
            formatGlance(line.fromBefore, currency: widget.currency),
          ),
          style: onest(12, color: Mid.ink2, tabular: true),
          tip: widget.carried,
          onTap: null,
          rank: 2,
        ),
    ];
    final spokenFor = widget.bill || widget.saved;
    final compactBill =
        widget.readyThisMonth ||
        (widget.missingThisMonth != null && !overspent);
    final months = widget.editing || widget.paidAssigned != null || compactBill
        ? const <({int month, int amount})>[]
        : _twoMonths(line);
    // How much is left to spend; money for a payment or a goal has none.
    final bar = line == null || spokenFor || widget.dueDay != null
        ? null
        : shared.leftBarOf(
            left: line.left,
            had: line.had,
            asked: widget.asked != null,
            ahead: widget.ahead != null,
          );
    final size = spokenFor ? 14.5 : 17.0;
    Widget leftOf(EnvelopeLine line) {
      final aside = overspent ? null : widget.aside;
      final tone = aside?.tone ?? widget.tone;
      final gold =
          !overspent &&
          spokenFor &&
          fix != null &&
          tone == shared.RowTone.short;
      final color = overspent
          ? Mid.coral
          : bar != null
          ? leftColor(bar.tone)
          : aside == null && line.left < 0
          ? Mid.ink
          : (aside?.amount ?? line.left) == 0 && !gold
          ? Mid.ink3
          : gold
          ? Mid.gold
          : spokenFor && tone == shared.RowTone.plain
          ? Mid.ink2
          : toneColor(shared.RowTone.enough, over: widget.short);
      final whole = aside?.whole;
      if (widget.readyThisMonth && whole != null && !overspent) {
        return Shrink(
          key: ValueKey('left-${c.id}'),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t.budgetBillReady(
                  formatGlance(whole, currency: widget.currency),
                ),
                style: onest(
                  14.5,
                  weight: 650,
                  color: Mid.green,
                  tabular: true,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.check_rounded, color: Mid.green, size: 18),
            ],
          ),
        );
      }
      final amount = Shrink(
        key: ValueKey('left-${c.id}'),
        Text.rich(
          widget.missingThisMonth != null && !overspent
              ? TextSpan(
                  text: t.budgetBillNeeded(
                    formatGlance(
                      widget.missingThisMonth!,
                      up: true,
                      currency: widget.currency,
                    ),
                  ),
                  style: onest(14, weight: 600, color: Mid.gold, tabular: true),
                )
              : whole != null
              ? twoAmounts(
                  t.planFundOf,
                  first: formatGlance(aside!.amount, currency: widget.currency),
                  second: formatGlance(
                    whole,
                    up: true,
                    currency: widget.currency,
                  ),
                  size: size,
                  color: color,
                )
              : TextSpan(
                  text: leftWords(
                    t,
                    // A repeating goal's run over is the next one's (#425).
                    overspent
                        ? line.left + (line.plan?.overrun ?? 0)
                        : aside?.amount ?? line.left,
                    overspent: overspent,
                    currency: widget.currency,
                  ),
                  style: onest(
                    size,
                    weight: spokenFor ? 600 : 650,
                    color: color,
                    tabular: true,
                  ),
                ),
          maxLines: 1,
          softWrap: false,
        ),
      );
      if (gold) {
        return _GoldSays(
          words: fix,
          after: true,
          child: Hoverable(
            key: ValueKey('fix-${c.id}'),
            onTap: widget.onEdit,
            builder: (hover) => _Outlined(on: hover, child: amount),
          ),
        );
      }
      return _LeftSays(
        key: ValueKey('left-of-${c.id}'),
        category: c,
        // Said first when it's pointed at: spent ahead by a paycheck; or,
        // on a bill holding money, what that money is for (it was a line
        // under the Bills heading, #482); then what came from before.
        says: switch ([
          ?(widget.ahead ??
              (widget.bill && line.left > 0 ? t.planBillLeftTip : null)),
          ?widget.carried,
        ]) {
          [] => null,
          final all => all.join('\n'),
        },
        child: amount,
      );
    }

    return MenuAnchor(
      controller: _menu,
      style: _menuStyle,
      onOpen: () => setState(() {}),
      onClose: () {
        if (mounted) setState(() {});
      },
      menuChildren: focusFirstOnKeys(
        _categoryMenu(
          t,
          onEdit: widget.onOpen,
          // The app's own Safety net stays, as Income does.
          onDelete: isSafetyNet(widget.category) ? null : widget.onDelete,
        ),
      ),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          onSecondaryTapDown: (d) => _menu.open(position: d.localPosition),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: widget.rollover == null ? 0 : 5,
            ),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                _hover || _menu.isOpen ? Mid.rowHover : Colors.transparent,
                widget.striped ? Mid.stripe : Colors.transparent,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final w = _rowWidths(box.maxWidth);
                return Row(
                  children: [
                    SizedBox(
                      width: widget.line == null
                          ? box.maxWidth - w.end
                          : w.name,
                      child: Row(
                        children: [
                          if (widget.dueDay case final day?)
                            SizedBox(
                              width: _dueWidth,
                              child: Text(
                                day,
                                key: ValueKey('due-${c.id}'),
                                style: onest(
                                  13.5,
                                  color: widget.dueQuiet ? Mid.ink3 : Mid.ink2,
                                  tabular: true,
                                ),
                              ),
                            ),
                          // Its emoji, chosen here (#486, sketch C): the spot is
                          // kept on every row so names line up, and shows a +
                          // while the pointer is on a row with none.
                          EmojiButton(
                            key: ValueKey('emoji-${c.id}'),
                            emoji: splitEmoji(c.name).emoji,
                            showEmpty: _hover,
                            enabled: !widget.open,
                            onPick: widget.onEmoji,
                          ),
                          const SizedBox(width: 8),
                          // Its name, then the one spot that says what the row
                          // needs (#483): never a second line.
                          Expanded(
                            child: _NameAndSpot(
                              category: c,
                              planText: planText,
                              said: said,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.line case final line?) ...[
                      SizedBox(
                        width: w.left,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: widget.rollover == null
                              ? leftOf(line)
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    leftOf(line),
                                    Shrink(
                                      Text(
                                        widget.rollover!,
                                        style: onest(12.5, color: Mid.ink2),
                                        maxLines: 1,
                                        softWrap: false,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      if (w.bar > 0 && months.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: _barGap),
                          child: SizedBox(
                            width: w.bar,
                            child: bar == null
                                ? null
                                : LeftBar(
                                    key: ValueKey('bar-${c.id}'),
                                    tone: bar.tone,
                                    share: bar.share,
                                  ),
                          ),
                        ),
                      SizedBox(
                        width:
                            w.assigned -
                            (w.bar > 0 && months.isEmpty ? w.bar + _barGap : 0),
                        child: _WhyTwo(
                          key: ValueKey('for-months-${c.id}'),
                          months: months,
                          currency: widget.currency,
                          child: _AssignField(
                            key: ValueKey('assigned-${c.id}'),
                            amount:
                                line.assigned +
                                line.nextAssigned -
                                (widget.paidAssigned ?? 0),
                            asked: compactBill ? null : widget.asked,
                            paydayGap: widget.paydayGap,
                            splitFunding: widget.splitFunding,
                            color: compactBill
                                ? Mid.ink
                                : line.assigned + line.nextAssigned == 0 &&
                                      widget.shortBy <= 0
                                ? Mid.ink3
                                : toneColor(widget.tone, over: widget.short),
                            shortBy: widget.shortBy,
                            room: widget.room,
                            accountLimit: widget.accountLimit,
                            cover: widget.cover,
                            fix: fix,
                            currency: widget.currency,
                            editing: widget.editing,
                            onEdit: widget.onEdit,
                            onDone: widget.onAssign,
                            planText: planText,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: w.spent,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: widget.paidAssigned != null
                              ? Text('—', style: onest(14.5, color: Mid.ink3))
                              : _SpentAmount(
                                  line.spent,
                                  key: ValueKey('spent-${c.id}'),
                                  currency: widget.currency,
                                  onTap: widget.onShowRows,
                                ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 12),
                    Hoverable(
                      key: ValueKey('category-menu-${c.id}'),
                      focusNode: widget.menuFocus,
                      onTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
                      builder: (hover) => Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: hover ? Mid.raised : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 18,
                          color: hover || _hover ? Mid.ink2 : Mid.ink3,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// How much of a payment being saved for is ready, of the whole of it.
/// [unpaid]: the row stands on an earlier payment not paid yet, due then,
/// and [ready] is what the category holds.
typedef _Ready = shared.RowReady;

/// A category's name, and after it what its amounts can't say, on one line
/// (#483): a warning, or that a payment is late, skipped or paid. When there
/// isn't room for all of it, the lowest `rank` stays. A long name is cut,
/// never wrapped, and the note the person wrote is a mark after it; each
/// says the whole of itself when pointed at.
class _NameAndSpot extends StatelessWidget {
  const _NameAndSpot({
    required this.category,
    required this.planText,
    required this.said,
  });

  final AccountInfo category;

  /// The plan's whole sentence.
  final String? planText;
  final List<_Said> said;

  static const _noteMark = 20.0;

  @override
  Widget build(BuildContext context) {
    final c = category;
    // The emoji is drawn in its own spot before this (#486).
    final words = splitEmoji(c.name).rest;
    final scaler = MediaQuery.textScalerOf(context);
    // Measured as a Text draws it: over the page's own text style, whose
    // spacing a bare style would leave out, and the name came out cut.
    final base = DefaultTextStyle.of(context).style;
    double wide(String text, TextStyle style) => (TextPainter(
      text: TextSpan(text: text, style: base.merge(style)),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout()).width.ceilToDouble();
    final nameStyle = onest(14.5);

    Widget say(_Said s) {
      Text text(bool hover) => Text(
        s.text,
        key: s.onTap == null ? s.key : null,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: s.style.copyWith(
          decoration: hover ? TextDecoration.underline : null,
          decorationColor: s.style.color,
        ),
      );
      final Widget words = s.onTap == null
          ? text(false)
          : Hoverable(key: s.key, onTap: s.onTap, builder: text);
      final tip = s.tip;
      return tip == null || tip.isEmpty
          ? words
          : Tooltip(
              message: tip,
              waitDuration: const Duration(milliseconds: 400),
              child: words,
            );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final note = c.note;
        final nameWide =
            wide(words, nameStyle) + 1 + (note == null ? 0 : _noteMark);
        // The name gives up at most half of the room to what's said.
        final byRank = [for (final (i, s) in said.indexed) (i, s)]
          ..sort(
            (a, b) => a.$2.rank != b.$2.rank
                ? a.$2.rank.compareTo(b.$2.rank)
                : a.$1.compareTo(b.$1),
          );
        const gap = 10.0;
        final room = width - (nameWide < width / 2 ? nameWide : width / 2);
        final kept = <int>{};
        var used = 0.0;
        for (final (i, s) in byRank) {
          final need = wide(s.text, s.style) + 1 + gap;
          if (used + need <= room) {
            kept.add(i);
            used += need;
          }
        }
        // Not even one fits: the most needed shows anyway, cut, with its
        // sentence when pointed at.
        final squeezed = kept.isEmpty && byRank.isNotEmpty;
        if (squeezed) {
          kept.add(byRank.first.$1);
          used = room;
        }
        final cell = (width - used).clamp(0.0, nameWide);
        final cut = nameWide > cell + 0.5;
        // Pointed at, the name says what was cut, and the plan when
        // nothing on the row carries it.
        final carried = said.indexed.any(
          (x) =>
              kept.contains(x.$1) &&
              (x.$2.tip ?? '').contains(planText ?? '\u0000'),
        );
        final nameTip = [
          if (cut) words,
          if (planText != null && !carried) planText!,
        ].join('\n');
        final name = Text(
          words,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: nameStyle,
        );
        return Row(
          children: [
            SizedBox(
              width: cell,
              child: Row(
                children: [
                  Flexible(
                    child: nameTip.isEmpty
                        ? name
                        : Tooltip(
                            key: ValueKey('name-says-${c.id}'),
                            message: nameTip,
                            waitDuration: const Duration(milliseconds: 600),
                            child: name,
                          ),
                  ),
                  // What they wrote about it (#100): a mark, and the
                  // whole of it when pointed at.
                  if (note != null) ...[
                    const SizedBox(width: 6),
                    Tooltip(
                      message: note,
                      waitDuration: const Duration(milliseconds: 300),
                      child: Icon(
                        Icons.sticky_note_2_outlined,
                        key: ValueKey('category-note-${c.id}'),
                        size: 14,
                        color: Mid.ink3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            for (final i in kept.toList()..sort()) ...[
              const SizedBox(width: gap),
              // Each has the room it was measured for; only one that
              // doesn't fit gives way.
              squeezed ? Flexible(child: say(said[i])) : say(said[i]),
            ],
          ],
        );
      },
    );
  }
}

/// What a gold amount says when it's pointed at (#856, the owner's words):
/// beside it, in the gap between the two columns, so it covers neither the
/// row under it nor an amount. [after] it for what's saved, before it for
/// Assigned.
class _GoldSays extends StatelessWidget {
  const _GoldSays({
    required this.words,
    required this.after,
    required this.child,
  });
  final String words;
  final bool after;
  final Widget child;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: words,
    waitDuration: const Duration(milliseconds: 250),
    constraints: const BoxConstraints(maxWidth: 196),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    textStyle: onest(13, weight: 600, height: 1.4, color: Mid.ink),
    decoration: BoxDecoration(
      color: Mid.raised,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Mid.rule),
    ),
    positionDelegate: (at) {
      final side = at.targetSize.width / 2 + 10;
      final x = after
          ? at.target.dx + side
          : at.target.dx - side - at.tooltipSize.width;
      final y = at.target.dy - at.tooltipSize.height / 2;
      double within(double v, double most) => v.clamp(8.0, max(8.0, most - 8));
      return Offset(
        within(x, at.overlaySize.width - at.tooltipSize.width),
        within(y, at.overlaySize.height - at.tooltipSize.height),
      );
    },
    child: child,
  );
}

/// An amount a click does something with: outlined while pointed at, and
/// pulled right by its padding and edge, so it still ends where the ones
/// above and below it do.
class _Outlined extends StatelessWidget {
  const _Outlined({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    transform: Matrix4.translationValues(9, 0, 0),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      border: Border.all(
        color: on ? Mid.ink2.withValues(alpha: 0.4) : Colors.transparent,
      ),
    ),
    child: child,
  );
}

/// A category's Left, with what is said about it when it's pointed at.
class _LeftSays extends StatelessWidget {
  const _LeftSays({
    super.key,
    required this.category,
    required this.child,
    this.says,
  });

  /// A sentence about this Left: spent ahead by a paycheck, which its
  /// month covers (#468); a bill's money, and what it is put aside for
  /// (#482). Null, there's nothing to say.
  final String? says;
  final AccountInfo category;
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (says) {
    final says? => Tooltip(
      key: ValueKey('left-says-${category.id}'),
      message: says,
      waitDuration: const Duration(milliseconds: 400),
      child: child,
    ),
    null => child,
  };
}

/// A category's menu: Edit, where everything about it is, and Delete.
List<Widget> _categoryMenu(
  Words t, {
  required VoidCallback onEdit,
  required VoidCallback? onDelete,
}) {
  return [
    _menuItem(t.planEdit, 'category-edit', onEdit),
    if (onDelete != null)
      _menuItem(
        t.planDeleteMenu,
        'category-delete',
        onDelete,
        color: Mid.coral,
      ),
  ];
}

/// One item of a Budget row's right-click menu: a category's or a
/// regular income's.
Widget _menuItem(
  String label,
  String key,
  VoidCallback onTap, {
  Color? color,
}) => MenuItemButton(
  key: ValueKey(key),
  onPressed: onTap,
  style: ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(160, 34)),
    overlayColor: WidgetStatePropertyAll(Mid.blueWash),
  ),
  child: Text(label, style: onest(13, color: color ?? Mid.ink2)),
);

/// What Add did in the New category window: made the category, opened
/// the one already called that, or nothing (the window stays as it was).
enum _Added { made, opened, none }

/// The id a category not made yet has in its window: never a real one.
const _newCategoryId = -1;

/// The New category window (owner, 2026-10-22, #237): everything a new
/// category can have, asked as its Edit asks it, and Add another to set up
/// several in one go. Esc, Cancel or a click outside close it; what was
/// added stays.
class _NewCategoryWindow extends StatefulWidget {
  const _NewCategoryWindow({
    required this.data,
    required this.period,
    required this.today,
    required this.currencies,
    required this.currency,
    required this.nameNote,
    required this.onAdd,
    this.name = '',
    this.offerAnother = true,
    this.paidFrom,
    this.startType,
  });

  /// The type card each one opens on; null for the usual first.
  final CategoryType? startType;

  /// The name it starts with: what was typed in the entry row's Category.
  final String name;

  /// Its Paid from to begin with: the account of the row it's made from.
  final int? paidFrom;

  /// Add another beside Add: on the Budget page, not from a row, which
  /// takes the one category.
  final bool offerAnother;

  /// The ledger as it is now: after an Add, with that category in it.
  final LedgerData Function() data;
  final BudgetSpan period;
  final DateTime today;
  final List<Currency> currencies;

  /// The currency it starts in.
  final Currency currency;
  final ({String text, bool blocks})? Function(String name) nameNote;
  final Future<_Added> Function(_CategoryEdit) onAdd;

  @override
  State<_NewCategoryWindow> createState() => _NewCategoryWindowState();
}

class _NewCategoryWindowState extends State<_NewCategoryWindow> {
  /// What Add another has made so far: the only sign of it, since the
  /// window stays open.
  final _added = <String>[];

  /// Kept from one to the next: chosen, not guessed. Everything else
  /// starts over, so a bill's Yes doesn't carry into Food unseen.
  late Currency _currency = widget.currency;
  late int? _paidFrom = widget.paidFrom;

  /// Each Add another starts a fresh form.
  int _round = 0;

  Future<bool> _add(_CategoryEdit e, {required bool another}) async {
    final added = await widget.onAdd(e);
    if (!mounted || added == _Added.none) return false;
    if (added == _Added.opened || !another) {
      Navigator.of(context).pop();
      return true;
    }
    setState(() {
      _added.add(e.name);
      _currency = e.currency;
      _paidFrom = e.paidFrom;
      _round++;
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Dialog(
      // A shade off the row inside it, which is drawn as it will read.
      backgroundColor: Mid.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.phoneNewCategoryTitle, style: onest(20, weight: 700)),
              if (_added.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    t.planNewAdded(_added.join(' · ')),
                    key: const ValueKey('new-category-added'),
                    style: onest(12.5, color: Mid.ink2),
                  ),
                ),
              const SizedBox(height: 18),
              _CategoryEditor(
                key: ValueKey('new-category-$_round'),
                category: AccountInfo(
                  id: _newCategoryId,
                  name: _round == 0 ? widget.name : '',
                  type: AccountType.expense,
                  currency: _currency,
                ),
                data: widget.data(),
                period: widget.period,
                today: widget.today,
                assigned: 0,
                holds: null,
                currencies: widget.currencies,
                usage: null,
                atPlan: false,
                onSave: (_) {},
                onCancel: () => Navigator.of(context).pop(),
                onArchive: () {},
                onShowAllRows: () {},
                onAdd: _add,
                offerAnother: widget.offerAnother,
                nameNote: widget.nameNote,
                paidFrom: _paidFrom,
                startType: widget.startType,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Deleting a category with rows: they need somewhere to go, so the dialog
/// asks where, and says how many move. Opened from a rename onto another
/// category's name, it's the same merge with that one already picked.
typedef _ClearWrites =
    Map<BudgetSpan, Map<int, List<({DateTime date, int amount})>>>;

/// Existing ledgers may have both installments dated in the funding
/// month. Split those rows in memory for the dialog. Only a confirmed
/// clear writes the affected categories, with their original dates in Undo.
({LedgerData data, _ClearWrites writes}) _splitEarlierBills(
  LedgerData data,
  Budget budget,
  BudgetSpan period,
) {
  final writes = <BudgetSpan, Map<int, List<({DateTime date, int amount})>>>{};
  for (final MapEntry(key: id, value: l) in budget.lines.entries) {
    if (l.carriedBill <= 0) continue;
    final next = budgetPeriod(l.nextBill!.start, null);
    var take = l.carriedBill;
    final rows = data.budgetAmounts.where((b) => b.categoryId == id).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final current = <({DateTime date, int amount})>[];
    final future = <DateTime, int>{next.start: take};
    for (final b in rows) {
      if (!b.date.isBefore(period.start) && !b.date.isAfter(period.end)) {
        final part = min(take, max(0, b.amount));
        take -= part;
        if (part != b.amount) {
          current.add((date: b.date, amount: b.amount - part));
        }
      } else if (!b.date.isBefore(next.start) && !b.date.isAfter(next.end)) {
        future[b.date] = (future[b.date] ?? 0) + b.amount;
      }
    }
    (writes[period] ??= {})[id] = current;
    (writes[next] ??= {})[id] = [
      for (final e in future.entries) (date: e.key, amount: e.value),
    ];
  }
  for (final e in writes.entries) {
    data = data
        .withoutAmounts(e.value.keys.toSet(), e.key.start, e.key.end)
        .withAmounts([
          for (final row in e.value.entries)
            for (final b in row.value)
              BudgetAmount(categoryId: row.key, date: b.date, amount: b.amount),
        ]);
  }
  return (data: data, writes: writes);
}

/// What clearing [clears]' Assigned in [period] would do, worked out on
/// the ledger without those amounts, so the window says what the page
/// will (budget review: an overspent category's Assigned was covering
/// what it spent, and doesn't come back to Not assigned).
typedef _ClearSums = ({
  int total,
  int count,
  int freed,
  List<({String name, int before, int after})> short,
  List<({String name, DateTime due})> bills,
  ({String period, int amount})? later,
  int safetyNet,
});

_ClearSums _clearSums(
  Words t,
  LedgerData data,
  BudgetSpan period,
  List<AccountInfo> clears,
  Currency currency,
  Set<int> saved, {
  required DateTime today,
}) {
  final ids = {for (final c in clears) c.id};
  final after = data.withoutAmounts(ids, period.start, period.end);
  Budget of(LedgerData d, BudgetSpan p) =>
      Budget.of(d, start: p.start, end: p.end, today: today);
  final b0 = of(data, period), b1 = of(after, period);
  int free(Budget b) =>
      b.pools.where((p) => p.currency == currency).firstOrNull?.notAssigned ??
      0;
  final short = <({String name, int before, int after})>[];
  final bills = <({String name, DateTime due})>[];
  var total = 0;
  for (final c in clears) {
    final was = b0.lines[c.id]!, now = b1.lines[c.id]!;
    total += was.assigned;
    if (now.left < 0) {
      short.add((name: c.name, before: was.left, after: now.left));
    }
    // A bill due before the period ends, not paid yet, loses what was
    // set aside for it: "will rent bounce?" (budget review).
    final plan = was.plan;
    if (plan != null &&
        plan.plan.kind == PlanKind.byDate &&
        was.paidOn == null &&
        plan.due != null &&
        !plan.due!.isAfter(period.end) &&
        now.left < was.left &&
        now.left >= 0) {
      bills.add((name: c.name, due: plan.due!));
    }
  }
  // An earlier period: what carried from it into today's goes too.
  ({String period, int amount})? later;
  final current = budgetPeriod(today, data.periodSchedule);
  if (period.end.isBefore(current.start)) {
    final c0 = of(data, current), c1 = of(after, current);
    var less = 0;
    for (final id in ids) {
      less += (c0.lines[id]?.left ?? 0) - (c1.lines[id]?.left ?? 0);
    }
    if (less > 0) {
      later = (
        period: current.label == payPeriodLabel
            ? ''
            : monthName(t, current.start.month),
        amount: less,
      );
    }
  }
  var safetyNet = 0;
  for (final id in saved) {
    final l = b0.lines[id];
    if (l != null && l.currency == currency) safetyNet += l.assigned;
  }
  return (
    total: total,
    count: clears.length,
    freed: free(b1) - free(b0),
    short: short,
    bills: bills,
    later: later,
    safetyNet: safetyNet,
  );
}

/// "Clear October's Assigned?" (#100): what comes out, where it goes, and
/// what that leaves short, in real amounts, before it's done. It has undo.
class _ClearAssignedWindow extends StatelessWidget {
  const _ClearAssignedWindow({
    required this.sums,
    required this.keep,
    required this.month,
    required this.currency,
  });

  final _ClearSums sums;
  final List<String> keep;

  /// The month's name; null for a pay period.
  final String? month;
  final Currency currency;

  /// How many short ones are named before "and 3 more".
  static const _named = 6;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final month = this.month;
    final s = sums;
    String money(int v) => formatMoney(v, currency: currency);
    final covering = s.total - s.freed;
    Widget line(String text, {Key? key, Color? color}) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        text,
        key: key,
        style: onest(13.5, color: color, tabular: true),
      ),
    );
    Widget item(String name, String amount, {Key? key, Color? color}) =>
        Padding(
          padding: const EdgeInsets.only(left: 12, top: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(13.5),
                ),
              ),
              Text(
                amount,
                key: key,
                style: onest(13.5, color: color, tabular: true),
              ),
            ],
          ),
        );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): () =>
            Navigator.of(context).pop(true),
      },
      child: Dialog(
        backgroundColor: Mid.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Mid.rule),
        ),
        child: SizedBox(
          width: 500,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Focus(
              autofocus: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    month == null
                        ? t.planClearPayTitle
                        : t.planClearMonthTitle(month),
                    style: onest(17, weight: 600, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 4),
                  line(
                    t.planClearBody(money(s.total), s.count),
                    key: const ValueKey('clear-assigned-body'),
                  ),
                  for (final text in keep) line(text),
                  // Where it goes: all of it to Not assigned, or only part
                  // when some was covering what was already spent.
                  if (covering > 0)
                    line(
                      t.planClearPart(money(s.freed), money(covering)),
                      key: const ValueKey('clear-assigned-part'),
                    )
                  else
                    line(t.planClearBack),
                  if (s.later case final later?)
                    line(
                      later.period.isEmpty
                          ? t.planClearLaterPay(money(later.amount))
                          : t.planClearLaterMonth(
                              later.period,
                              money(later.amount),
                            ),
                      key: const ValueKey('clear-assigned-later'),
                    ),
                  if (s.short.isNotEmpty) ...[
                    line(
                      month == null
                          ? t.planClearShortPay
                          : t.planClearShortMonth(month),
                    ),
                    // Red for a shortfall, with its minus; one already
                    // short says from what to what.
                    for (final x in s.short.take(_named))
                      item(
                        x.name,
                        x.before < 0
                            ? t.planClearFromTo(money(x.before), money(x.after))
                            : money(x.after),
                        key: ValueKey('clear-short-${x.name}'),
                        color: Mid.coral,
                      ),
                    if (s.short.length > _named)
                      Padding(
                        padding: const EdgeInsets.only(left: 12, top: 4),
                        child: Text(
                          t.planClearMore(s.short.length - _named),
                          style: onest(13.5, color: Mid.ink2),
                        ),
                      ),
                  ],
                  if (s.bills.isNotEmpty) ...[
                    line(t.planClearBills),
                    for (final b in s.bills)
                      item(
                        b.name,
                        t.phoneDue(sayDate(t, b.due)),
                        key: ValueKey('clear-bill-${b.name}'),
                      ),
                  ],
                  if (s.safetyNet != 0)
                    line(
                      t.planClearSafetyNet(money(s.safetyNet)),
                      key: const ValueKey('clear-assigned-safety'),
                      color: Mid.ink2,
                    ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      BarButton(
                        key: const ValueKey('clear-assigned-cancel'),
                        label: t.planCancel,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      _PrimaryButton(
                        key: const ValueKey('clear-assigned-confirm'),
                        label: t.planClear,
                        icon: Icons.check_rounded,
                        tooltip: 'Enter',
                        onTap: () => Navigator.of(context).pop(true),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeleteCategoryDialog extends StatefulWidget {
  const _DeleteCategoryDialog({
    required this.category,
    required this.usage,
    required this.rows,
    required this.targets,
    this.into,
  });
  final AccountInfo category;
  final CategoryUsage? usage;

  /// Its rows as the database counts them: more than [usage] says when
  /// rows came in (another computer's) since the page was drawn.
  final int rows;
  final List<AccountInfo> targets;
  final AccountInfo? into;

  @override
  State<_DeleteCategoryDialog> createState() => _DeleteCategoryDialogState();
}

class _DeleteCategoryDialogState extends State<_DeleteCategoryDialog> {
  // A default, not a required choice (owner, 2026-09-18): the rows wait
  // in Not categorized unless another is picked (#163).
  late AccountInfo? _into =
      widget.into ?? widget.targets.where(isUncategorized).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = widget.category;
    final posted = widget.usage?.rows ?? 0;
    final scheduled = widget.usage?.scheduled ?? 0;
    final n = posted + scheduled;
    final merging = widget.into != null;
    final into = _into;
    final targets = widget.targets;
    final lines = [
      if (n == 0)
        widget.rows == 0 ? t.planNothingFiled : t.planRowsFiled(widget.rows)
      else if (scheduled == 0)
        t.planRowsFiled(n)
      else
        t.planRowsFiledScheduled(n, scheduled),
    ];
    // Into Income the rows count as money coming in, and a scheduled one
    // can end a forecast.
    final kindNote = into == null || !into.isIncome || n == 0
        ? null
        : scheduled == 0
        ? t.planIntoIncome(into.name)
        : t.planIntoIncomeScheduled(into.name);
    return Dialog(
      backgroundColor: Mid.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Mid.coral.withValues(alpha: 0.5)),
      ),
      child: SizedBox(
        width: 480,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                merging
                    ? t.planMergeTitle(c.name, widget.into!.name)
                    : t.planDeleteTitle(c.name),
                style: onest(
                  17,
                  weight: 600,
                  letterSpacing: -0.2,
                  color: Mid.coral,
                ),
              ),
              const SizedBox(height: 14),
              for (final l in lines) Text(l, style: onest(13.5)),
              const SizedBox(height: 10),
              if (targets.isEmpty)
                Text(
                  t.planNoOtherCategory,
                  style: onest(13.5, color: Mid.coral),
                )
              else if (!merging)
                CategoryMenu(
                  categories: targets,
                  current: into?.name,
                  typeToFind: true,
                  onPicked: (t) => setState(() => _into = t),
                  builder: (open, toggle) => BarButton(
                    key: const ValueKey('delete-category-into'),
                    label: into?.name ?? t.planPickCategory,
                    trailing: Icons.expand_more_rounded,
                    active: open,
                    onTap: toggle,
                  ),
                ),
              if (kindNote != null) ...[
                const SizedBox(height: 10),
                Text(kindNote, style: onest(13, color: Mid.note)),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  BarButton(
                    key: const ValueKey('warning-cancel'),
                    label: t.planCancel,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Material(
                    key: const ValueKey('warning-confirm'),
                    color: into == null
                        ? Mid.coral.withValues(alpha: 0.25)
                        : Mid.coral,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: into == null
                          ? null
                          : () => Navigator.of(context).pop(into),
                      borderRadius: BorderRadius.circular(8),
                      hoverColor: Colors.white.withValues(alpha: 0.14),
                      child: Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        child: Text(
                          into == null
                              ? t.planDeleteButton(c.name)
                              : merging
                              ? t.planMergeButton(into.name)
                              : t.planMoveAndDelete(into.name),
                          style: onest(
                            13,
                            weight: 600,
                            color: into == null
                                ? Mid.coral.withValues(alpha: 0.6)
                                : Mid.onAccent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An overspent category when nothing is left to assign (owner, 2026-12-26):
/// how much it is overspent, and what is left to assign, below zero while
/// over-allocated.
typedef _Cover = ({int overspent, int left});

/// A category's Put in: the amount, and a field in its place while typing.
/// Enter or leaving the field saves, Tab saves and goes to the next
/// category, Esc cancels. Sums work, as in the entry row (`300000+50000`).
/// On a gold row, nothing typed yet, Tab goes to the Assign button first.
class _AssignField extends StatefulWidget {
  const _AssignField({
    super.key,
    required this.amount,
    required this.currency,
    required this.editing,
    required this.onEdit,
    required this.onDone,
    required this.color,
    this.asked,
    this.paydayGap,
    this.splitFunding = false,
    this.shortBy = 0,
    this.room,
    this.accountLimit,
    this.cover,
    this.fix,
    this.planText,
  });
  final int amount;

  /// Same gap as the section meter. Null outside its funding window.
  final int? paydayGap;
  final bool splitFunding;

  /// Green, gold or quiet, as the row's plan has it (#856).
  final Color color;

  /// What this period was to assign: "₮100,000 of ₮217,700".
  final int? asked;

  /// How far short of [asked] it is, with [fix] the sentence that says so.
  /// While it's typed in, both are under the field, with a button that
  /// assigns the rest.
  final int shortBy;
  final String? fix;

  /// The most the button gives, so that it never over-allocates; null, all
  /// of [shortBy] (#858).
  final AssignRoom? room;
  final String? accountLimit;

  /// Overspent with nothing left to assign: the button covers it, and says
  /// so, in place of [fix].
  final _Cover? cover;

  final Currency currency;
  final bool editing;
  final VoidCallback onEdit;

  /// The plan's sentence, said when the amount is pointed at.
  final String? planText;

  /// [next] is 1 for the row after, -1 for the row before, 0 to stay.
  final void Function(int? amount, {required int next}) onDone;

  @override
  State<_AssignField> createState() => _AssignFieldState();
}

class _AssignFieldState extends State<_AssignField> {
  TextEditingController? _text;
  final _focus = FocusNode(debugLabel: 'put-in');

  /// The button under the field. Tab goes to it, and on to the next row.
  final _button = FocusNode(debugLabel: 'assign-rest');
  var _under = OverlayPortalController();
  final _link = LayerLink();

  /// Under the field, or over it when the window ends too soon.
  bool _above = false;

  /// The amount shown, as a Tab stop: Enter or Esc gives focus back to it,
  /// not to the top of the window (#163).
  final _cell = FocusNode(debugLabel: 'assigned');
  bool _wrong = false;

  /// Ended by a key already: losing focus afterwards mustn't end it again.
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_left);
    _button.addListener(_left);
    if (widget.editing) _open();
  }

  @override
  void didUpdateWidget(_AssignField old) {
    super.didUpdateWidget(old);
    if (widget.editing && _text == null) _open();
    if (!widget.editing && _text != null) {
      // Closed from outside (an arrow, Back to today) mid-typing: what was
      // typed is kept, as clicking away would.
      final typed = _text!.text.trim();
      final amount = typed.isEmpty ? 0 : parseAmount(typed, widget.currency);
      if (!_done && _changed && amount != null && amount != widget.amount) {
        _done = true;
        // The old callback: the page may already show another period.
        final done = old.onDone;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => done(amount, next: 0),
        );
      }
      _close();
    }
  }

  @override
  void dispose() {
    _text?.dispose();
    _focus.dispose();
    _button.dispose();
    _cell.dispose();
    super.dispose();
  }

  /// Focus left both the field and its button: what's typed is kept.
  void _left() {
    if (_focus.hasFocus || _button.hasFocus) return;
    if (_text != null && !_done) _finish(next: 0);
  }

  /// What the button gives: the rest of what the plan asks, as far as
  /// there is money for it (#858).
  int get _give => min(widget.shortBy, widget.room?.most ?? widget.shortBy);

  /// The button is there to go to.
  bool get _offers => widget.fix != null && _give > 0 && _under.isShowing;

  /// What the field opened with. Left as it was, it saves nothing: the
  /// amount may have changed under it since (⌘Z from the button).
  String _opened = '';
  bool get _changed => _text?.text != _opened;

  void _open() {
    final a = widget.amount;
    final shown = _opened = a == 0
        ? ''
        : '${a < 0 ? '-' : ''}${typedAmount(a, widget.currency)}';
    _text = TextEditingController(text: shown)
      ..selection = TextSelection(baseOffset: 0, extentOffset: shown.length);
    _done = false;
    _wrong = false;
    // A new one each time: closing happens in a build, where one can't be
    // hidden, and it goes with the field.
    _under = OverlayPortalController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      if (widget.fix == null || _text == null) return;
      final box = context.findRenderObject();
      final foot = box is RenderBox && box.hasSize
          ? box.localToGlobal(Offset(0, box.size.height)).dy
          : 0.0;
      setState(
        () => _above = foot + _underRoom > MediaQuery.sizeOf(context).height,
      );
      _under.show();
    });
  }

  /// What the sentence and its button need under the field.
  static const _underRoom = 150.0;

  /// [_give], on top of what is assigned now.
  void _assignRest() {
    _done = true;
    widget.onDone(widget.amount + _give, next: 0);
    _focusCell();
  }

  /// Under the field while it's typed in: what a gold amount says, and the
  /// button that does it. A click here isn't a click away from the field.
  Widget _rest(BuildContext context) {
    final t = context.t;
    final limit = switch (widget.room) {
      final room?
          when widget.shortBy > room.most && widget.accountLimit != null =>
        widget.accountLimit,
      final room? => assignLimitSays(
        t,
        rest: widget.shortBy,
        room: room,
        currency: widget.currency,
      ),
      null => null,
    };
    return CompositedTransformFollower(
      link: _link,
      showWhenUnlinked: false,
      targetAnchor: _above ? Alignment.topRight : Alignment.bottomRight,
      followerAnchor: _above ? Alignment.bottomRight : Alignment.topRight,
      offset: Offset(0, _above ? -6 : 6),
      child: Align(
        alignment: _above ? Alignment.bottomRight : Alignment.topRight,
        child: TextFieldTapRegion(
          // The field hears a click away only while it has focus itself.
          onTapOutside: (_) {
            if (_button.hasFocus) _button.unfocus();
          },
          child: Container(
            key: const ValueKey('assign-more'),
            constraints: BoxConstraints(
              maxWidth: widget.cover == null ? 260 : 360,
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: Mid.raised,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Mid.rule),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66000000),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: widget.cover != null
                ? _covers(t, widget.cover!)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        widget.fix!,
                        textAlign: TextAlign.right,
                        style: onest(13, weight: 600, height: 1.4),
                      ),
                      if (limit != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            limit,
                            key: const ValueKey('assign-limit'),
                            textAlign: TextAlign.right,
                            style: onest(
                              13,
                              weight: 600,
                              height: 1.4,
                              color: Mid.gold,
                            ),
                          ),
                        ),
                      if (_give > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: _assignButton(t, up: _give == widget.shortBy),
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// On an overspent row with nothing left to assign: the button, and what
  /// it does.
  Widget _covers(Words t, _Cover cover) {
    final says = coverSays(
      t,
      give: _give,
      overspent: cover.overspent,
      left: cover.left,
      currency: widget.currency,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _assignButton(t, up: _give >= cover.overspent),
        if (says != null)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              says,
              key: const ValueKey('cover-says'),
              textAlign: TextAlign.center,
              style: onest(12.5, height: 1.4, color: Mid.ink2),
            ),
          ),
      ],
    );
  }

  /// The button that assigns [_give], rounded [up] when that is all of what
  /// is asked, not what there is.
  Widget _assignButton(Words t, {required bool up}) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): _cancel,
      const SingleActivator(LogicalKeyboardKey.tab): () => _finish(next: 1),
      const SingleActivator(LogicalKeyboardKey.tab, shift: true):
          _focus.requestFocus,
    },
    child: Hoverable(
      key: const ValueKey('assign-rest'),
      focusNode: _button,
      onTap: _assignRest,
      builder: (hover) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: hover ? Color.lerp(Mid.blue, Mid.ink, 0.15) : Mid.blue,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          t.budgetAssignButton(
            formatGlance(_give, up: up, currency: widget.currency),
          ),
          textAlign: TextAlign.center,
          style: onest(13.5, weight: 600, color: Mid.onAccent),
        ),
      ),
    ),
  );

  void _close() {
    final c = _text;
    _text = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => c?.dispose());
  }

  /// After the parent's own keys-back, so this wins.
  void _focusCell() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _cell.requestFocus();
  });

  void _finish({required int next, bool back = false}) {
    final typed = _text?.text.trim() ?? '';
    // Emptied: nothing goes in.
    final amount = typed.isEmpty ? 0 : parseAmount(typed, widget.currency);
    if (amount == null) {
      // Not an amount: stay, outlined, so the typing isn't lost.
      setState(() => _wrong = true);
      _focus.requestFocus();
      return;
    }
    _done = true;
    widget.onDone(_changed ? amount : null, next: next);
    if (back) _focusCell();
  }

  void _cancel() {
    _done = true;
    widget.onDone(null, next: 0);
    _focusCell();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final text = _text;
    if (text != null) {
      return OverlayPortal(
        controller: _under,
        overlayChildBuilder: (context) =>
            widget.fix == null ? const SizedBox.shrink() : _rest(context),
        child: CompositedTransformTarget(
          link: _link,
          child: SizedBox(
            width: _amountWidth - 8,
            height: 30,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): _cancel,
                // To the button under the field first, while it's there.
                const SingleActivator(LogicalKeyboardKey.tab): () =>
                    _offers ? _button.requestFocus() : _finish(next: 1),
                const SingleActivator(
                  LogicalKeyboardKey.tab,
                  shift: true,
                ): () =>
                    _finish(next: -1),
              },
              child: TextField(
                key: const ValueKey('assign-field'),
                controller: text,
                inputFormatters: [GroupedAmount(widget.currency)],
                focusNode: _focus,
                textAlign: TextAlign.right,
                style: onest(13.5, tabular: true),
                onChanged: (_) {
                  if (_wrong) setState(() => _wrong = false);
                  // They're typing their own amount: the button, which
                  // would throw it away, goes.
                  if (_under.isShowing) _under.hide();
                },
                onSubmitted: (_) => _finish(next: 0, back: true),
                decoration: _fieldDecoration(wrong: _wrong).copyWith(
                  prefixText: widget.currency.prefix,
                  prefixStyle: onest(13.5, color: Mid.ink3),
                ),
              ),
            ),
          ),
        ),
      );
    }
    final asked = widget.asked;
    final gap = widget.paydayGap;
    final monthly = asked != null && widget.amount >= asked;
    final figure = Text.rich(
      asked == null
          ? TextSpan(
              text: formatGlance(widget.amount, currency: widget.currency),
              style: onest(14.5, color: widget.color, tabular: true),
            )
          : twoAmounts(
              t.planFundOf,
              first: formatGlance(widget.amount, currency: widget.currency),
              second: formatGlance(
                asked,
                // A cent rounded two ways would read as short.
                up: widget.amount < asked,
                currency: widget.currency,
              ),
              size: 14.5,
              color: widget.color,
            ),
      maxLines: 1,
      softWrap: false,
    );
    Widget checked(Widget child) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        child,
        const SizedBox(width: 4),
        Icon(Icons.check_rounded, size: 16, color: Mid.green),
      ],
    );
    // Keep a fully assigned month on one line unless the next month's
    // reserve is still short. Both lines open the same assignment editor.
    final cell = Hoverable(
      focusNode: _cell,
      onTap: widget.onEdit,
      builder: (hover) => _Outlined(
        on: hover,
        child: gap == null
            ? Shrink(figure)
            : (monthly || widget.splitFunding) && gap == 0
            ? Shrink(checked(figure))
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Shrink(figure),
                  Shrink(
                    gap == 0
                        ? checked(
                            Text(
                              t.budgetThroughPayday,
                              style: onest(12.5, color: Mid.green, weight: 600),
                            ),
                          )
                        : Text(
                            (widget.splitFunding
                                ? t.budgetBillNeeded
                                : t.budgetShortThroughPayday)(
                              formatGlance(
                                gap,
                                up: true,
                                currency: widget.currency,
                              ),
                            ),
                            style: onest(
                              12.5,
                              color: Mid.gold,
                              weight: 600,
                              tabular: true,
                            ),
                            maxLines: 1,
                            softWrap: false,
                          ),
                  ),
                ],
              ),
      ),
    );
    if (widget.fix case final fix?) {
      return _GoldSays(words: fix, after: false, child: cell);
    }
    return Tooltip(
      // What the plan asks for, beside where it's typed in.
      message: [?widget.planText, t.planAssignTip].join('\n'),
      waitDuration: const Duration(milliseconds: 600),
      child: cell,
    );
  }
}

/// The note after the first amount lands in a period already under
/// way: what it counts, and the choice to start in the next period.
class _StartOffer extends StatelessWidget {
  const _StartOffer({
    required this.text,
    required this.later,
    required this.onLater,
    required this.onKeep,
  });
  final String text;
  final String later;
  final VoidCallback onLater;
  final VoidCallback onKeep;

  // In the card beside the sum (#753): the one thing here that's a
  // question, gone once answered.
  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const ValueKey('start-offer'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: onest(13.5, color: Mid.ink2)),
        const SizedBox(height: 10),
        Row(
          children: [
            _PrimaryButton(
              key: const ValueKey('start-later'),
              label: later,
              icon: Icons.arrow_forward_rounded,
              onTap: onLater,
            ),
            const SizedBox(width: 8),
            BarButton(
              key: const ValueKey('start-keep'),
              label: context.t.planStartKeep,
              onTap: onKeep,
            ),
          ],
        ),
      ],
    ),
  );
}

/// A category's currency, picked from a list (owner, 2026-10-02: every
/// currency is to be supported, so a button each won't do).
class _CurrencyMenu extends StatefulWidget {
  const _CurrencyMenu({
    this.controller,
    required this.buttonKey,
    required this.itemPrefix,
    required this.currencies,
    required this.currency,
    required this.onPick,
  });
  final String buttonKey;

  /// The panel it's in closes it on Esc with this.
  final MenuController? controller;

  /// Each choice's key is this and its currency's code.
  final String itemPrefix;
  final List<Currency> currencies;
  final Currency currency;
  final ValueChanged<Currency> onPick;

  @override
  State<_CurrencyMenu> createState() => _CurrencyMenuState();
}

class _CurrencyMenuState extends State<_CurrencyMenu> {
  late final _menu = widget.controller ?? MenuController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode(debugLabel: 'currency-search');
  final _scroll = ScrollController();

  /// A list this long gets a search at its top.
  bool get _searchable => widget.currencies.length > 8;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final q = _search.text.trim().toLowerCase();
    // The long list reads by name, which is what a row leads with; tugrik
    // and dollars, the two the app began with, stay first.
    final listed = !_searchable
        ? widget.currencies
        : [
            for (final c in widget.currencies)
              if (c == Currency.mnt || c == Currency.usd) c,
            ...[
              for (final c in widget.currencies)
                if (c != Currency.mnt && c != Currency.usd) c,
            ]..sort(
              (a, b) => currencyName(
                t,
                a,
              ).toLowerCase().compareTo(currencyName(t, b).toLowerCase()),
            ),
          ];
    final shown = [
      for (final c in listed)
        if (q.isEmpty ||
            c.code.toLowerCase().contains(q) ||
            c.symbol.toLowerCase() == q ||
            currencyName(t, c).toLowerCase().contains(q))
          c,
    ];
    void pick(Currency c) {
      widget.onPick(c);
      _menu.close();
    }

    Widget item(Currency c) => MenuItemButton(
      key: ValueKey('${widget.itemPrefix}${c.code}'),
      closeOnActivate: false,
      // With a box to type in, the pointer crossing a line leaves the
      // cursor in the box.
      requestFocusOnHover: !_searchable,
      onPressed: () => pick(c),
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(260, 34)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        overlayColor: WidgetStatePropertyAll(Mid.blueWash),
      ),
      // Every row the same way: its symbol in a column at the start, its
      // name, its code at the end.
      leadingIcon: SizedBox(
        width: 48,
        child: Text(
          c.symbol,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.visible,
          style: onest(13, color: c == widget.currency ? Mid.ink : Mid.ink2),
        ),
      ),
      trailingIcon: Text(c.code, style: onest(12, color: Mid.ink3)),
      child: Text(
        currencyName(t, c),
        style: onest(13, color: c == widget.currency ? Mid.ink : Mid.ink2),
      ),
    );

    return MenuAnchor(
      controller: _menu,
      style: _menuStyle,
      onOpen: () {
        setState(_search.clear);
        if (_searchable) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _searchFocus.requestFocus();
          });
        }
      },
      onClose: () {
        if (mounted) setState(() {});
      },
      menuChildren: focusFirstOnKeys(
        !_searchable
            ? [for (final c in shown) item(c)]
            : [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
                  child: SizedBox(
                    width: 300,
                    height: 34,
                    child: TextField(
                      key: ValueKey('${widget.buttonKey}-search'),
                      controller: _search,
                      focusNode: _searchFocus,
                      style: onest(13.5),
                      onChanged: (_) => setState(() {}),
                      // Enter takes the first one left.
                      onSubmitted: (_) {
                        if (shown.isNotEmpty) pick(shown.first);
                      },
                      decoration: _fieldDecoration(hint: t.setupCurrencySearch),
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  // Its own: the menu around it scrolls too.
                  child: SingleChildScrollView(
                    controller: _scroll,
                    primary: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final c in shown) item(c),
                        if (shown.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              t.setupCurrencyNoMatch,
                              style: onest(13, color: Mid.ink3),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: BarButton(
          key: ValueKey(widget.buttonKey),
          label: currencyLabel(t, widget.currency),
          trailing: Icons.expand_more_rounded,
          active: _menu.isOpen,
          onTap: () => _menu.isOpen ? _menu.close() : _menu.open(),
        ),
      ),
    );
  }
}

/// A warning on a line: a few words for the row ([short]), the whole
/// sentence for when it's pointed at ([text]), and what a click does.
typedef _LineFlag = ({String text, String short, VoidCallback? onTap});

/// One thing a row says after its name (#483): a few words, with the
/// whole sentence in [tip] for when it's pointed at. [rank] is which is
/// kept when there isn't room for all, lowest first.
typedef _Said = ({
  Key key,
  String text,
  TextStyle style,
  String? tip,
  VoidCallback? onTap,
  int rank,
});

/// What came in under Income: each currency that has any, [main] alone
/// when nothing came.
List<(Currency, int)> _cameIn(Map<Currency, int>? came, Currency main) {
  final lines = [
    for (final c in Currency.values)
      if ((came?[c] ?? 0) != 0) (c, came![c]!),
  ];
  return lines.isEmpty ? [(main, 0)] : lines;
}

/// What a spending line says about its money (rule 28): its Paid from
/// account put away, and rows in the other currency. What its account
/// holds is no longer said here (#461): that is the Ledger's.
List<_LineFlag> _lineFlags(
  Words t,
  LedgerData data,
  AccountInfo c,
  EnvelopeLine line, {
  required bool paidGone,
  required VoidCallback onAccounts,
  required VoidCallback onRows,
  required VoidCallback onAllRows,
}) {
  String money(int v, [Currency? currency]) =>
      formatShort(v, currency: currency ?? c.currency);
  final paid = data.accounts[data.paidFrom[c.id]];
  return [
    // Its account put away: nothing of it is in a forecast until another
    // is picked (warn, don't block).
    if (paidGone && paid != null && (paid.archived || paid.deleted))
      (
        text: paid.deleted
            ? t.planPaidFromDeleted(paid.name)
            : t.planPaidFromGone(paid.name),
        short: paid.deleted
            ? t.planPaidFromDeletedShort
            : t.planPaidFromGoneShort,
        onTap: onAccounts,
      ),
    if (line.otherCurrency case final other? when line.otherRows > 0)
      (
        text: t.planOtherRows(
          line.otherRows,
          money(line.otherAmount, other),
          c.currency.shown,
          other.shown,
        ),
        short: t.planOtherRowsShort(money(line.otherAmount, other)),
        onTap: onAllRows,
      ),
  ];
}

/// Everything about a category, opened under its row (rule 29): its name,
/// its currency and the accounts it uses (rule 28), and its type (the
/// plan, rule 27). Enter or Save keeps all of it in one step, Esc cancels.
/// A line says what the plan comes to before it's saved.
class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({
    super.key,
    required this.category,
    required this.data,
    required this.period,
    required this.today,
    required this.assigned,
    required this.holds,
    required this.currencies,
    required this.usage,
    required this.atPlan,
    required this.onSave,
    required this.onCancel,
    required this.onArchive,
    required this.onShowAllRows,
    this.bills = const [],
    this.loan = false,
    this.onBills,
    this.onAdd,
    this.offerAnother = false,
    this.nameNote,
    this.keep,
    this.paidFrom,
    this.startType,
  });

  /// The type card a new one opens on (#475: the walkthrough's Add a
  /// bill); null for the usual first card.
  final CategoryType? startType;

  /// Where what's typed is kept while the page is left; null in the New
  /// category window, whose answers are its own.
  final _EditDraft? keep;

  /// A new category's Paid from to begin with: the account of the row it's
  /// made from.
  final int? paidFrom;

  /// The category, or for the New category window one not made yet: its
  /// id isn't a real one, and its currency is where the window starts.
  final AccountInfo category;
  final LedgerData data;
  final BudgetSpan period;
  final DateTime today;

  /// What it has assigned this period: where a new plan's amount starts.
  final int assigned;

  /// What the category has left today; null when another period is on
  /// screen, where today's balances would say nothing true.
  final int? holds;

  /// The currencies there are accounts in: the choice shows with both.
  final List<Currency> currencies;

  /// "42 rows · last 09.12 · 1 scheduled": picking it shows every row.
  final String? usage;

  /// Opened from the plan's note: the cursor starts in the plan's amount.
  final bool atPlan;

  /// This period's bills, each a switch (#365): on while it's expected.
  /// Save skips those switched off and brings back those switched on, by
  /// [onBills] (the dates to skip, the dates to bring back).
  final List<({DateTime date, bool skipped})> bills;
  final bool loan;
  final Future<void> Function(List<DateTime> skip, List<DateTime> back)?
  onBills;
  final ValueChanged<_CategoryEdit> onSave;
  final VoidCallback onCancel;
  final VoidCallback onArchive;
  final VoidCallback onShowAllRows;

  /// The New category window (owner, 2026-10-22, #237): Add in place of
  /// Save, and no usage or Archive. Adds [e], and the window closes unless
  /// [another]; false when nothing was made, so the answers stay. Null in
  /// a category's Edit.
  final Future<bool> Function(_CategoryEdit e, {required bool another})? onAdd;

  /// Add another beside Add: on the Budget page, not where a row takes
  /// the one category.
  final bool offerAnother;

  /// What's said under the name as it's typed: it's taken, and what Add
  /// does then. [blocks]: Add can't go ahead with it.
  final ({String text, bool blocks})? Function(String name)? nameNote;

  bool get isNew => onAdd != null;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late final _d = widget.keep ?? _EditDraft(widget.category, widget.today);
  TextEditingController get _name => _d.name;

  /// A bill's switch is on while it's expected: a skipped bill's begins
  /// off, and a flip turns it over (#365).
  bool _expected(({DateTime date, bool skipped}) b) =>
      b.skipped == _d.flips.contains(b.date);

  /// The plan's answers, and what they add up to: the phone's New
  /// category page asks the same.
  PlanAnswers get _p => _d.p;
  final _nameFocus = FocusNode(debugLabel: 'category-name');
  final _amountFocus = FocusNode(debugLabel: 'plan-amount');
  final _dateFocus = FocusNode(debugLabel: 'plan-date');
  final _endFocus = FocusNode(debugLabel: 'plan-end-date');
  final _upToFocus = FocusNode(debugLabel: 'plan-up-to');
  final _datesFocus = FocusNode(debugLabel: 'plan-dates');
  final _day1Focus = FocusNode(debugLabel: 'plan-day1');
  final _onceFocus = FocusNode(debugLabel: 'plan-once');
  final _noteFocus = FocusNode(debugLabel: 'category-note');
  final _newGroupFocus = FocusNode(debugLabel: 'category-new-group');
  final _groupMenu = MenuController();
  final _menus = _HowOftenMenus();
  final _eachMenu = MenuController();

  final _accountsMenu = MenuController();
  final _currencyMenu = MenuController();

  /// Closes a dropdown that's open in the panel: Esc and Enter are its
  /// own before they're the panel's.
  bool _closeMenu() {
    for (final m in [..._menus.all, _accountsMenu, _currencyMenu, _groupMenu]) {
      if (m.isOpen) {
        m.close();
        return true;
      }
    }
    return false;
  }

  /// Holds the keys while no field has them (a choice or an empty part of
  /// the panel was clicked), so Esc still closes and Enter still saves.
  final _panelFocus = FocusNode(debugLabel: 'category-editor');

  /// Around the panel, as the Move box has: Tab goes round its fields and
  /// buttons, not on to the rows under it (#163). [_panelFocus] is the
  /// panel itself, inside it.
  final _panelScope = FocusScopeNode(debugLabel: 'category-editor-scope');

  Currency get _currency => _p.currency;
  set _currency(Currency c) => _p.currency = c;

  /// The account it's paid from (#180): as picked; else as saved, in the
  /// currency it's in; else the account the row it's made from is in, or
  /// the only account in its currency. Otherwise it waits to be chosen
  /// (owner, 2026-10-27: "They should specify this when they setup the
  /// given category"): no guess.
  int? get _paidFrom {
    if (_d.paidFromPicked) return _d.paidFrom;
    final open = categoryAccounts(widget.data, _currency).map((a) => a.id);
    final saved = widget.data.paidFrom[widget.category.id];
    if (saved != null && open.contains(saved)) return saved;
    if (widget.paidFrom case final a? when open.contains(a)) return a;
    return open.length == 1 ? open.single : null;
  }

  set _paidFrom(int? id) {
    _d.paidFrom = id;
    _d.paidFromPicked = true;
  }

  /// Save needs one, when its currency has an account to be paid from: for
  /// a new category, or one put in another currency. One that has none yet
  /// (the Safety net, left to every account) still saves anything else.
  bool get _wantsPaidFrom =>
      (widget.isNew || _currency != widget.category.currency) &&
      _paidFrom == null &&
      categoryAccounts(widget.data, _currency).isNotEmpty;
  bool get _inMonth =>
      _d.inMonth ??
      (widget.isNew || inMonthOfExpenses(widget.data, widget.category.id));
  set _inMonth(bool on) => _d.inMonth = on;
  Importance get _importance =>
      _d.importance ??
      (widget.isNew
          ? Importance.mustHave
          : importanceOf(widget.data, widget.category.id));
  bool get _goal =>
      _d.goal ??
      (!widget.isNew &&
          widget.data.prefs[ReadyKeys.goal(widget.category.id)] == 'yes');
  set _goal(bool on) => _d.goal = on;

  /// A goal: an amount by a date, once or repeating (owner, 2026-11-11),
  /// picked as the Goal card. Never the Safety net.
  bool get _isGoal => _p.hasDate && _goal && !isSafetyNet(widget.category);

  /// The type its answers make (#429): no type is stored, so a category
  /// opens on the card its plan already is.
  CategoryType get _type => _p.hasDate
      ? (_isGoal ? CategoryType.goal : CategoryType.bill)
      : _p.spentEach
      ? CategoryType.dayToDay
      : CategoryType.fund;

  /// The type cards head the form; not the Safety net's, which is built
  /// into the app as money put by and is no type to choose.
  bool get _asksType => !isSafetyNet(widget.category);

  /// How often as the window last set it for a type: while it's still
  /// that, How often wasn't picked, and another type can set its own. Any
  /// other answer in the block (the weekend rule, Ends) leaves it so.
  Object? _repeatSet = (PlanRepeat.once, false, '1', PlanUnit.months);
  Object get _repeatNow => (_p.repeat, _p.custom, _p.everyN.text, _p.unit);

  /// A day-to-day category with a cap had one when Edit opened: the row
  /// stays while it's typed in, emptied or not (code review).
  bool _capWas = false;

  /// The answers [type] stands for, as its card sets them.
  void _applyType(CategoryType type) {
    final dated = type == CategoryType.bill || type == CategoryType.goal;
    // As needed keeps its own answer to Rollover?.
    _p.hasDate = dated;
    if (dated) _goal = type == CategoryType.goal;
    // A new one's How often starts where its type usually is: a bill
    // every month, a goal once. Until How often is picked.
    if (widget.isNew && _repeatNow == _repeatSet) {
      if (type == CategoryType.bill) _p.preset(1, PlanUnit.months);
      if (type == CategoryType.goal) {
        _p.repeat = PlanRepeat.once;
        _p.custom = false;
      }
      _repeatSet = _repeatNow;
    }
    _tried = false;
  }

  /// A type card picked: the answers it stands for. Nothing else typed
  /// goes; an amount, a date and Paid from stay for another card.
  void _pickType(CategoryType type) {
    final dated = type == CategoryType.bill || type == CategoryType.goal;
    final was = _p.hasDate;
    setState(() => _applyType(type));
    if (was != dated) {
      _p.amount.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _p.amount.text.length,
      );
    }
    // From the name, the cursor stays to finish typing it; otherwise it
    // goes to the type's first question.
    if (!_nameFocus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _amountFocus.requestFocus();
      });
    }
  }

  /// Savings' month of expenses can leave it out: not the Safety net,
  /// which is never in it.
  bool get _asksInMonth => !isSafetyNet(widget.category);

  /// The category as the panel has it: a new one is in whatever currency
  /// is picked, and called what's typed.
  AccountInfo get _cat => widget.isNew
      ? AccountInfo(
          id: widget.category.id,
          name: _fullName,
          type: AccountType.expense,
          currency: _currency,
        )
      : widget.category;

  /// The account a dated plan's bill is scheduled in: the category's Paid
  /// from. One control says both (owner, 2026-10-05: "two account
  /// selectors: just have one"). A plan saved with an account since
  /// archived keeps it while Paid from isn't touched: nothing is rewritten
  /// behind the user's back (code review, 2026-10-05).
  int? get _paidFromNow {
    if (!_p.hasDate) return null;
    final saved = _plan?.paidFrom;
    if (!_d.paidFromPicked &&
        saved != null &&
        widget.data.accounts[saved]?.archived == true) {
      return saved;
    }
    return _paidFrom;
  }

  /// Save was tried with something missing: say which.
  bool _tried = false;

  /// Saved: Enter reaches both the field and the panel, and must save once.
  bool _done = false;

  /// Scrolls the panel into view once the row has grown: opened on a
  /// category low in the list, its Save would be under the window's edge.
  Timer? _reveal;

  CategoryPlan? get _savedPlan => widget.data.plans[widget.category.id];

  /// Saved with an amount per one pay's periods. New ones are per month
  /// (owner, 2026-12-24); this one keeps its period until it's changed.
  bool get _savedPerPay =>
      _savedPlan?.kind == PlanKind.each && _savedPlan?.payScheduleId != null;

  /// The saved plan while it still means something: in another currency
  /// its amounts don't, so the plan starts over there.
  CategoryPlan? get _plan => _currency == _cat.currency ? _savedPlan : null;

  /// The set amount's own period around the one on screen: the one "Just
  /// for December" is about. None in the New category window, where
  /// there's no plan yet to set it apart from.
  DateTime? _onceStartFor(int? payId) => widget.isNew
      ? null
      : budgetPeriod(
          widget.period.start,
          widget.data.payScheduleById(payId),
        ).start;

  /// The groups the Budget page has, each once whatever its case: those
  /// of As needed categories, the only ones it shows (#469).
  List<String> get _groups {
    final data = widget.data;
    final byCase = <String, String>{
      for (final g in [
        for (final c in data.categories)
          if (isAsNeeded(typeOf(data, c.id))) ?c.budgetGroup,
      ])
        g.toLowerCase(): g,
    };
    final names = byCase.values.toList();
    names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return names;
  }

  /// The group as Edit has it: a new one typed takes the spelling of a
  /// group already there.
  String? get _groupNow {
    final typed = _d.newGroup?.text.trim();
    if (typed == null) return _d.group;
    if (typed.isEmpty) return null;
    return _groups
            .where((g) => g.toLowerCase() == typed.toLowerCase())
            .firstOrNull ??
        typed;
  }

  @override
  void initState() {
    super.initState();
    _name.addListener(_takeTypedEmoji);
    final saved = _savedPlan;
    final onceWas = _p.onceStart;
    _p.onceStart = _onceStartFor(
      saved?.kind == PlanKind.each
          ? saved!.payScheduleId
          : widget.data.periodSchedule?.id,
    );
    // Kept typing from another period's Edit: this period's own amount.
    if (_d.filled && onceWas != _p.onceStart) _p.showOnce(saved);
    // Kept from before the page was left: the answers are already in.
    if (!_d.filled) _showPlan(_savedPlan);
    // A fund with no amount yet has no plan to say so: its mark does.
    if (!_d.filled &&
        saved == null &&
        widget.data.prefs[BudgetKeys.fund(widget.category.id)] == 'yes') {
      _p.spentEach = false;
    }
    final fresh = !_d.filled;
    _d.filled = true;
    if (widget.startType case final type? when fresh && widget.isNew) {
      _applyType(type);
    }
    _capWas = _p.upTo.text.trim().isNotEmpty;
    final atPlan = widget.atPlan;
    final first = atPlan ? _p.amount : _name;
    first.selection = TextSelection(
      baseOffset: 0,
      extentOffset: first.text.length,
    );
    // Asked for, not left to autofocus: the screen holds the keys when
    // Edit opens, and autofocus gives way to that.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (atPlan ? _amountFocus : _nameFocus).requestFocus();
    });
    for (final f in [
      _nameFocus,
      _amountFocus,
      _dateFocus,
      _endFocus,
      _upToFocus,
      _datesFocus,
      _day1Focus,
      _onceFocus,
      _noteFocus,
      _newGroupFocus,
    ]) {
      f.addListener(_keepKeys);
    }
  }

  /// A field gave the keys up to nothing in particular: the panel takes
  /// them. Not when something else asked for them (another row's amount).
  void _keepKeys() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final has = FocusManager.instance.primaryFocus;
      if (has == null || has is FocusScopeNode) _panelFocus.requestFocus();
    });
  }

  /// What decides the panel's height, as of the last build.
  int? _shape;

  /// Once the row has grown (opened, or a choice that needs more room),
  /// scroll until Save is in view.
  void _revealSoon() {
    _reveal?.cancel();
    _reveal = Timer(const Duration(milliseconds: 280), () {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  @override
  void dispose() {
    _reveal?.cancel();
    _name.removeListener(_takeTypedEmoji);
    if (widget.keep == null) _d.dispose();
    _nameFocus.dispose();
    _amountFocus.dispose();
    _dateFocus.dispose();
    _endFocus.dispose();
    _upToFocus.dispose();
    _datesFocus.dispose();
    _day1Focus.dispose();
    _onceFocus.dispose();
    _noteFocus.dispose();
    _newGroupFocus.dispose();
    _panelFocus.dispose();
    _panelScope.dispose();
    super.dispose();
  }

  /// Fills the plan's fields from [p], or empties them.
  void _showPlan(CategoryPlan? p) =>
      _p.show(p, builtUp: isSafetyNet(widget.category));

  /// The plan as typed. Null with a kind picked means something is missing.
  /// Its three amounts as its row will say them (#856): what's left, set
  /// aside or saved, then Assigned of what the period asks, then Spent.
  List<Widget> _rowAmounts(
    Words t,
    LedgerData drafted,
    Budget after,
    EnvelopeLine line,
  ) {
    final id = widget.category.id;
    String money(int v, {bool up = false}) =>
        formatGlance(v, up: up, currency: _currency);
    TextSpan plain(String text, Color color) => TextSpan(
      text: text,
      style: onest(13, weight: 600, color: color, tabular: true),
    );
    final finished = widget.period.end.isBefore(dateOnly(widget.today));
    final tone = shared.toneOf(drafted, after, id, finished: finished);
    final asked = shared.askedOf(after, id);
    final payment = _type == CategoryType.bill;
    final over = line.left + (line.plan?.overrun ?? 0);
    final aside = over < 0
        ? null
        : switch (shared.readyOf(drafted, after, id)) {
            final r? => (
              held: shared.asideOf(
                r,
                left: line.left,
                toward: line.plan?.toward ?? 0,
                payment: payment,
                tone: tone,
              ),
              whole: r.whole,
            ),
            null => null,
          };
    final left = switch (aside) {
      null => plain(
        leftWords(
          t,
          over < 0 ? over : line.left,
          overspent: over < 0,
          currency: _currency,
        ),
        over < 0 ? Mid.coral : Mid.ink2,
      ),
      final a when payment => twoAmounts(
        t.planFundOf,
        first: money(a.held.amount),
        second: money(a.whole, up: true),
        size: 13,
        color: toneColor(a.held.tone, over: false),
      ),
      final a => plain(
        money(a.held.amount),
        toneColor(a.held.tone, over: false),
      ),
    };
    final assigned = asked == null
        ? plain(money(line.assigned), Mid.ink2)
        : twoAmounts(
            t.planFundOf,
            first: money(line.assigned),
            second: money(asked, up: line.assigned < asked),
            size: 13,
            color: toneColor(tone, over: false),
          );
    return [
      for (final (key, width, span) in [
        ('left', 170.0, left),
        ('assigned', 170.0, assigned),
        ('spent', 100.0, plain(money(line.spent, up: true), Mid.ink2)),
      ])
        SizedBox(
          width: width,
          child: Align(
            alignment: Alignment.centerRight,
            child: Shrink(
              Text.rich(
                span,
                key: ValueKey('preview-$key'),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ),
    ];
  }

  CategoryPlan? get _draft => _p.draft(
    categoryId: widget.category.id,
    paidFrom: _paidFromNow,
    old: _plan,
    // A goal counts from where it began (#101): a new amount or date
    // keeps the deposit already paid from it saved toward it.
    keepOnceStart: _isGoal,
  );

  /// The name as it will be saved: the square's emoji, then the words.
  String get _fullName => withEmoji(_d.emoji, _name.text.trim());

  /// An emoji typed or pasted at the start of the name (the Mac's or
  /// Windows' emoji panel) goes into the square, so it's the one picked
  /// rather than a second (#486).
  void _takeTypedEmoji() {
    final s = splitEmoji(_name.text);
    final e = s.emoji;
    if (e == null) return;
    _name.value = TextEditingValue(
      text: s.rest,
      selection: TextSelection.collapsed(offset: s.rest.length),
    );
    if (mounted) {
      setState(() => _d.emoji = e);
    } else {
      _d.emoji = e;
    }
  }

  Future<void> _save({bool another = false}) async {
    if (_done) return;
    final name = _fullName;
    if (_name.text.trim().isEmpty ||
        (widget.nameNote?.call(name)?.blocks ?? false)) {
      setState(() => _tried = true);
      _nameFocus.requestFocus();
      return;
    }
    // A name that's a category already: Add opens that one, so nothing
    // here is asked of it.
    if (_wantsPaidFrom && widget.nameNote?.call(name) == null) {
      setState(() => _tried = true);
      _accountsMenu.open();
      return;
    }
    final draft = _draft;
    if (_p.kind != null && draft == null) {
      setState(() => _tried = true);
      (_p.typedAmount == null
              ? _amountFocus
              : !_p.hasDate
              ? (_p.missing == PlanMissing.once ? _onceFocus : _upToFocus)
              : _p.repeat == PlanRepeat.dates
              ? _datesFocus
              : _p.repeat == PlanRepeat.twice && _p.missing != PlanMissing.date
              ? _day1Focus
              : _dateFocus)
          .requestFocus();
      return;
    }
    _done = true;
    final edit = (
      name: name,
      currency: _currency,
      paidFrom: _paidFrom,
      plan: draft,
      inMonth: _inMonth,
      goal: _isGoal,
      fund: _asksType && _type == CategoryType.fund && draft == null,
      importance: _importance,
      group: _groupNow,
      note: _d.note.text.trim().isEmpty ? null : _d.note.text.trim(),
    );
    final add = widget.onAdd;
    if (add == null) {
      // One after the other, so each one's popup reads what the last did.
      await widget.onBills?.call(
        [
          for (final b in widget.bills)
            if (!b.skipped && _d.flips.contains(b.date)) b.date,
        ],
        [
          for (final b in widget.bills)
            if (b.skipped && _d.flips.contains(b.date)) b.date,
        ],
      );
      return widget.onSave(edit);
    }
    final made = await add(edit, another: another);
    // Not made: the answers stay, to be changed and added again.
    if (!made && mounted) _done = false;
  }

  /// A control that says what it is by its value (the currency, the
  /// accounts): no label over it, the label as its tooltip.
  Widget _quiet(String label, Widget child) => Padding(
    padding: const EdgeInsets.only(left: 10),
    child: Tooltip(
      message: label,
      waitDuration: const Duration(milliseconds: 600),
      child: child,
    ),
  );

  /// The plan as a short form: is there a due date, then what that
  /// needs. [line] is the category worked out with the answers so far,
  /// for the amount a dated plan comes to each period.
  List<Widget> _planFields(
    Words t, {
    required EnvelopeLine? line,
    required CategoryPlan? draft,
  }) {
    final wrongAmount = _tried && _p.kind != null && _p.typedAmount == null;
    // Twice a month's Starts may be left empty (#356).
    final wrongDate =
        _tried &&
        _p.hasDate &&
        (_p.repeat == PlanRepeat.twice ? _p.wrongStart : _p.typedDate == null);
    final wrongUpTo = _tried && !_p.hasDate && _p.wrongUpTo;
    final data = widget.data;
    final paidAccount = data.accounts[_paidFromNow];
    final hasAmount = _p.amount.text.trim().isNotEmpty;
    String money(int v) => formatShort(v, currency: _currency);
    Widget amountField(
      TextEditingController controller,
      FocusNode focus, {
      required String key,
      required bool wrong,
      bool autofocus = false,
      String? hint,
    }) => SizedBox(
      width: 170,
      height: 34,
      child: TextField(
        key: ValueKey(key),
        controller: controller,
        inputFormatters: [GroupedAmount(_currency)],
        focusNode: focus,
        autofocus: autofocus,
        textAlign: TextAlign.right,
        style: onest(13.5, tabular: true),
        onSubmitted: (_) => _save(),
        decoration: _fieldDecoration(wrong: wrong).copyWith(
          prefixText: _currency.prefix,
          prefixStyle: onest(13.5, color: Mid.ink3),
          hintText: hint,
          hintStyle: onest(13.5, color: Mid.ink3),
        ),
      ),
    );
    Widget menu(
      MenuController controller, {
      required String key,
      required String label,
      required List<Widget> items,
    }) => SizedBox(
      height: 34,
      child: MenuAnchor(
        controller: controller,
        style: _menuStyle,
        menuChildren: focusFirstOnKeys(items),
        // Its own width: in a row, an Align would take the whole line.
        child: Align(
          alignment: Alignment.centerLeft,
          widthFactor: 1,
          child: BarButton(
            key: ValueKey(key),
            label: label,
            trailing: Icons.expand_more_rounded,
            active: controller.isOpen,
            onTap: () {
              // The date's calendar shows while the date has the keys,
              // and would sit over the rows below: a dropdown takes them.
              // The panel itself, not the field it last had: a scope given
              // focus hands it back to that.
              if (_dateFocus.hasFocus || _endFocus.hasFocus) {
                _panelFocus.requestFocus();
              }
              controller.isOpen ? controller.close() : controller.open();
            },
          ),
        ),
      ),
    );
    Widget item(
      String key,
      String label, {
      required bool on,
      required VoidCallback onTap,
    }) => MenuItemButton(
      key: ValueKey(key),
      onPressed: onTap,
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(180, 34)),
        overlayColor: WidgetStatePropertyAll(Mid.blueWash),
      ),
      child: Text(label, style: onest(13, color: on ? Mid.ink : Mid.ink2)),
    );
    // A set amount's wording follows its own period, not the view's.
    final byPay = _p.eachPayId != null;
    final due = line?.plan?.due ?? draft?.due ?? _p.typedDate;
    // A goal's two lines name it (#418).
    final goalName = _name.text.trim();
    final dueText = due == null
        ? null
        : due.year == widget.today.year
        ? sayDate(t, due)
        : sayFullDate(t, due);
    // The type cards ask what "Is there a due date?" and
    // "Show on Savings as a goal?" asked, in one go (#429). Each type gets
    // only its own questions.
    final type = _type;
    final fund = _asksType && type == CategoryType.fund;
    return [
      if (!_p.hasDate) ...[
        // Above the amount: the account says which currency it is in
        // (owner, 2026-12-24).
        _accountsRow(
          t,
          // What the amount does to this account: spent within its
          // period, the forecast takes it out a day at a time (#179);
          // built up for later, it stays there (#404).
          aside: switch (widget.data.accounts[_paidFrom]) {
            final a? when _p.kind == PlanKind.each =>
              _p.spentEach
                  ? t.planPaidFromSpendHint(a.name)
                  // Built up and swept back each period: it does not sit
                  // in the account, so don't say it does (budget-app
                  // review). The sentence is only for money that stays.
                  : _p.rollover
                  ? t.planPaidFromSaveHint(a.name)
                  : null,
            // With no account there is nothing for the forecast to take
            // the money from, so the category changes no chart at all and
            // nothing on screen would say why (#404).
            null when _p.kind == PlanKind.each && _p.spentEach =>
              t.planPaidFromNoneSpend,
            _ => null,
          },
        ),
        _formRow(
          _savedPerPay ? t.planAmount : t.planAmountPerMonth,
          amountField(
            _p.amount,
            _amountFocus,
            key: 'plan-amount',
            wrong: wrongAmount,
            autofocus: widget.atPlan,
            // No hint: the note beside it says enough.
          ),
          aside: hasAmount ? null : t.planAmountVaries,
        ),
        // Per month: the amount's label says so (owner, 2026-12-24). Only a
        // category saved per one pay's periods still says which, and can
        // change it (owner, 2026-10-05: Jeff and Jenny). A pay since
        // stopped stays pickable while the plan is on it.
        if (_savedPerPay)
          _formRow(
            t.planSetAsideOften,
            menu(
              _eachMenu,
              key: 'plan-each-period',
              label: switch (data.payScheduleById(_p.eachPayId)) {
                null => t.planRepeatMonths(1),
                final pay => planEachPayLabel(t, widget.data, pay),
              },
              items: [
                item(
                  'plan-each-month',
                  t.planRepeatMonths(1),
                  on: _p.eachPayId == null,
                  onTap: () => setState(() => _p.eachPayId = null),
                ),
                for (final pay in [
                  ...data.paySchedules,
                  if (data.payScheduleById(_p.eachPayId) case final p?
                      when !data.paySchedules.any((x) => x.id == p.id))
                    p,
                ])
                  item(
                    'plan-each-pay-${pay.id}',
                    planEachPayLabel(t, widget.data, pay),
                    on: _p.eachPayId == pay.id,
                    onTap: () => setState(() => _p.eachPayId = pay.id),
                  ),
              ],
            ),
          ),
        if (hasAmount && _p.onceStart != null)
          _onceRow(t, amountField, line: line),
        // Shown whether or not an amount is typed: it answers "do we
        // ever zero it out?" (owner, 2026-10-05).
        ...[
          _formRow(
            t.planRollover,
            tip: byPay ? t.planRolloverTipPay : t.planRolloverTip,
            _Segmented(
              items: [
                (
                  'plan-carry-on',
                  t.planYes,
                  _p.rollover,
                  () => setState(() => _p.rollOver(true)),
                ),
                (
                  'plan-carry-off',
                  t.planNo,
                  !_p.rollover,
                  () => setState(() => _p.rollOver(false)),
                ),
              ],
            ),
          ),
          // What one saved as built up for later holds at most. Another
          // isn't asked, but one that has a cap keeps it in view.
          if (_p.rollover && hasAmount && (fund || !_asksType || _capWas))
            _formRow(
              t.planStopAt,
              amountField(
                _p.upTo,
                _upToFocus,
                key: 'plan-up-to',
                wrong: wrongUpTo,
                hint: t.planNoLimit,
              ),
              aside: t.planStopAtHint,
            ),
        ],
      ] else ...[
        _accountsRow(
          t,
          aside: switch ((paidAccount, dueText)) {
            // A savings goal has no payment to confirm: the forecast
            // expects its money on the date (#418).
            (final a?, final due?)
                when type == CategoryType.goal && draft != null =>
              () {
                final amount = formatRounded(draft.amount, currency: _currency);
                // A card's forecast is what is owed, which goes up.
                return switch ((a.isOwed, goalName.isEmpty)) {
                  (true, true) => t.planGoalPaidFromHintOwedNoName(
                    a.name,
                    amount,
                    due,
                  ),
                  (true, false) => t.planGoalPaidFromHintOwed(
                    a.name,
                    amount,
                    due,
                    goalName,
                  ),
                  (false, true) => t.planGoalPaidFromHintNoName(
                    a.name,
                    amount,
                    due,
                  ),
                  (false, false) => t.planGoalPaidFromHint(
                    a.name,
                    amount,
                    due,
                    goalName,
                  ),
                };
              }(),
            (final a?, _) when type == CategoryType.goal =>
              t.planGoalPaidFromHintNone(a.name),
            (final a?, final due?) => t.planPaidFromHint(a.name, due),
            // No date yet: what's left to do (#163).
            (final a?, null) => t.planPaidFromHintNone(a.name),
            _ => null,
          },
        ),
        _formRow(
          t.planAmount,
          amountField(
            _p.amount,
            _amountFocus,
            key: 'plan-amount',
            wrong: wrongAmount,
            autofocus: widget.atPlan,
          ),
          // A light bill is never the same twice; a goal is one amount.
          aside: type == CategoryType.goal || hasAmount
              ? null
              : t.planAmountVaries,
        ),
        _HowOftenRows(
          title: _isGoal ? t.planNeedOften : t.planDueOften,
          paydays: paydaysOffered(widget.data, _savedPlan),
          p: _p,
          data: widget.data,
          today: widget.today,
          tried: _tried,
          wrongDate: wrongDate,
          menus: _menus,
          onSave: _save,
          onChanged: () => setState(() {}),
          dateLabel: type == CategoryType.goal ? t.planReadyBy : null,
          // The forecast takes a goal's money out on this day (#418).
          dateNote: type != CategoryType.goal
              ? null
              : goalName.isEmpty
              ? t.planReadyByNoteNoName
              : t.planReadyByNote(goalName),
          dateFocus: _dateFocus,
          endFocus: _endFocus,
          datesFocus: _datesFocus,
          day1Focus: _day1Focus,
          onMenuOpen: _panelFocus.requestFocus,
          startNote: _p.startNote(t, draft, money, old: _plan),
          endNote: _p.endNote(
            t,
            draft,
            old: _plan,
            pay: widget.data.paySchedules
                .where((s) => s.id == draft?.payScheduleId)
                .firstOrNull,
          ),
        ),
      ],
    ];
  }

  /// Whether Savings counts it in a month of expenses (owner, 2026-10-26),
  /// with what the answer means beside it.
  /// "Just for December" (#100): one of the set amount's own periods
  /// asks for an amount of its own, or nothing, and the next goes back to
  /// the plan's. Said beside it with the real amounts.
  Widget _onceRow(
    Words t,
    Widget Function(
      TextEditingController controller,
      FocusNode focus, {
      required String key,
      required bool wrong,
      bool autofocus,
      String? hint,
    })
    amountField, {
    required EnvelopeLine? line,
  }) {
    final start = _p.onceStart!;
    final pay = widget.data.payScheduleById(_p.eachPayId);
    final next = nextBudgetPeriod(budgetPeriod(start, pay), pay).start;
    final month = monthName(t, start.month);
    final usual = switch (_p.typedAmount) {
      final a? => formatShort(a, currency: _currency),
      null => null,
    };
    final once = _p.typedOnce;
    // The period after has its own amount too: "back to" would be wrong.
    final nextOwn = _plan?.once.containsKey(next) ?? false;
    String? aside;
    if (once == null || usual == null || _p.wrongOnce || nextOwn) {
      aside = null;
    } else if (pay == null) {
      aside = once == 0
          ? t.planOnceSkippedMonth(month, usual, monthName(t, next.month))
          : t.planOnceBackMonth(usual, monthName(t, next.month));
    } else {
      aside = once == 0
          ? t.planOnceSkippedPay(usual, sayDate(t, next))
          : t.planOnceBackPay(usual, sayDate(t, next));
    }
    // Up to holds it down: said, with what it comes to (budget review).
    final plan = line?.plan;
    final cap = _p.rollover ? _p.typedUpTo : null;
    if (aside != null &&
        plan != null &&
        plan.once &&
        cap != null &&
        once != null &&
        plan.planned < once) {
      final held = formatShort(plan.planned, currency: _currency);
      final capText = formatShort(cap, currency: _currency);
      aside =
          '$aside ${pay == null ? t.planOnceCappedMonth(capText, month, held) : t.planOnceCappedPay(capText, held)}';
    }
    return _formRow(
      pay == null ? t.planOnceMonth(month) : t.planOncePay(sayDate(t, start)),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          amountField(
            _p.onceAmount,
            _onceFocus,
            key: 'plan-once',
            wrong: _tried && _p.wrongOnce,
          ),
          // Offered while it isn't skipped already.
          if (once != 0) ...[
            const SizedBox(width: 8),
            BarButton(
              key: const ValueKey('plan-once-skip'),
              label: pay == null ? t.planSkipMonth(month) : t.planSkipPay,
              onTap: () => setState(() => _p.onceAmount.text = '0'),
            ),
          ],
          // Back to the plan's amount by the mouse alone (budget review).
          if (_p.onceAmount.text.trim().isNotEmpty && usual != null) ...[
            const SizedBox(width: 8),
            BarButton(
              key: const ValueKey('plan-once-usual'),
              label: t.planOnceUsual(usual),
              onTap: () => setState(() => _p.onceAmount.clear()),
            ),
          ],
        ],
      ),
      aside: aside,
    );
  }

  /// Its group on the Budget page (#100): a heading it sits under. New
  /// group… is first, then none, then the groups there are.
  Widget _groupRow(Words t) {
    final typing = _d.newGroup;
    final Widget control;
    if (typing != null) {
      control = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 220,
            height: 34,
            child: TextField(
              key: const ValueKey('category-new-group'),
              controller: typing,
              focusNode: _newGroupFocus,
              style: onest(13.5),
              onSubmitted: (_) => _save(),
              decoration: _fieldDecoration(hint: t.planGroupName),
            ),
          ),
          const SizedBox(width: 8),
          // Back to the dropdown by the mouse alone (code review).
          BarButton(
            key: const ValueKey('category-new-group-cancel'),
            label: t.planCancel,
            onTap: () => setState(() {
              _d.newGroup?.dispose();
              _d.newGroup = null;
            }),
          ),
        ],
      );
    } else {
      Widget item(String key, String label, VoidCallback onTap) =>
          MenuItemButton(
            key: ValueKey(key),
            onPressed: onTap,
            style: ButtonStyle(
              minimumSize: const WidgetStatePropertyAll(Size(200, 34)),
              overlayColor: WidgetStatePropertyAll(Mid.blueWash),
            ),
            child: Text(label, style: onest(13, color: Mid.ink2)),
          );
      control = SizedBox(
        height: 34,
        child: MenuAnchor(
          controller: _groupMenu,
          style: _menuStyle,
          menuChildren: focusFirstOnKeys([
            item('category-group-new', t.planNewGroup, () {
              setState(() => _d.newGroup = TextEditingController());
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _newGroupFocus.requestFocus();
              });
            }),
            item(
              'category-group-none',
              t.planNoGroup,
              () => setState(() => _d.group = null),
            ),
            for (final g in _groups)
              item('category-group-$g', g, () => setState(() => _d.group = g)),
          ]),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: BarButton(
              key: const ValueKey('category-group'),
              label: _d.group ?? t.planNoGroup,
              trailing: Icons.expand_more_rounded,
              active: _groupMenu.isOpen,
              onTap: () =>
                  _groupMenu.isOpen ? _groupMenu.close() : _groupMenu.open(),
            ),
          ),
        ),
      );
    }
    return _formRow(t.planGroup, control);
  }

  /// This period's bills, a switch each (#365; owner, 2026-11-03: skipping
  /// is the category's Edit's, saved with Save).
  Widget _billsRow(Words t) => _formRow(
    widget.loan ? t.planPaymentsHere : t.planBillsHere,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in widget.bills)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Switch(
                key: ValueKey('bill-switch-${dateKey(b.date)}'),
                value: _expected(b),
                onChanged: (_) => setState(() {
                  if (!_d.flips.remove(b.date)) _d.flips.add(b.date);
                }),
              ),
              const SizedBox(width: 6),
              Text(
                (widget.loan ? t.planPaymentComes : t.planBillComes)(
                  b.date.year == widget.today.year
                      ? sayDate(t, b.date)
                      : sayFullDate(t, b.date),
                ),
                style: onest(13.5),
              ),
            ],
          ),
      ],
    ),
  );

  /// The name's emoji (#486): picked here or typed at the start of the
  /// name. A labelled row, since a bare + beside the name didn't say what
  /// it was for (owner, 2026-12-24).
  Widget _emojiRow(Words t) => _formRow(
    t.planEmoji,
    EmojiButton(
      key: const ValueKey('edit-emoji'),
      emoji: _d.emoji,
      size: 34,
      onPick: (e) => setState(() => _d.emoji = e),
    ),
    aside: _d.emoji == null ? t.planEmojiHint : null,
  );

  /// What the person wants to remember about it, under its name (#100).
  Widget _noteRow(Words t) => _formRow(
    t.planNote,
    SizedBox(
      width: 420,
      height: 34,
      child: TextField(
        key: const ValueKey('category-note'),
        controller: _d.note,
        focusNode: _noteFocus,
        style: onest(13.5),
        onSubmitted: (_) => _save(),
        decoration: _fieldDecoration(),
      ),
    ),
  );

  /// How important it is (#901, the owner's pick, 2026-12-26): what
  /// Fix over-allocation takes from first, and Fill categories fills last.
  Widget _importanceRow(Words t) => _formRow(
    t.planImportanceQ,
    _Segmented(
      items: [
        for (final x in Importance.values)
          (
            'plan-importance-${x.name}',
            importanceLabel(t, x),
            _importance == x,
            () => setState(() => _d.importance = x),
          ),
      ],
    ),
    aside: _importance == Importance.canWait ? t.planCanWaitMeans : null,
  );

  Widget _inMonthRow(Words t) => _formRow(
    t.planInMonthQ,
    _Segmented(
      items: [
        (
          'plan-in-month-no',
          t.planNo,
          !_inMonth,
          () => setState(() => _inMonth = false),
        ),
        (
          'plan-in-month-yes',
          t.planYes,
          _inMonth,
          () => setState(() => _inMonth = true),
        ),
      ],
    ),
    aside: _inMonth ? t.planInMonthYesMeans : t.planInMonthNoMeans,
  );

  /// The currency, when there are accounts in more than one: before the
  /// type, whose amount is in it. Only in Edit: a new category's comes with
  /// the account picked (owner, 2026-12-24).
  List<Widget> _currencyChoice(Words t) {
    final c = widget.category;
    if (widget.isNew ||
        widget.currencies.length < 2 &&
            widget.currencies.contains(c.currency)) {
      return const [];
    }
    return [
      _quiet(
        t.planMoneyCurrency,
        SizedBox(
          height: 34,
          child: _CurrencyMenu(
            controller: _currencyMenu,
            buttonKey: 'money-currency',
            itemPrefix: 'money-currency-',
            currencies: [
              for (final x in Currency.values)
                if (widget.currencies.contains(x) || x == c.currency) x,
            ],
            currency: _currency,
            onPick: (x) {
              if (_currency == x) return;
              setState(() {
                _currency = x;
                _tried = false;
                // The accounts are another currency's now.
                _d.paidFromPicked = false;
                // So would the plan's amount be: the type, date and
                // repeat stay, and the amount is typed again.
                if (x == c.currency && !widget.isNew) {
                  _showPlan(_savedPlan);
                } else {
                  _p.amount.clear();
                }
              });
              if (_p.hasDate) _amountFocus.requestFocus();
            },
          ),
        ),
      ),
    ];
  }

  /// The accounts offered under Account paid from: for a new category,
  /// those of every currency it can be in, since the one picked sets it.
  List<AccountInfo> get _payAccounts => widget.isNew
      ? [
          for (final a in widget.data.openAccounts)
            if (widget.currencies.contains(a.currency) &&
                Budget.spendable(a, a.currency))
              a,
        ]
      : categoryAccounts(widget.data, _currency).toList();

  void _pickPaidFrom(AccountInfo a) => setState(() {
    if (a.currency != _currency) {
      _currency = a.currency;
      _tried = false;
      // The amounts were in the other currency: typed again.
      _p.amount.clear();
      _p.upTo.clear();
    }
    _paidFrom = a.id;
  });

  /// Paid from (#180): one account in its currency, picked from a
  /// dropdown with each one's balance. The one row for both the account its
  /// bills and its forecast spending come out of; any account in its
  /// currency can still pay it.
  Widget _accountsRow(Words t, {String? aside}) {
    final accounts = _payAccounts;
    final chosen = widget.data.accounts[_paidFrom];
    final missing = _tried && _wantsPaidFrom;
    return _formRow(
      t.planAccountPaidFrom,
      SizedBox(
        height: 34,
        child: MenuAnchor(
          controller: _accountsMenu,
          style: _menuStyle,
          onOpen: () => setState(() {}),
          onClose: () {
            if (mounted) setState(() {});
          },
          menuChildren: focusFirstOnKeys([
            for (final a in accounts)
              MenuItemButton(
                key: ValueKey('money-account-${a.id}'),
                onPressed: () => _pickPaidFrom(a),
                style: ButtonStyle(
                  minimumSize: const WidgetStatePropertyAll(Size(320, 34)),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  overlayColor: WidgetStatePropertyAll(Mid.blueWash),
                ),
                leadingIcon: Icon(
                  Icons.check_rounded,
                  size: 18,
                  color: a.id == chosen?.id ? Mid.blue : Colors.transparent,
                ),
                trailingIcon: Money(
                  widget.data.balanceOf(a.id),
                  size: 13,
                  currency: a.currency,
                  color: Mid.ink2,
                ),
                child: Text(
                  a.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: onest(13, color: Mid.ink),
                ),
              ),
          ]),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: BarButton(
              key: const ValueKey('money-accounts'),
              label: chosen?.name ?? t.planPaidFromChoose,
              color: missing ? Mid.coral : null,
              trailing: Icons.expand_more_rounded,
              active: _accountsMenu.isOpen,
              onTap: () {
                // The date's calendar steps aside, as for the other
                // dropdowns.
                if (_dateFocus.hasFocus || _endFocus.hasFocus) {
                  _panelFocus.requestFocus();
                }
                _accountsMenu.isOpen
                    ? _accountsMenu.close()
                    : _accountsMenu.open();
              },
            ),
          ),
        ),
      ),
      aside: missing ? t.planPaidFromWanted : aside,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final c = _cat;
    // A new category isn't in the ledger yet: put in, for its row.
    final data = widget.isNew ? widget.data.withCategory(c) : widget.data;
    String say(int v) => formatShort(v, currency: _currency);

    return ListenableBuilder(
      listenable: Listenable.merge([
        _name,
        _d.note,
        ?_d.newGroup,
        _p.amount,
        _p.onceAmount,
        _p.date,
        _p.upTo,
        _p.everyN,
        _p.dates,
        _p.day1,
        _p.day2,
        _p.daysAfter,
        _p.endDate,
        _p.endCount,
      ]),
      builder: (context, _) {
        // How Often may have moved the set amount to another period.
        _p.onceStart = _onceStartFor(_p.eachPayId);
        final draft = _draft;
        // What went back in earlier periods returns to the category when
        // it carries over again: said before it's saved.
        String? returns;
        // The category as the answers so far make it: the row drawn as
        // it will read, and a dated plan's part.
        EnvelopeLine? line;
        PlanNote? note;
        var amounts = const <Widget>[];
        if (_currency == c.currency) {
          Budget of(LedgerData d) => Budget.of(
            d,
            start: widget.period.start,
            end: widget.period.end,
            today: widget.today,
          );
          final now = of(data);
          // No plan, picked over a saved one, can bring money back too.
          final plans =
              draft != null || (_p.kind == null && _savedPlan != null);
          final drafted = plans ? data.withPlan(c.id, draft) : data;
          final after = plans ? of(drafted) : now;
          line = after.lines[c.id];
          if (line != null) amounts = _rowAmounts(t, drafted, after, line);
          // In the category's own currency.
          int free(Budget b) =>
              b.pools
                  .where((p) => p.currency == _currency)
                  .firstOrNull
                  ?.notAssigned ??
              0;
          final back = plans ? free(now) - free(after) : 0;
          if (back > 0) {
            returns = t.planReturns(
              formatMoney(back, currency: _currency),
              c.name,
            );
          }
          if (line?.plan != null) {
            note = planNote(
              t,
              line!,
              widget.period,
              widget.today,
              _currency,
              payName: ownPayName(t, data, line.plan!.plan),
              own: data.payScheduleById(line.plan!.plan.payScheduleId),
            );
          }
        }
        final preview = note == null
            ? null
            : note.state == null
            ? note.text
            : '${note.text} · ${note.state}';
        // An account put away schedules nothing: said, not silent.
        String? paidArchived;
        final paidAccount = data.accounts[_paidFromNow];
        if (paidAccount != null && paidAccount.archived) {
          paidArchived = t.planPaidFromArchived(paidAccount.name);
        }

        final accounts = categoryAccounts(data, _currency).toList();
        // In another currency its amounts and plan mean nothing: they go,
        // and the panel says so first.
        final assigned = data.budgetAmounts
            .where((b) => b.categoryId == c.id)
            .fold(0, (sum, b) => sum + b.amount);
        // A plan typed in the new currency takes the old one's place.
        final hasPlan = _savedPlan != null && draft == null;
        final loses = _currency != c.currency && (assigned != 0 || hasPlan);
        // What keeping its money in its Paid from sets aside, with the
        // real amounts (owner, 2026-10-27, #183: "say a given amount of the
        // account is only for emergency fund. It should be free to
        // budget"): only what it has left is its; the rest of the account
        // can be assigned. For one keeping money (not spent down), in a
        // cash or bank account; a card holds none.
        final kept = accounts
            .where((a) => !a.isOwed && a.id == _paidFrom)
            .firstOrNull;
        final keeps = !(_p.kind == PlanKind.each && !_p.rollover);
        final holds = _currency == c.currency ? widget.holds : null;
        // Preview Paid from with the same reservations as Left to assign.
        // A raw account balance can include money promised to a future bill.
        var free = 0;
        if (kept != null && keeps && holds != null && holds > 0) {
          final preview = Budget.of(
            data.paidFrom[c.id] == kept.id
                ? data
                : data.withCategory(c, payingAccount: kept.id),
            start: widget.period.start,
            end: widget.period.end,
            today: widget.today,
          );
          final pool = preview.pools
              .where((p) => p.currency == _currency)
              .firstOrNull;
          if (pool != null) free = preview.byAccount(pool).leftIn(kept.id) ?? 0;
        }
        final rest = kept == null || free <= 0
            ? null
            : t.planMoneyRestOne(say(holds!), kept.name, c.name, say(free));
        // Opened low in the list, or grown by a choice, Save would be
        // under the window's edge.
        // The repeat rows grow it too: Custom…, its unit, Ends.
        final shape = Object.hash(
          _p.hasDate,
          _type,
          _p.kind,
          accounts.length,
          preview != null,
          returns != null,
          rest != null,
          loses,
          _p.repeat,
          _p.customOn,
          _p.unit,
          _p.endsOn,
          _p.ends,
          _p.nthOn,
        );
        if (shape != _shape) {
          _shape = shape;
          _revealSoon();
        }

        // Under the name: it's taken, and what Add does then; or, Add
        // tried with nothing typed, that it needs one.
        final typedName = _name.text.trim();
        final taken = typedName.isEmpty
            ? null
            : widget.nameNote?.call(_fullName);
        final String? nameNote =
            taken?.text ??
            (widget.isNew && _tried && typedName.isEmpty
                ? t.planEnterName
                : null);
        final nameNoteColor = taken == null || taken.blocks
            ? Mid.coral
            : Mid.ink2;

        final cards = _asksType
            ? TypeCards(type: _type, onPick: _pickType)
            : null;

        Widget warning(String text, String key, Color color) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            text,
            key: ValueKey(key),
            style: onest(12.5, color: color, tabular: true),
          ),
        );

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () {
              if (!_closeMenu()) widget.onCancel();
            },
            const SingleActivator(LogicalKeyboardKey.enter): () {
              if (!_closeMenu()) _save();
            },
            if (widget.offerAnother) ...{
              const SingleActivator(LogicalKeyboardKey.enter, meta: true): () {
                if (!_closeMenu()) _save(another: true);
              },
              const SingleActivator(
                LogicalKeyboardKey.enter,
                control: true,
              ): () {
                if (!_closeMenu()) _save(another: true);
              },
            },
          },
          child: FocusScope(
            node: _panelScope,
            child: Focus(
              focusNode: _panelFocus,
              skipTraversal: true,
              // A click on a choice in the panel leaves the cursor where
              // it is.
              child: TextFieldTapRegion(
                // In the window, the window is its card.
                child: Container(
                  margin: widget.isNew
                      ? EdgeInsets.zero
                      : const EdgeInsets.fromLTRB(0, 2, 0, 10),
                  padding: widget.isNew
                      ? EdgeInsets.zero
                      : const EdgeInsets.all(12),
                  decoration: widget.isNew
                      ? null
                      : BoxDecoration(
                          color: Mid.ground.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 820),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // In the window, the type comes first: it's
                            // the window's one question (sketch A, #429).
                            if (cards != null && widget.isNew) ...[
                              cards,
                              const SizedBox(height: 20),
                            ],
                            // The icon goes before the name, so it's asked
                            // above it (owner, 2026-12-24).
                            _emojiRow(t),
                            // The name has a title and a box, as the other
                            // fields do (owner, 2026-12-24); the currency
                            // sits quiet beside it, in Edit.
                            Row(
                              children: [
                                SizedBox(
                                  width: 214,
                                  child: Text(
                                    t.planCategoryName,
                                    style: onest(13, color: Mid.ink2),
                                  ),
                                ),
                                // As wide as a name needs.
                                Flexible(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 340,
                                    ),
                                    child: SizedBox(
                                      height: 34,
                                      child: TextField(
                                        key: const ValueKey('edit-name'),
                                        controller: _name,
                                        focusNode: _nameFocus,
                                        autofocus: !widget.atPlan,
                                        style: onest(13.5, weight: 600),
                                        onSubmitted: (_) => _save(),
                                        decoration: _fieldDecoration(
                                          wrong:
                                              _tried &&
                                              _name.text.trim().isEmpty,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ..._currencyChoice(t),
                              ],
                            ),
                            if (nameNote != null)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 6,
                                  left: 214,
                                ),
                                child: Text(
                                  nameNote,
                                  key: const ValueKey('edit-name-note'),
                                  style: onest(12.5, color: nameNoteColor),
                                ),
                              ),
                            SizedBox(height: widget.isNew ? 12 : 22),
                            // In Edit, under the name it heads.
                            if (cards != null && !widget.isNew) ...[
                              cards,
                              const SizedBox(height: 22),
                            ],
                            ..._planFields(t, line: line, draft: draft),
                            _importanceRow(t),
                            // Kept for Edit: the window asks only what
                            // makes the category its type (#429).
                            if (_asksInMonth && !widget.isNew) _inMonthRow(t),
                            // Groups are inside As needed (#469): a
                            // payment or goal sits under its type, and the
                            // Safety net under Saved, whatever group
                            // they'd have.
                            if (isAsNeeded(_type) &&
                                !isSafetyNet(widget.category) &&
                                !widget.isNew)
                              _groupRow(t),
                            if (!widget.isNew) _noteRow(t),
                            if (!widget.isNew && widget.bills.isNotEmpty)
                              _billsRow(t),
                            // The row, as it will read after Save.
                            const SizedBox(height: 6),
                            Text(
                              t.planRowWillRead,
                              style: onest(12, color: Mid.ink3),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: Mid.panel,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _name.text.trim().isEmpty
                                              ? c.name
                                              : _fullName,
                                          style: onest(13.5, weight: 600),
                                        ),
                                        if (preview != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            // The plan's whole sentence,
                                            // wrapped: Edit is where it's
                                            // said in full (#483).
                                            child: Text(
                                              preview,
                                              key: const ValueKey(
                                                'plan-preview',
                                              ),
                                              style: onest(
                                                12.5,
                                                color: note!.behind
                                                    ? Mid.ink
                                                    : Mid.ink2,
                                                tabular: true,
                                              ),
                                            ),
                                          ),
                                        if (_d.note.text.trim() case final note
                                            when note.isNotEmpty)
                                          Text(
                                            note,
                                            key: const ValueKey('note-preview'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: onest(12, color: Mid.ink3),
                                          ),
                                      ],
                                    ),
                                  ),
                                  ...amounts,
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (returns != null)
                        warning(returns, 'plan-returns', Mid.note),
                      if (paidArchived != null)
                        warning(paidArchived, 'plan-paid-archived', Mid.note),
                      if (rest != null) warning(rest, 'money-rest', Mid.ink2),
                      if (loses)
                        warning(
                          _moneyChange(t, c, assigned, hasPlan),
                          'money-change',
                          Mid.note,
                        ),
                      const SizedBox(height: 12),
                      if (widget.isNew)
                        Row(
                          children: [
                            const Spacer(),
                            BarButton(
                              key: const ValueKey('new-category-cancel'),
                              label: t.planCancel,
                              onTap: widget.onCancel,
                            ),
                            if (widget.offerAnother)
                              Tooltip(
                                message: _isMac ? '⌘↩' : 'Ctrl+Enter',
                                waitDuration: const Duration(milliseconds: 600),
                                child: BarButton(
                                  key: const ValueKey('new-category-another'),
                                  label: t.planAddThenAnother,
                                  onTap: () => _save(another: true),
                                ),
                              ),
                            // The whole act (owner, 2026-11-11).
                            _PrimaryButton(
                              key: const ValueKey('new-category-add'),
                              label: t.planAddToBudget,
                              icon: Icons.add_rounded,
                              tooltip: 'Enter',
                              onTap: _save,
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            // How much it's used decides keep, merge or archive.
                            if (widget.usage case final usage?)
                              Hoverable(
                                key: const ValueKey('edit-rows'),
                                onTap: widget.onShowAllRows,
                                builder: (hover) => Text(
                                  t.planShowAllRows(usage),
                                  style: onest(
                                    12.5,
                                    color: hover ? Mid.blue : Mid.ink2,
                                    tabular: true,
                                  ),
                                ),
                              ),
                            // Beside the usage, which is what decides it; apart
                            // from Cancel and Save.
                            if (widget.usage != null) const SizedBox(width: 10),
                            if (!isSafetyNet(widget.category))
                              BarButton(
                                key: const ValueKey('edit-archive'),
                                label: t.planArchive,
                                onTap: widget.onArchive,
                              ),
                            const Spacer(),
                            BarButton(
                              key: const ValueKey('edit-cancel'),
                              label: t.planCancel,
                              onTap: widget.onCancel,
                            ),
                            _PrimaryButton(
                              key: const ValueKey('edit-save'),
                              label: t.planSave,
                              icon: Icons.check_rounded,
                              tooltip: 'Enter',
                              onTap: _save,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// What a change of currency takes from [c]: what's assigned to it, its
/// plan, or both.
String _moneyChange(Words t, AccountInfo c, int assigned, bool hasPlan) {
  final amount = formatMoney(assigned, currency: c.currency);
  return assigned == 0
      ? t.planMoneyChangePlan
      : hasPlan
      ? t.planMoneyChange(amount)
      : t.planMoneyChangeAmount(amount);
}

/// Budget by month, or by one pay's paychecks (#474): chosen at setup and
/// in Settings, the only places it's switched (owner, 2026-11-16).
class _BudgetByChoice extends StatelessWidget {
  const _BudgetByChoice({required this.data, required this.onPick});
  final LedgerData data;
  final ValueChanged<PaySchedule?> onPick;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final by = data.periodSchedule;
    final one = data.paySchedules.length == 1;
    return _Segmented(
      items: [
        ('budget-by-month', t.planByMonth, by == null, () => onPick(null)),
        for (final p in data.paySchedules)
          (
            'budget-by-${p.id}',
            one ? t.planByPaycheck : t.planByPaychecksOf(payTitle(t, data, p)),
            by?.id == p.id,
            () => onPick(p),
          ),
      ],
    );
  }
}

/// Two or three answers side by side in one outline, the chosen one
/// washed blue: "No | Yes", "Stays here | Goes back to not assigned".
class _Segmented extends StatelessWidget {
  const _Segmented({required this.items});

  /// Key, label, whether it's the one picked, and what picking it does.
  final List<(String, String, bool, VoidCallback)> items;

  @override
  Widget build(BuildContext context) => Container(
    height: 34,
    decoration: BoxDecoration(
      border: Border.all(color: Mid.rule),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (key, label, on, onTap)) in items.indexed)
          Hoverable(
            key: ValueKey(key),
            onTap: onTap,
            builder: (hover) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on
                    ? Mid.blueWash
                    : hover
                    ? Mid.raised
                    : Colors.transparent,
                border: i == 0
                    ? null
                    : Border(left: BorderSide(color: Mid.rule)),
              ),
              child: Text(
                label,
                style: onest(
                  13,
                  color: on ? Mid.blue : Mid.ink2,
                  weight: on ? 600 : 400,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A category's Edit as typed: its name, its plan's answers and the
/// accounts it's paid from.
class _EditDraft {
  _EditDraft(AccountInfo c, DateTime today)
    : id = c.id,
      name = TextEditingController(text: splitEmoji(c.name).rest),
      emoji = splitEmoji(c.name).emoji,
      note = TextEditingController(text: c.note ?? ''),
      group = c.budgetGroup,
      p = PlanAnswers(today: today, currency: c.currency)..askStart = true;
  final int id;

  /// The name's words; its emoji is [emoji], in the square before it.
  final TextEditingController name;
  String? emoji;
  final PlanAnswers p;

  /// The bills' switches the person turned in Edit (#365), by date: only
  /// their flips, so a bill that changes under an open Edit isn't undone
  /// by Save, and the flips stay across a page change.
  final flips = <DateTime>{};

  /// What's written about it, shown under its name (#100).
  final TextEditingController note;

  /// Its group, as picked; null for none.
  String? group;

  /// New group… was picked: its name is being typed here.
  TextEditingController? newGroup;

  /// The account it's paid from, as picked; read only once [paidFromPicked].
  int? paidFrom;
  bool paidFromPicked = false;

  /// In a month of expenses, as answered; null until it is.
  bool? inMonth;

  /// How important it is, as answered; null until it is (#901).
  Importance? importance;

  /// Shown on Savings as a goal, as answered; null until it is.
  bool? goal;

  /// The answers were filled from the saved plan.
  bool filled = false;

  void dispose() {
    name.dispose();
    note.dispose();
    newGroup?.dispose();
    p.dispose();
  }
}

/// The open Edit's [_EditDraft], held by the screen across pages.
class _EditKeep {
  _EditDraft? draft;

  _EditDraft of(AccountInfo c, DateTime today) {
    if (draft?.id != c.id) clear();
    return draft ??= _EditDraft(c, today);
  }

  /// A frame later: the fields may still be on screen this frame.
  void clear() {
    final d = draft;
    if (d == null) return;
    draft = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => d.dispose());
  }
}

/// The line under a repeating goal's row after its date (#425, sketch A):
/// what's left to spend from the date gone by, with the button that counts
/// it toward the next one; or, in the period spending ran past it, that it
/// came out of the next one's, and the new part.
class _GoalLeftLine extends StatelessWidget {
  const _GoalLeftLine({
    super.key,
    required this.categoryId,
    required this.text,
    required this.was,
    required this.button,
    required this.onDone,
    this.still,
  });

  /// What the forecast still expects (#819), said after [text] when that
  /// is the sentence about running over.
  final String? still;

  final int categoryId;
  final String text;
  final String? was;
  final String? button;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => Padding(
    // Under the name: past the row's padding, its emoji and the gap.
    padding: const EdgeInsets.fromLTRB(12 + 26 + 8, 2, 12, 8),
    child: Wrap(
      spacing: 14,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          text,
          key: ValueKey('goal-left-text-$categoryId'),
          style: onest(13, color: Mid.ink2, tabular: true),
        ),
        if (was case final was?)
          Text(
            was,
            key: ValueKey('goal-was-$categoryId'),
            style: onest(13, color: Mid.ink3, tabular: true),
          ),
        if (still case final still?)
          Text(
            still,
            key: ValueKey('goal-still-$categoryId'),
            style: onest(13, color: Mid.ink2, tabular: true),
          ),
        if (button case final label?)
          BarButton(
            key: ValueKey('goal-done-spending-$categoryId'),
            label: label,
            onTap: onDone,
          ),
      ],
    ),
  );
}

/// "Move what's left from Christmas this year to Christmas next year?"
/// (#425): what moves and the new part, then Move or Cancel. Enter moves;
/// Esc and a click away cancel.
class _GoalMoveWindow extends StatelessWidget {
  const _GoalMoveWindow({
    required this.title,
    required this.body,
    required this.needs,
    required this.button,
  });

  final String title;
  final String body;
  final String? needs;
  final String button;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget line(String text, {Key? key}) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        text,
        key: key,
        style: onest(13.5, height: 1.45, tabular: true),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter): () =>
            Navigator.of(context).pop(true),
      },
      child: Dialog(
        backgroundColor: Mid.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Mid.rule),
        ),
        child: SizedBox(
          width: 500,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
            child: Focus(
              autofocus: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    key: const ValueKey('goal-move-title'),
                    style: onest(17, weight: 600, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 4),
                  line(body, key: const ValueKey('goal-move-body')),
                  if (needs case final needs?)
                    line(needs, key: const ValueKey('goal-move-needs')),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      BarButton(
                        key: const ValueKey('goal-move-cancel'),
                        label: t.planCancel,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      Flexible(
                        child: _PrimaryButton(
                          key: const ValueKey('goal-move-confirm'),
                          label: button,
                          icon: Icons.check_rounded,
                          tooltip: 'Enter',
                          onTap: () => Navigator.of(context).pop(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
