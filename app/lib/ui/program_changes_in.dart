part of 'ledger_screen.dart';

// Changes from a program on this computer (#801, the owner's pick of
// 2026-12-18): a file in the Programs folder beside the ledger, taken in
// while Settings' "Take in changes from programs on this computer" is on.
// Each change goes through the code the person's own click would run (New
// category's Add, a category's Edit, a bill's Skip switch, Assigned), and
// all of them join the history as one change with one Undo. The program's
// calls run in a zone of their own ([_programRun]), so what they record
// and say is kept apart from anything the person does meanwhile. One that
// can't be made takes back the ones before it, so a file goes in whole or
// not at all. What the file holds is in docs/programs.md.

/// What a program's file did so far, while its changes run.
class _ProgramRun {
  /// Each change's undo and redo, in order.
  final parts = <_Undoable>[];

  /// What each would have said to a click, in order: the message's lines.
  final said = <String>[];

  /// The first failure the app would have shown, and its reason.
  String? failed;
  Object? why;
}

/// The program's file being taken in, inside its changes' zone; null for
/// everything else, the person's own clicks included.
_ProgramRun? get _programRun =>
    Zone.current[#betterbudgetProgram] as _ProgramRun?;

extension _ProgramsIn on _LedgerScreenState {
  /// The Programs folder beside the ledger; null with no ledger file.
  Future<Directory?> _programsFolder() async {
    if (widget.programsFolder case final d?) return d;
    final path = await db.filePath();
    return path == null
        ? null
        : Directory('${File(path).parent.path}/$programsFolderName');
  }

  /// On in Settings, and with a key a program's file has to be made with
  /// (tests give their own folder, and plain files).
  bool get _programsOn =>
      _data?.prefs[SyncKeys.programs] == 'on' &&
      (_backups.dataKey != null || widget.programsFolder != null);

  /// Looks in the folder every few seconds while the setting is on, and
  /// not otherwise.
  void _keepProgramsLook() {
    if (!_programsOn) {
      _programsLook?.cancel();
      _programsLook = null;
      return;
    }
    if (_programsLook != null) return;
    _programsLook = Timer.periodic(
      const Duration(seconds: 2),
      (_) => unawaited(_takePrograms()),
    );
    unawaited(_takePrograms());
  }

  /// Settings' checkbox: on makes the folder, so a program has somewhere
  /// to write.
  Future<void> _setProgramsOn(bool on) async {
    try {
      if (on) (await _programsFolder())?.createSync(recursive: true);
      await db.setPreference(SyncKeys.programs, on ? 'on' : null);
    } catch (e) {
      if (mounted) _showFailure(context.t.ledgerCouldntSave, error: e);
    }
  }

  /// Takes in the oldest waiting file, when nothing else is under way.
  Future<void> _takePrograms() async {
    if (_takingPrograms || !mounted || !_programsOn) return;
    // Not into the middle of a restore, a reconcile, setup, the phones'
    // entries or another computer's changes, nor over a popup whose Undo
    // would be lost: the next look brings it.
    if (_restoring ||
        _reconcile != null ||
        _toast != null ||
        _takingPhones ||
        _lookingInFolder) {
      return;
    }
    final data = _data;
    if (data == null || inSetup(data)) return;
    // Nor while the folder's ledger isn't this computer's.
    if (_cloud.value.path != null &&
        _cloud.value.standing != FolderStanding.ok &&
        _cloud.value.standing != FolderStanding.differs) {
      return;
    }
    _takingPrograms = true;
    try {
      final folder = await _programsFolder();
      if (folder == null || !mounted) return;
      if (!_programLeftoversSeen) {
        _programLeftoversSeen = true;
        final left = leftoverProgramClaims(folder);
        for (final f in left) {
          _answer(
            f,
            const ProgramResult.failed(
              'the app closed while taking this in: some of its changes may '
              'be in the budget; read the ledger before sending them again',
            ),
          );
        }
        if (left.isNotEmpty) {
          _showFailure(context.t.programClosedHalfway);
          return;
        }
      }
      final waiting = waitingProgramRequests(folder);
      if (waiting.isEmpty) return;
      final File taking;
      try {
        taking = claimProgramRequest(waiting.first);
      } on FileSystemException {
        return; // Taken back by the program.
      }
      await _takeProgramRequest(taking);
    } catch (e) {
      debugPrint('Taking in a program’s changes failed: $e');
    } finally {
      _takingPrograms = false;
    }
  }

  /// Writes [result] for the program; a folder that can't be written to
  /// leaves nothing to undo in the app.
  void _answer(File request, ProgramResult result) {
    try {
      answerProgramRequest(request, result);
    } catch (e) {
      debugPrint('A program’s answer couldn’t be written: $e');
      try {
        if (request.existsSync()) request.deleteSync();
      } catch (_) {}
    }
  }

  Future<void> _takeProgramRequest(File file) async {
    final t = context.t;
    final String text;
    try {
      text = readProgramRequest(file, _backups.dataKey);
    } catch (e) {
      // It's written beside its name and then moved in, so a file here is
      // whole: the key doesn't open it.
      _answer(
        file,
        const ProgramResult.failed(
          'the file does not open with this ledger’s key: make it with '
          'the recovery key of the ledger that is open',
        ),
      );
      _showFailure(t.programWrongKey);
      return;
    }
    String? id, name;
    try {
      final j = jsonDecode(text) as Map;
      id = j['id'] is String ? j['id'] as String : null;
      name = j['program'] is String ? (j['program'] as String).trim() : null;
    } catch (_) {}
    final ProgramRequest request;
    try {
      request = parseProgramRequest(text);
    } on ProgramRequestException catch (e) {
      _answer(file, e.result(id));
      _showFailure(t.programChangesFailed(name ?? '?'), detail: e.toString());
      return;
    }
    final run = _ProgramRun();
    final made = <String, int>{};
    ProgramRequestException? failed;
    for (var i = 0; i < request.changes.length && mounted; i++) {
      final before = run.parts.length;
      String? why;
      try {
        why = await runZoned(
          () => _programChange(request.changes[i], made),
          zoneValues: {#betterbudgetProgram: run},
        );
      } catch (e) {
        run.failed ??= 'error';
        run.why ??= e;
      }
      // What the app would have shown stays on screen, under Details; the
      // program's answer is plain English with no amount or name in it.
      if (why != null || run.failed != null) {
        failed = ProgramRequestException(
          why ?? 'the app couldn’t make this change; it says why on screen',
          change: i + 1,
        );
        break;
      }
      // The next change reads what this one did.
      if (run.parts.length > before) await _freshData();
    }
    if (!mounted) return;
    if (failed != null) {
      // A file goes in whole or not at all: the ones before it go back.
      final left = [...run.parts];
      try {
        while (left.isNotEmpty) {
          await left.last.undo();
          left.removeLast();
        }
      } catch (e) {
        debugPrint('Taking back a program’s changes failed: $e');
      }
      if (left.isNotEmpty) {
        // What couldn't be taken back stays, as one change the person can
        // see and take back.
        _joinProgramParts(request, left);
        _answer(
          file,
          ProgramResult.failed(
            '${failed.reason}; and some of the changes before it couldn’t be '
            'taken back, so they are in the budget',
            change: failed.change,
            request: request.id,
          ),
        );
        _showFailure(
          t.programPartlyIn(request.program),
          detail: failed.toString(),
          error: run.why,
          kept: t.programPartlyIn(request.program),
        );
        return;
      }
      _answer(file, failed.result(request.id));
      _showFailure(
        t.programChangesFailed(request.program),
        detail: run.failed == null
            ? failed.toString()
            : '${failed.change}: ${run.failed}',
        error: run.why,
        kept: t.programChangesFailed(request.program),
      );
      return;
    }
    _answer(file, ProgramResult.done(request: request.id));
    if (run.parts.isEmpty) {
      _showToast(t.programNothingNew(request.program));
      return;
    }
    final joined = _joinProgramParts(request, run.parts);
    _showToast(
      t.programChangesIn(request.program),
      // The program's own sentence, then what the app did, as a click
      // would have said it: the place to catch a mistake (budget review).
      detail: [?request.note, ...run.said].join('\n'),
      undo: () async {
        if (!identical(_history.lastOrNull, joined)) {
          _showFailure(t.ledgerUndoNewerFirst(_isMac ? '⌘Z' : 'Ctrl+Z'));
          return;
        }
        await _undo();
      },
    );
  }

  /// [parts] as one change in the history, with one Undo and one Redo.
  _Undoable _joinProgramParts(ProgramRequest request, List<_Undoable> parts) {
    final joined = _Undoable(
      context.t.programChangesUndo(request.program),
      () async {
        for (final p in parts.reversed) {
          await p.undo();
        }
      },
      () async {
        for (final p in parts) {
          await p.redo();
        }
      },
      detail: request.note,
    );
    _history.add(joined);
    _redo.clear();
    return joined;
  }

  /// Gives the screen the ledger as the last write left it: the next
  /// frame's, while the window draws; read now, when it's hidden and draws
  /// none, or that frame is slow (code review: never go on with an old one).
  Future<void> _freshData() async {
    if (SchedulerBinding.instance.framesEnabled) {
      try {
        await (_nextData ??= Completer<void>()).future.timeout(
          const Duration(seconds: 3),
        );
        return;
      } on TimeoutException {
        // Read it now.
      }
    }
    final loaded = await db.loadLedger();
    if (!mounted) return;
    _data = loaded.withIncomeNamed(context.t.ledgerIncome)
      ..viewing = (id: _openBudgetIn(loaded));
  }

  /// A Just for's period starts: the days a plan's own amounts are kept by.
  CategoryPlan _withPeriodStarts(LedgerData data, CategoryPlan plan) {
    if (plan.once.isEmpty) return plan;
    final pay = data.payScheduleById(plan.payScheduleId);
    return plan.forCategory(
      plan.categoryId,
      once: {
        for (final MapEntry(:key, :value) in plan.once.entries)
          budgetPeriod(key, pay).start: value,
      },
    );
  }

  /// Makes [change] as the person's own click would; the reason it can't,
  /// in English for the program, or null. [made] is each new category's
  /// id by its ref.
  Future<String?> _programChange(
    ProgramChange change,
    Map<String, int> made,
  ) async {
    final data = _data;
    if (data == null) return 'the ledger is not open';
    // Only a category the open budget shows, Income aside: one in another
    // budget counts by that budget's periods (code review).
    AccountInfo? categoryOf(ProgramCategory c) {
      final id = c.id ?? made[c.ref];
      if (id == null || id == data.income?.id) return null;
      return data.categories.where((a) => a.id == id).firstOrNull;
    }

    String missing(ProgramCategory c) => c.id != null
        ? 'no category with id ${c.id} in the budget that is open'
        : 'the category with ref "${c.ref}" is not there';
    String? nameTaken(String name, {int? except}) {
      final category = _categoryNamed(data, name, except: except);
      if (category != null) {
        return 'a category with this name is there already '
            '(id ${category.id}${category.archived ? ', archived' : ''})';
      }
      final account = data.accounts.values
          .where((a) => !a.isCategory && sameName(a.name, name))
          .firstOrNull;
      return account == null ? null : 'an account has this name';
    }

    String? paidFromWrong(int? id, Currency currency) {
      if (id == null) return null;
      final a = data.accounts[id];
      if (a == null || a.isCategory || a.archived) {
        return 'no account with id $id to pay from';
      }
      return a.currency == currency
          ? null
          : 'account $id is in ${a.currency.code}, not ${currency.code}';
    }

    _CategoryEdit edit(
      AccountInfo c, {
      CategoryPlan? plan,
      bool keepPlan = true,
    }) => (
      name: c.name,
      currency: c.currency,
      paidFrom: data.paidFrom[c.id],
      plan: keepPlan ? data.plans[c.id] : plan,
      inMonth: inMonthOfExpenses(data, c.id),
      goal: data.prefs[ReadyKeys.goal(c.id)] == 'yes',
      fund: data.prefs[BudgetKeys.fund(c.id)] == 'yes',
      importance: importanceOf(data, c.id),
      group: c.budgetGroup,
      note: c.note,
    );

    switch (change) {
      case ProgramNewCategory():
        if (nameTaken(change.name) case final why?) return why;
        if (paidFromWrong(change.paidFrom, change.currency) case final why?) {
          return why;
        }
        int? id;
        final added = await _addCategory((
          name: change.name,
          currency: change.currency,
          paidFrom: change.paidFrom,
          plan: switch (change.plan) {
            final p? => _withPeriodStarts(data, p),
            null => null,
          },
          inMonth: change.inMonth,
          goal: change.goal,
          fund: change.fund,
          importance: Importance.mustHave,
          group: change.group,
          note: change.note,
        ), made: (v) => id = v);
        if (added != _Added.made || id == null) {
          return _programRun?.failed == null
              ? 'the category was not made'
              : null;
        }
        if (change.ref case final ref?) made[ref] = id!;
        return null;
      case ProgramEditCategory():
        final c = categoryOf(change.category);
        if (c == null) return missing(change.category);
        final name = change.name;
        if (name != null && !sameName(name, c.name)) {
          if (nameTaken(name, except: c.id) case final why?) return why;
        }
        if (paidFromWrong(change.paidFrom, c.currency) case final why?) {
          return why;
        }
        var plan = data.plans[c.id];
        if (change.setsPlan) {
          final fields = change.planFields;
          if (fields == null) {
            plan = null;
          } else {
            // The fields given, over the plan it has (budget review): a
            // new amount keeps its end date and its skipped months.
            final read = readProgramPlan({
              if (plan != null) ...programPlanFields(plan),
              ...fields,
            });
            if (read.plan == null) return read.why;
            plan = _withPeriodStarts(data, read.plan!.forCategory(c.id));
          }
        }
        final e = edit(c, plan: plan, keepPlan: false);
        await _saveCategory(c, (
          name: name ?? c.name,
          currency: e.currency,
          paidFrom: change.paidFrom ?? e.paidFrom,
          plan: e.plan,
          inMonth: e.inMonth,
          goal: e.goal,
          fund: e.fund,
          importance: e.importance,
          group: change.group ?? e.group,
          note: change.note ?? e.note,
        ));
        return null;
      case ProgramJustFor():
        final c = categoryOf(change.category);
        if (c == null) return missing(change.category);
        final plan = data.plans[c.id];
        if (plan == null || plan.kind != PlanKind.each) {
          return 'Just for is for a category with an amount each period';
        }
        final start = budgetPeriod(
          change.date,
          data.payScheduleById(plan.payScheduleId),
        ).start;
        final once = {...plan.once}..remove(start);
        if (change.amount case final amount?) once[start] = amount;
        await _saveCategory(
          c,
          edit(c, plan: plan.forCategory(c.id, once: once), keepPlan: false),
        );
        return null;
      case ProgramSkipBill():
        final c = categoryOf(change.category);
        if (c == null) return missing(change.category);
        final plan = data.plans[c.id];
        if (plan == null || plan.kind != PlanKind.byDate) {
          return 'a bill is skipped only in a category with payments by date';
        }
        final pay = data.payScheduleById(plan.payScheduleId);
        final day = dateOnly(change.date);
        if (Budget.billDate(plan, day, pay: pay) != day) {
          return '${dateKey(day)} is not one of this category’s payment days';
        }
        final skipped = Budget.skippedBills(data, plan).contains(day);
        if (change.skip == skipped) return null;
        if (!change.skip) {
          await _bringBackBill(c, day);
          return null;
        }
        // What the category holds in the bill's own period.
        final p = budgetPeriod(day, data.periodSchedule);
        final left =
            Budget.of(
              data,
              start: p.start,
              end: p.end,
              today: today,
            ).lines[c.id]?.left ??
            0;
        await _skipBill(c, day, left);
        return null;
      case ProgramAssign():
        final c = categoryOf(change.category);
        if (c == null) return missing(change.category);
        final period = budgetPeriod(change.date, data.periodSchedule);
        if (change.was case final was?) {
          final now = data.budgetAmounts
              .where(
                (b) =>
                    b.categoryId == c.id &&
                    !b.date.isBefore(period.start) &&
                    !b.date.isAfter(period.end),
              )
              .fold(0, (sum, b) => sum + b.amount);
          if (now != was) {
            return 'Assigned was changed since it was read: read it again';
          }
        }
        await _setBudgetAmount(c, period, change.amount);
        return null;
    }
  }
}

/// Settings' card for programs on this computer (#801): the checkbox, and
/// what it lets a program do.
class _ProgramsSettings extends StatelessWidget {
  const _ProgramsSettings({required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
      decoration: BoxDecoration(
        color: Mid.panel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Mid.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.settingsProgramsTitle, style: onest(16, weight: 600)),
          const SizedBox(height: 12),
          InkWell(
            key: const ValueKey('programs-on'),
            onTap: () => onChanged(!on),
            child: Row(
              children: [
                Checkbox(value: on, onChanged: (v) => onChanged(v ?? false)),
                Expanded(
                  child: Text(
                    t.settingsProgramsSwitch,
                    style: onest(13.5, color: Mid.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            t.settingsProgramsNote,
            style: onest(13, color: Mid.ink3, height: 1.4),
          ),
        ],
      ),
    );
  }
}
