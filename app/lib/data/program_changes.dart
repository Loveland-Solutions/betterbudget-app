// What a program's request asks for (#801), read from its JSON into the
// changes the app knows how to make with its own buttons' code. The form
// is written up for programs in docs/programs.md; a change to it changes
// that page too.
import 'dart:convert';

import '../domain/ledger.dart';
import '../domain/money.dart';
import 'phone_inbox.dart' show planFromJson, planToJson;
import 'program_inbox.dart';

/// A category named by its id in the ledger, or by the `ref` a new
/// category was given earlier in the same request.
typedef ProgramCategory = ({int? id, String? ref});

/// One change a program asks for.
sealed class ProgramChange {
  const ProgramChange();
}

/// New category's Add, with what its window would have set.
class ProgramNewCategory extends ProgramChange {
  const ProgramNewCategory({
    required this.name,
    required this.currency,
    this.ref,
    this.paidFrom,
    this.plan,
    this.goal = false,
    this.fund = false,
    this.inMonth = true,
    this.group,
    this.note,
  });
  final String? ref;
  final String name;
  final Currency currency;
  final int? paidFrom;
  final CategoryPlan? plan;
  final bool goal;
  final bool fund;
  final bool inMonth;
  final String? group;
  final String? note;
}

/// A category's Edit, saved: what's given changes, the rest stays.
class ProgramEditCategory extends ProgramChange {
  const ProgramEditCategory({
    required this.category,
    this.name,
    this.paidFrom,
    this.setsPlan = false,
    this.planFields,
    this.group,
    this.note,
  });
  final ProgramCategory category;
  final String? name;
  final int? paidFrom;

  /// Whether the request said `plan` at all: null then takes the plan away.
  final bool setsPlan;

  /// The plan's fields it gives, laid over the plan the category has: what
  /// isn't given stays as it is (budget app review).
  final Map<String, Object?>? planFields;
  final String? group;
  final String? note;
}

/// Edit's Just for: what the plan asks in the budget period [date] is in;
/// 0 skips it, null puts the plan's own amount back.
class ProgramJustFor extends ProgramChange {
  const ProgramJustFor({
    required this.category,
    required this.date,
    required this.amount,
  });
  final ProgramCategory category;
  final DateTime date;
  final int? amount;
}

/// A bill's Skip switch in a Recurring payment's Edit: the payment due on
/// [date] is skipped, or with [skip] false, brought back.
class ProgramSkipBill extends ProgramChange {
  const ProgramSkipBill({
    required this.category,
    required this.date,
    this.skip = true,
  });
  final ProgramCategory category;
  final DateTime date;
  final bool skip;
}

/// Assigned for the budget period [date] is in, as typed on the Budget
/// page.
class ProgramAssign extends ProgramChange {
  const ProgramAssign({
    required this.category,
    required this.date,
    required this.amount,
    this.was,
  });
  final ProgramCategory category;
  final DateTime date;
  final int amount;

  /// What the program read there: when Assigned isn't that any more, the
  /// person changed it since, and the request goes in no part.
  final int? was;
}

/// The plan [fields] hold, in the form the phone's file writes one
/// ([planToJson]) with `once` as `{"2026-12-01": 0}`; or why it can't be.
({CategoryPlan? plan, String? why}) readProgramPlan(
  Map<String, Object?> fields,
) {
  final p = planFromJson(jsonEncode({...fields}..remove('once')));
  if (p == null) {
    return (plan: null, why: '"plan" is not a plan the app could have made');
  }
  final once = fields['once'];
  if (once == null) return (plan: p, why: null);
  if (once is! Map) {
    return (plan: null, why: '"plan.once" is not a JSON object');
  }
  final days = <DateTime, int>{};
  for (final MapEntry(:key, :value) in once.entries) {
    final d = DateTime.tryParse('$key');
    if (d == null || value is! int || value < 0) {
      return (
        plan: null,
        why: '"plan.once" needs dates to amounts of 0 or more',
      );
    }
    days[DateTime(d.year, d.month, d.day)] = value;
  }
  return (plan: p.forCategory(p.categoryId, once: days), why: null);
}

/// [plan] in the form [readProgramPlan] reads, so a program's few fields
/// can be laid over it.
Map<String, Object?> programPlanFields(CategoryPlan plan) => {
  ...planToJson(plan),
  'once': {
    for (final MapEntry(:key, :value) in plan.once.entries)
      '${key.year.toString().padLeft(4, '0')}-'
              '${key.month.toString().padLeft(2, '0')}-'
              '${key.day.toString().padLeft(2, '0')}':
          value,
  },
};

/// A program's request, read.
class ProgramRequest {
  const ProgramRequest({
    required this.program,
    required this.changes,
    this.id,
    this.note,
  });

  /// The name the app says it by: "Claude's changes are in."
  final String program;

  /// The program's own id for it, given back in the answer.
  final String? id;

  /// What the program says it did, in a sentence of its own: shown under
  /// the message.
  final String? note;
  final List<ProgramChange> changes;
}

/// Why a request can't be read: [change] counts from 1, null for the whole
/// file.
class ProgramRequestException implements Exception {
  const ProgramRequestException(this.reason, {this.change});
  final String reason;
  final int? change;

  ProgramResult result(String? request) =>
      ProgramResult.failed(reason, change: change, request: request);

  @override
  String toString() => change == null ? reason : 'change $change: $reason';
}

