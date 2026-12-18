import 'dart:convert';
import 'dart:io';

import 'package:betterbudget/data/cipher.dart';
import 'package:betterbudget/data/program_changes.dart';
import 'package:betterbudget/data/program_inbox.dart';
import 'package:betterbudget/data/recovery_key.dart';
import 'package:betterbudget/domain/ledger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('programs-'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('a request opens only with the key it was written with', () {
    final key = deriveDataKey(RecoveryKey.generate());
    final other = deriveDataKey(RecoveryKey.generate());
    final file = File('${dir.path}/${newProgramRequestName(DateTime.now())}');
    writeProgramRequest(file, key, '{"version":1}');
    expect(readProgramRequest(file, key), '{"version":1}');
    expect(
      () => readProgramRequest(file, other),
      throwsA(isA<CipherException>()),
    );
    // Nothing half-written is left beside it.
    expect(dir.listSync().map((e) => e.uri.pathSegments.last), [
      file.uri.pathSegments.last,
    ]);
  });

  test('the answer goes beside the request, which goes', () {
    final file = File('${dir.path}/a.$programRequestExtension');
    writeProgramRequest(file, null, '{}');
    expect(waitingProgramRequests(dir), hasLength(1));
    answerProgramRequest(
      file,
      const ProgramResult.failed('why', change: 2, request: 'r1'),
    );
    expect(file.existsSync(), isFalse);
    expect(waitingProgramRequests(dir), isEmpty);
    final back = ProgramResult.fromJson(
      programResultFor(file).readAsStringSync(),
    )!;
    expect(
      (back.done, back.change, back.reason, back.request),
      (false, 2, 'why', 'r1'),
    );
  });

  test('a claimed request can\'t be taken back, and keeps its answer\'s '
      'name', () {
    final file = File('${dir.path}/b.$programRequestExtension');
    writeProgramRequest(file, null, '{}');
    final taking = claimProgramRequest(file);
    expect(waitingProgramRequests(dir), isEmpty);
    expect(leftoverProgramClaims(dir).map((f) => f.path), [taking.path]);
    expect(programResultFor(taking).path, programResultFor(file).path);
    // The program's take-back finds it gone.
    expect(
      () => file.renameSync('${dir.path}/x'),
      throwsA(isA<FileSystemException>()),
    );
    answerProgramRequest(taking, const ProgramResult.done());
    expect(leftoverProgramClaims(dir), isEmpty);
    expect(programResultFor(file).existsSync(), isTrue);
  });

  group('reading a request', () {
    String request(List<Object> changes) => jsonEncode({
      'version': 1,
      'program': 'Claude',
      'id': 'r1',
      'note': 'Internet added.',
      'changes': changes,
    });

    test('each kind of change', () {
      final r = parseProgramRequest(
        request([
          {
            'do': 'newCategory',
            'ref': 'net',
            'name': 'Internet',
            'currency': 'MNT',
            'plan': {
              'kind': 'each',
              'amount': 5000000,
              'start': '2026-12-01',
              'once': {'2027-01-01': 0},
            },
          },
          {
            'do': 'assign',
            'category': 'net',
            'date': '2026-12-18',
            'amount': 1,
          },
          {'do': 'justFor', 'category': 7, 'date': '2026-12-01', 'amount': 0},
          {
            'do': 'justFor',
            'category': 7,
            'date': '2026-12-01',
            'amount': null,
          },
          {'do': 'skipBill', 'category': 8, 'date': '2026-12-25'},
          {'do': 'editCategory', 'category': 9, 'plan': null},
          {
            'do': 'editCategory',
            'category': '1884912250098972658',
            'paidFrom': '1884912250096220181',
          },
        ]),
      );
      expect((r.program, r.id, r.note), ('Claude', 'r1', 'Internet added.'));
      final made = r.changes[0] as ProgramNewCategory;
      expect(made.plan!.kind, PlanKind.each);
      expect(made.plan!.once, {DateTime(2027): 0});
      expect((r.changes[1] as ProgramAssign).category, (id: null, ref: 'net'));
      expect((r.changes[2] as ProgramJustFor).amount, 0);
      expect((r.changes[3] as ProgramJustFor).amount, isNull);
      expect((r.changes[4] as ProgramSkipBill).skip, isTrue);
      final edit = r.changes[5] as ProgramEditCategory;
      expect((edit.setsPlan, edit.planFields), (true, null));
      // An id written as digits, which a program's JSON can't round.
      final big = r.changes[6] as ProgramEditCategory;
      expect(big.category.id, 1884912250098972658);
      expect(big.paidFrom, 1884912250096220181);
    });

    test('says which change it can\'t read, and why', () {
      ProgramRequestException fails(String text) {
        try {
          parseProgramRequest(text);
        } on ProgramRequestException catch (e) {
          return e;
        }
        fail('read: $text');
      }

      expect(fails('[1]').change, isNull);
      expect(fails(jsonEncode({'version': 2})).reason, contains('version 2'));
      final e = fails(
        request([
          {'do': 'assign', 'category': 1, 'date': '2026-12-01', 'amount': 1},
          {
            'do': 'assign',
            'category': 'net',
            'date': '2026-12-01',
            'amount': 1,
          },
        ]),
      );
      expect(e.change, 2);
      expect(e.reason, contains('ref "net"'));
      expect(
        fails(
          request([
            {'do': 'delete'},
          ]),
        ).reason,
        contains('newCategory'),
      );
      expect(
        fails(
          request([
            {'do': 'editCategory', 'category': 1},
          ]),
        ).reason,
        contains('nothing to change'),
      );
      expect(
        fails(
          request([
            {'do': 'assign', 'category': 1, 'date': '18/12/2026', 'amount': 1},
          ]),
        ).reason,
        contains('not a date'),
      );
    });
  });
}
