import 'dart:io';

import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/system_region.dart'
    show appleLocale, windowsLocale;
import 'package:betterbudget/domain/date_style.dart';
import 'package:betterbudget/ui/date_format.dart';
import 'package:betterbudget/ui/entry_row.dart'
    show parseEntryDate, parseRowDate;
import 'package:betterbudget/ui/language.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/theme.dart' show appTheme;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ledger_harness.dart' show setUpLedgerTests;
import 'phone_harness.dart' show pumpPhone, toBudget;

/// Dates the region's way (#107). A test that changes the style puts it back.
void main() {
  setUpLedgerTests();
  final christmas = DateTime(2026, 12, 25);
  final today = DateTime(2026, 9, 16);
  void write(DateStyle s) {
    dateStyle.value = s;
    addTearDown(() => dateStyle.value = DateStyle.yearFirst);
  }

  test('each style writes the year where it goes, and leaves it out', () {
    expect(DateStyle.yearFirst.full(christmas), '2026.12.25');
    expect(DateStyle.yearFirst.short(christmas), '12.25');
    expect(DateStyle.monthFirst.full(christmas), '12/25/2026');
    expect(DateStyle.monthFirst.short(christmas), '12/25');
    expect(DateStyle.dayFirst.full(christmas), '25/12/2026');
    expect(DateStyle.dayFirst.short(christmas), '25/12');
  });

  test('a region gets its own style; one not known, the app\'s', () {
    expect(dateStyleOf('US'), DateStyle.monthFirst);
    expect(dateStyleOf('MN'), DateStyle.yearFirst);
    expect(dateStyleOf('GB'), DateStyle.dayFirst);
    expect(dateStyleOf('ID'), DateStyle.dayFirst);
    expect(dateStyleOf(null), DateStyle.yearFirst);
  });

  test('the region is read from the system\'s name for it', () {
    expect(regionOf('en_US'), 'US');
    expect(regionOf('en-US'), 'US');
    expect(regionOf('en_US.UTF-8'), 'US');
    expect(regionOf('mn-Cyrl-MN'), 'MN');
    // American English on a Mac whose region is Mongolia.
    expect(regionOf('en_US@rg=mnzzzz'), 'MN');
    expect(regionOf('en_US@calendar=gregorian;rg=mnzzzz'), 'MN');
    expect(regionOf('en'), null);
    expect(regionOf('C'), null);
  });

  test('a typed date is read in the order dates are written', () {
    write(DateStyle.monthFirst);
    final march4 = DateTime(2026, 3, 4);
    for (final typed in [
      '03/04/2026',
      '3/4/2026',
      '3/4/26',
      '3-4-2026',
      '03/04',
      '3.4',
      // The year first says so itself, in every style.
      '2026.03.04',
      '2026-03-04',
    ]) {
      expect(parseEntryDate(typed, today), march4, reason: typed);
    }
    expect(parseEntryDate('25/12/2026', today), null);
    expect(parseEntryDate('02/30/2026', today), null);
    expect(parseEntryDate('12/25/2', today), null);

    dateStyle.value = DateStyle.dayFirst;
    expect(parseEntryDate('03/04/2026', today), DateTime(2026, 4, 3));
    expect(parseEntryDate('03/04', today), DateTime(2026, 4, 3));
    expect(parseEntryDate('2026.03.04', today), march4);
    expect(parseEntryDate('12/25/2026', today), null);
  });

  test('year first, a short year is this century, and a slash is asked', () {
    expect(parseEntryDate('26.12.25', today), christmas);
    expect(parseEntryDate('2.12.25', today), null);
    expect(parseEntryDate('12/05/26', today), null);
    expect(parseEntryDate('2026/12/25', today), christmas);
  });

  test('a new style alone is no change to a field', () {
    write(DateStyle.monthFirst);
    final c = DateText(text: '03/04/2026');
    final before = c.plain;
    dateStyle.value = DateStyle.dayFirst;
    expect(c.plain, before);
    c.text = '05/04/2026';
    expect(c.plain, isNot(before));
    c.dispose();
  });

  test('a date typed into the phone\'s calendar is read in the style', () {
    write(DateStyle.dayFirst);
    const calendar = StyledCalendar(), words = DefaultMaterialLocalizations();
    expect(
      calendar.parseCompactDate('03/04/2026', words),
      DateTime(2026, 4, 3),
    );
    expect(calendar.formatCompactDate(christmas, words), '25/12/2026');
  });

  test('a Mac says its own region', () {
    // `defaults` reads the same setting Language & Region writes.
    final set = Process.runSync('defaults', ['read', '-g', 'AppleLocale']);
    final said = appleLocale();
    expect(said, isNotNull);
    // Never written on a Mac whose region was never picked (GitHub's).
    if (set.exitCode == 0) {
      expect(regionOf(said!), regionOf('${set.stdout}'.trim()));
    }
  }, skip: !Platform.isMacOS);

  test('Windows says its Regional format', () {
    // Windows' own tool reads the same setting Language & region writes.
    final set = Process.runSync('powershell', [
      '-NoProfile',
      '-Command',
      '(Get-Culture).Name',
    ]);
    expect(windowsLocale(), '${set.stdout}'.trim());
  }, skip: !Platform.isWindows);

  test('what a style writes, it reads back, every day of a leap year', () {
    for (final s in DateStyle.values) {
      for (var i = 0; i < 366; i++) {
        final d = DateTime(2028, 1, 1 + i);
        expect(s.read(s.full(d), 2026), d);
        expect(s.read(s.short(d), 2028), d);
      }
    }
  });

  test('a month and day with no year still picks the nearer year', () {
    write(DateStyle.monthFirst);
    expect(parseRowDate('12/30', DateTime(2027, 1, 3)), DateTime(2026, 12, 30));
    expect(parseRowDate('1/5', DateTime(2026, 12, 28)), DateTime(2027, 1, 5));
  });

  test('a date typed before the change still says the same day', () {
    write(DateStyle.monthFirst);
    final one = DateText(text: '03/04/2026'), several = DateText();
    several.text = '04/15, 1/2, not a date, 02/29';
    dateStyle.value = DateStyle.dayFirst;
    expect(one.text, '04/03/2026');
    expect(several.text, '15/04, 02/01, not a date, 29/02');
    dateStyle.value = DateStyle.yearFirst;
    expect(one.text, '2026.03.04');
    one.dispose();
    several.dispose();
  });

  test('a file\'s name keeps the year first, with no slash', () {
    write(DateStyle.monthFirst);
    expect(fileDate(christmas), '2026.12.25');
  });

  test('English sentences follow the style, Mongolian ones keep theirs', () {
    write(DateStyle.monthFirst);
    final en = lookupWords(const Locale('en'));
    final mn = lookupWords(const Locale('mn'));
    expect(sayDate(en, christmas), '12/25');
    expect(sayFullDate(en, christmas), '12/25/2026');
    expect(sayFullDate(mn, christmas), '2026 оны 12-р сарын 25');
    expect(sayNamedDate(en, christmas), 'December 25, 2026');
    expect(sayNamedDate(mn, christmas), '2026 оны 12-р сарын 25');
  });

  test('the choice is kept, and following the region is too', () async {
    final dir = Directory.systemTemp.createTempSync('date-format');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/date-format');
    final c = await DateFormatController.load(file);
    expect(c.value, null);
    await c.set(DateStyle.monthFirst);
    expect((await DateFormatController.load(file)).value, DateStyle.monthFirst);
    await c.set(null);
    expect((await DateFormatController.load(file)).value, null);
  });

  testWidgets('Settings: the region\'s dates, one picked, and ⌘Z', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    addTearDown(() => dateStyle.value = DateStyle.yearFirst);
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase(NativeDatabase.memory());
    var region = 'US';
    final dates = DateFormatController(region: () => region);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        DateFormatScope(
          controller: dates,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appTheme(),
            supportedLocales: supportedLocales,
            localizationsDelegates: Words.localizationsDelegates,
            home: LedgerScreen(
              demo: true,
              db: db,
              clock: () => DateTime(2026, 9, 16, 10),
            ),
          ),
        ),
      );
      for (
        var i = 0;
        i < 100 &&
            find.byKey(const ValueKey('add-transaction')).evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    // The rows, in a computer set to the United States.
    expect(find.textContaining(RegExp(r'^\d\d/\d\d/2026$')), findsWidgets);
    expect(find.textContaining(RegExp(r'^2026\.\d\d\.\d\d$')), findsNothing);

    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('settings-date-format'));
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing 12/25/2026 now'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('date-format-dayFirst')));
    await tester.pumpAndSettle();
    expect(dates.value, DateStyle.dayFirst);
    expect(dateStyle.value, DateStyle.dayFirst);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(dates.value, null);
    expect(dateStyle.value, DateStyle.monthFirst);

    // The region changed in the Mac's own settings, and back to the app.
    region = 'MN';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing 2026.12.25 now'), findsOneWidget);

    await tester.runAsync(() => tester.pumpWidget(const SizedBox()));
    await tester.runAsync(db.close);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('the phone\'s Settings has it too', (tester) async {
    addTearDown(() => dateStyle.value = DateStyle.yearFirst);
    final dates = DateFormatController(region: () => 'US');
    await pumpPhone(tester, dates: dates);
    await toBudget(tester);
    await tester.tap(find.byKey(const ValueKey('to-settings')));
    await tester.pumpAndSettle();
    final pick = find.byKey(const ValueKey('date-format-yearFirst'));
    await tester.scrollUntilVisible(
      pick,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Showing 12/25/2026 now'), findsOneWidget);
    await tester.tap(pick);
    await tester.pumpAndSettle();
    expect(dateStyle.value, DateStyle.yearFirst);
  });
}