/// The request [text] holds. Throws a [ProgramRequestException] saying
/// what in it can't be read.
ProgramRequest parseProgramRequest(String text) {
  final Map<String, Object?> j;
  try {
    j = (jsonDecode(text) as Map).cast();
  } catch (_) {
    throw const ProgramRequestException('the request is not a JSON object');
  }
  final version = j['version'];
  if (version != programRequestVersion) {
    throw ProgramRequestException(
      'version $version: this app reads version $programRequestVersion',
    );
  }
  final program = j['program'];
  if (program is! String || program.trim().isEmpty) {
    throw const ProgramRequestException('"program" (its name) is missing');
  }
  final list = j['changes'];
  if (list is! List || list.isEmpty) {
    throw const ProgramRequestException('"changes" is missing or empty');
  }
  final refs = <String>{};
  final changes = <ProgramChange>[];
  for (var i = 0; i < list.length; i++) {
    final n = i + 1;
    Never bad(String why) => throw ProgramRequestException(why, change: n);
    final item = list[i];
    if (item is! Map) bad('not a JSON object');
    final c = item.cast<String, Object?>();
    T? opt<T>(String key) {
      final v = c[key];
      if (v == null) return null;
      if (v is! T) bad('"$key" is the wrong kind of value');
      return v as T;
    }

    T need<T>(String key) => opt<T>(key) ?? bad('"$key" is missing');
    DateTime day(String key) {
      final v = need<String>(key);
      final d = DateTime.tryParse(v);
      if (d == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) {
        bad('"$key" is not a date like 2026-12-01');
      }
      return DateTime(d.year, d.month, d.day);
    }

    // An id is a 64-bit number, which some programs' JSON rounds: one
    // written as a string of digits is taken too.
    int? idIn(String key) {
      final v = c[key];
      if (v == null || v is int) return v as int?;
      if (v is String && RegExp(r'^\d+$').hasMatch(v)) return int.tryParse(v);
      return bad('"$key" is not an id');
    }

    ProgramCategory category() {
      final v = c['category'];
      if (v is int) return (id: v, ref: null);
      if (v is String && RegExp(r'^\d+$').hasMatch(v)) {
        return (
          id: int.tryParse(v) ?? bad('"category" is not an id'),
          ref: null,
        );
      }
      if (v is String && refs.contains(v)) return (id: null, ref: v);
      if (v is String) bad('no new category before this one has ref "$v"');
      return bad(
        '"category" is missing: a category\'s id, or a new one\'s ref',
      );
    }

    CategoryPlan? plan() {
      final v = c['plan'];
      if (v == null) return null;
      if (v is! Map) bad('"plan" is not a JSON object');
      final read = readProgramPlan(v.cast());
      return read.plan ?? bad(read.why!);
    }

    String? text(String key) {
      final v = opt<String>(key)?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    switch (c['do']) {
      case 'newCategory':
        final ref = text('ref');
        if (ref != null && RegExp(r'^\d+$').hasMatch(ref)) {
          bad('a ref needs a letter in it, so it can\'t be taken for an id');
        }
        if (ref != null && !refs.add(ref)) bad('ref "$ref" is used twice');
        final name = text('name') ?? bad('"name" is missing');
        final code = opt<String>('currency');
        final currency = Currency.fromCode(code);
        if (code != null && currency.code != code) {
          bad('"currency" $code is not one the app knows');
        }
        changes.add(
          ProgramNewCategory(
            ref: ref,
            name: name,
            currency: currency,
            paidFrom: idIn('paidFrom'),
            plan: plan(),
            goal: opt<bool>('goal') ?? false,
            fund: opt<bool>('fund') ?? false,
            inMonth: opt<bool>('inMonthOfExpenses') ?? true,
            group: text('group'),
            note: text('note'),
          ),
        );
      case 'editCategory':
        final edit = ProgramEditCategory(
          category: category(),
          name: text('name'),
          paidFrom: idIn('paidFrom'),
          setsPlan: c.containsKey('plan'),
          planFields: switch (c['plan']) {
            null => null,
            final Map m => m.cast(),
            _ => bad('"plan" is not a JSON object'),
          },
          group: text('group'),
          note: text('note'),
        );
        if (edit.name == null &&
            edit.paidFrom == null &&
            !edit.setsPlan &&
            edit.group == null &&
            edit.note == null) {
          bad('nothing to change: give name, paidFrom, plan, group or note');
        }
        changes.add(edit);
      case 'justFor':
        final amount = opt<int>('amount');
        if (amount != null && amount < 0) bad('"amount" is below 0');
        if (!c.containsKey('amount')) {
          bad('"amount" is missing: 0 skips, null puts the plan\'s back');
        }
        changes.add(
          ProgramJustFor(
            category: category(),
            date: day('date'),
            amount: amount,
          ),
        );
      case 'skipBill':
        changes.add(
          ProgramSkipBill(
            category: category(),
            date: day('date'),
            skip: opt<bool>('skip') ?? true,
          ),
        );
      case 'assign':
        changes.add(
          ProgramAssign(
            category: category(),
            date: day('date'),
            amount: need<int>('amount'),
            was: opt<int>('was'),
          ),
        );
      case final other:
        bad(
          '"do" is $other: the app knows newCategory, editCategory, '
          'justFor, skipBill and assign',
        );
    }
  }
  final note = j['note'];
  final id = j['id'];
  return ProgramRequest(
    program: program.trim(),
    id: id is String ? id : null,
    note: note is String && note.trim().isNotEmpty ? note.trim() : null,
    changes: changes,
  );
}
