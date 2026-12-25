import 'dart:io';

import 'package:betterbudget/domain/money.dart';
import 'package:betterbudget/domain/since_backup.dart';
import 'package:betterbudget/l10n/app_localizations.dart';
import 'package:betterbudget/ui/restore_words.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _loadFont(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

// What the Restore dialog says a restore of this ledger's backup takes back
// (#451 part 3, sketch A).
void main() {
  final en = lookupWords(const Locale('en'));
  final since = SinceBackup(
    added: const [
      (where: AddedWhere.phone, name: 'Pixel', count: 6),
      (where: AddedWhere.computer, name: 'Mac mini', count: 2),
      (where: AddedWhere.here, name: null, count: 1),
    ],
    changed: 1,
    confirmed: 1,
    cleared: 3,
    deleted: 2,
    assigned: 4,
    accountsAdded: const ['Holiday fund'],
    accountsBack: const ['Old wallet'],
    settings: true,
    reconciles: [
      (
        accountId: 1,
        account: 'Khan Bank',
        date: DateTime(2026, 12, 8),
        unlocks: 40,
        difference: 250000,
        currency: Currency.mnt,
      ),
    ],
  );

  test('a sentence for each device, then what changed and was deleted', () {
    expect(sinceLines(en, since), [
      '6 transactions added on Pixel go away.',
      '2 transactions added on Mac mini go away.',
      '1 transaction added on this computer goes away.',
      '1 transaction changed since goes back to how it was.',
      '1 payday or bill confirmed since is no longer confirmed.',
      'The cleared marks of 3 transactions go back to how they were.',
      '2 transactions deleted since come back.',
      'Assigned in 4 categories goes back to how it was.',
      'Holiday fund, added since, goes away.',
      'Old wallet, deleted since, comes back.',
      'Other settings changed since go back too.',
    ]);
    // Settings alone are said without "too".
    expect(sinceLines(en, const SinceBackup(settings: true)), [
      'Settings changed since go back to how they were.',
    ]);
    // On the phone, "here" is this phone; a device without a name is said
    // by what it is.
    expect(
      sinceLines(
        en,
        const SinceBackup(
          added: [
            (where: AddedWhere.here, name: null, count: 3),
            (where: AddedWhere.phone, name: null, count: 2),
            (where: AddedWhere.computer, name: null, count: 1),
            (where: AddedWhere.unknown, name: null, count: 1),
          ],
          accountsAdded: ['Holiday fund', 'Taxi'],
        ),
        phone: true,
      ),
      [
        '3 transactions added on this phone go away.',
        '2 transactions added on a phone go away.',
        '1 transaction added on another computer goes away.',
        '1 transaction added since goes away.',
        '2 accounts added since go away.',
      ],
    );
    // Imports, cash counts, rows brought back and payees' names each on a
    // line of their own; accounts apart from categories.
    expect(
      sinceLines(
        en,
        const SinceBackup(
          imported: 12,
          counts: 1,
          broughtBack: 1,
          renamed: [(payee: 'Little Steps', count: 8)],
          categoriesAdded: ['Gifts', 'Pets'],
          accountsBack: ['Old wallet', 'Old card'],
          categoriesBack: ['Taxi'],
        ),
      ),
      [
        '12 transactions imported from bank files since go away.',
        '1 cash count since goes away.',
        '1 transaction deleted before this backup and brought back since is '
            'deleted again.',
        '8 transactions shown as Little Steps since go back to their old '
            'payees.',
        '2 categories added since go away.',
        '2 accounts deleted since come back.',
        'Taxi, deleted since, comes back.',
      ],
    );
    // Three payees or more: one line for all their rows.
    expect(
      sinceLines(
        en,
        const SinceBackup(
          renamed: [
            (payee: 'A', count: 3),
            (payee: 'B', count: 2),
            (payee: 'C', count: 1),
          ],
        ),
      ),
      [
        '6 transactions given a payee’s name since go back to their old '
            'payees.',
      ],
    );
  });

  test('a reconcile taken out, and the rows it frees', () {
    expect(reconcileLines(en, since, shared: true, year: 2026), [
      'Khan Bank was reconciled on 12.08. The restore undoes that '
          'reconciliation on every device. Its difference of ₮2,500 goes too. The 40 '
          'transactions it locked can be changed again.',
    ]);
    final none = SinceBackup(
      reconciles: [
        (
          accountId: 1,
          account: 'Cash',
          date: DateTime(2025, 12, 30),
          unlocks: 0,
          difference: 0,
          currency: Currency.mnt,
        ),
      ],
    );
    expect(reconcileLines(en, none, year: 2026), [
      'Cash was reconciled on 2025.12.30. The restore undoes that '
          'reconciliation.',
    ]);
  });

  test('the devices that get the backup too, by name', () {
    expect(
      sharedLine(en, 'My Drive/BetterBudget', ['Pixel']),
      'Pixel gets this backup too, through My Drive/BetterBudget. What '
      'they’ve entered and haven’t sent yet comes in afterwards.',
    );
    expect(
      sharedLine(en, 'Drive', ['Pixel', 'Mac mini']),
      'Pixel and Mac mini get this backup too, through Drive. What they’ve '
      'entered and haven’t sent yet comes in afterwards.',
    );
    expect(
      sharedLine(en, 'Drive', ['Pixel', 'Mac mini', 'iPad', 'PC']),
      'Pixel, Mac mini and 2 more get this backup too, through Drive. What '
      'they’ve entered and haven’t sent yet comes in afterwards.',
    );
    // One without a name, or none read yet: the dialog's own words.
    expect(sharedLine(en, 'Drive', ['Pixel', null]), isNull);
    expect(sharedLine(en, 'Drive', []), isNull);
  });

  setUpAll(() async {
    await _loadFont('Onest', 'assets/fonts/Onest-Variable.ttf');
    await _loadFont('Manrope', 'assets/fonts/Manrope-Variable.ttf');
    await _loadFont(
      'BetterBudget Symbols',
      'assets/fonts/BetterBudgetSymbols.ttf',
    );
    final icons =
        '${Platform.environment['FLUTTER_ROOT'] ?? '/opt/homebrew/share/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await _loadFont('MaterialIcons', icons);
  });

  for (final locale in ['en', 'mn']) {
    testWidgets('the card, in $locale', (tester) async {
      await tester.binding.setSurfaceSize(const Size(460, 560));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          locale: Locale(locale),
          localizationsDelegates: Words.localizationsDelegates,
          supportedLocales: Words.supportedLocales,
          home: Scaffold(
            backgroundColor: Mid.panel,
            body: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SinceBackupCard(since: since, year: 2026, shared: true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('restore-since')), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/restore_since_$locale.png'),
      );
    }, tags: 'picture');
  }
}
