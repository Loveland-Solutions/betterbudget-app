/// What the ledger screen's test files share: the demo ledger pumped at a
/// window's size, and the small moves their tests make. Split out of one
/// 17,000-line file so the page files run side by side (#767).
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:betterbudget/data/backup.dart';
import 'package:betterbudget/data/database.dart';
import 'package:betterbudget/data/problem_log.dart';
import 'package:betterbudget/domain/budget.dart' show Budget;
import 'package:betterbudget/domain/ledger.dart';
import 'package:betterbudget/ui/amount_input.dart';
import 'package:betterbudget/ui/fit_window.dart';
import 'package:betterbudget/ui/headed_section.dart';
import 'package:betterbudget/ui/ledger_screen.dart';
import 'package:betterbudget/ui/schemes.dart';
import 'package:betterbudget/ui/theme.dart';
import 'package:betterbudget/ui/window_title_area.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/link.dart' show LinkDelegate;
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'drawings/recorder.dart' show commandKey, drawnAsMac;

Future<void> _loadFont(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  await (FontLoader(
    family,
  )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
}

/// Stands in for the system's open and save dialogs.
class FakeDialogs extends FileSelectorPlatform {
  String? openPath;
  String? savePath;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async => openPath == null ? null : XFile(openPath!);

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async => savePath == null ? null : FileSaveLocation(savePath!);
}

/// A plan's sentence isn't on a Budget row (#483): it is said when the
/// row's name, its state word or its Assigned is pointed at. Finds the
/// tooltips with [text] as one of their lines.
Finder saidOnPoint(String text) => find.byWidgetPredicate(
  (w) => w is Tooltip && (w.message ?? '').split('\n').contains(text),
);

/// What every ledger test file runs first: the fonts the goldens are drawn
/// in, and one in-memory database per test without drift's warning.
void setUpLedgerTests() {
  // Each test starts in the app's own colors: one that turns light mode on
  // doesn't leave it on for the tests after it.
  setUp(() => Mid.palette = Palette.of(defaultScheme, Brightness.dark));
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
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
}

/// TDB Checking's rows: a row's id is whatever it was given, so the
/// account is found by its name.
({List<RegisterRow> posted, List<RegisterRow> scheduled}) checking(
  LedgerData data,
) => data.registerFor(
  data.accounts.values.singleWhere((a) => a.name == 'TDB Checking').id,
);

Future<AppDatabase> pumpLedger(
  WidgetTester tester, {
  Size size = const Size(1440, 900),
  ProblemLog? problems,
  bool titleArea = false,
  DateTime? today,
  Directory? programsFolder,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = AppDatabase(NativeDatabase.memory());
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        builder: (context, child) => FitWindow(
          child: titleArea
              ? WindowTitleArea(enabled: true, child: child!)
              : child!,
        ),
        home: WindowTitleArea.page(
          child: LedgerScreen(
            demo: true,
            db: db,
            clock: () => today ?? DateTime(2026, 9, 16, 10),
            problems: problems,
            programsFolder: programsFolder,
          ),
        ),
      ),
    );
    // The demo ledger loads in about 300 ms here; a slower machine (GitHub's
    // check) takes longer, so wait until its accounts show.
    for (var waited = 0; waited < 10000; waited += 100) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      if (waited >= 200 && find.text('TDB Checking').evaluate().isNotEmpty) {
        break;
      }
    }
  });
  await tester.pumpAndSettle();
  return db;
}

Future<void> tidy(WidgetTester tester, AppDatabase db) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(const SizedBox());
    await db.close();
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
}

/// Types [amount] into a Budget row's Assigned and presses Enter.
Future<void> assignOnRow(
  WidgetTester tester,
  int category,
  String amount,
) async {
  final cell = find.byKey(ValueKey('assigned-$category'));
  await reveal(tester, cell);
  await tester.pumpAndSettle();
  await tester.tap(cell);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('assign-field')), amount);
  await tester.runAsync(() async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await settle(tester);
}

/// Opens a page from the sidebar, scrolled to first: with the accounts
/// unfolded under Ledger, the pages below them can be out of view.
Future<void> openSection(WidgetTester tester, String name) async {
  final item = find.byKey(ValueKey('section-$name'));
  await tester.ensureVisible(item);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

/// Clicks bar [i] of Projected Balance: its sum takes the transactions'
/// place.
Future<void> openBar(WidgetTester tester, [int i = 0]) async {
  await tester.tap(find.byKey(ValueKey('forecast-pick-$i')));
  await tester.pumpAndSettle();
}

/// TDB Checking as a wallet. A bank account has the Projected Balance bars
/// (#405); the chart beside the balances is a wallet's and a card's, and
/// the demo's rows are in TDB Checking.
Future<void> asWallet(WidgetTester tester, AppDatabase db) async {
  await tester.runAsync(
    () => (db.update(db.accounts)..where((a) => a.name.equals('TDB Checking')))
        .write(const AccountsCompanion(sidebarGroup: Value(LedgerGroups.cash))),
  );
  await settle(tester);
}

/// The new-transaction row opens from the Add button.
Future<void> openEntry(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('add-transaction')));
  await tester.pumpAndSettle();
}

/// A focus node by the label its widget gave it: the forecast's own
/// stops are inside a `FocusableActionDetector`, so `Focus.of` from the
/// widget's element would find an ancestor instead.
FocusNode focusNamed(WidgetTester tester, String label) {
  FocusNode? found;
  void walk(FocusNode n) {
    if (n.debugLabel == label) found = n;
    for (final child in n.children) {
      walk(child);
    }
  }

  walk(tester.binding.focusManager.rootScope);
  return found!;
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await tester.pumpAndSettle();
}

/// Ctrl (or ⌘ with [meta]) plus [key], outside the fake clock.
Future<void> chord(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
  bool meta = false,
}) => tester.runAsync(() async {
  final mod = meta ? LogicalKeyboardKey.metaLeft : commandKey;
  await tester.sendKeyDownEvent(mod);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(mod);
  await Future<void>.delayed(const Duration(milliseconds: 300));
});

/// A tap whose handler writes to the database. Menu items act a frame
/// after the tap, so pump before letting the write run.
Future<void> tapAndWait(WidgetTester tester, Finder f) async {
  // A long list scrolls: a choice in it may be under its foot.
  if (find
      .ancestor(of: f, matching: find.byType(MenuItemButton))
      .evaluate()
      .isNotEmpty) {
    await reveal(tester, f);
    await tester.pumpAndSettle();
  }
  await tester.tap(f);
  await tester.pump();
  await tester.pump();
  await settle(tester);
  await settle(tester);
}

/// A tap whose action writes several times before its toast shows.
Future<void> tapAndWrite(WidgetTester tester, Finder f) async {
  await tester.runAsync(() async {
    await tester.tap(f);
    for (var i = 0; i < 10; i++) {
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
  });
  await settle(tester);
}

final payeeCell = find.byWidgetPredicate(
  (w) => w is Text && w.data == 'Sakura Coffee' && w.style?.fontSize == 14.5,
);

Future<void> redo(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.sendKeyDownEvent(commandKey);
    if (drawnAsMac) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    } else {
      await tester.sendKeyEvent(LogicalKeyboardKey.keyY);
    }
    await tester.sendKeyUpEvent(commandKey);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await settle(tester);
}

/// A category with a monthly bill paid from TDB Checking, its bills
/// scheduled as of [scheduledOn].
Future<({int category, int checking})> billPlan(
  WidgetTester tester,
  AppDatabase db,
  String name,
  int amount,
  DateTime due, {
  DateTime? scheduledOn,
}) async => (await tester.runAsync(() async {
  final ledger = await db.loadLedger();
  final checking = ledger.balanceSheetAccounts.first.id;
  final id = await db.createCategory(name);
  await db.setCategoryPlan(
    id,
    CategoryPlan(
      categoryId: id,
      kind: PlanKind.byDate,
      amount: amount,
      start: DateTime(due.year, due.month, 1),
      due: due,
      everyMonths: 1,
      paidFrom: checking,
    ),
  );
  await db.ensurePlanBills(scheduledOn ?? DateTime(2026, 9, 10), only: id);
  await db.ensurePlanBills(DateTime(2026, 9, 16), only: id);
  return (category: id, checking: checking);
}))!;

/// What a Budget row's amount reads, with both its figures when it says one
/// "of" another (#856).
String amountOf(WidgetTester tester, String key) => tester
    .widget<RichText>(
      find
          .descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(RichText),
          )
          .first,
    )
    .text
    .toPlainText();

/// What a category has left in September, to the cent: its row says whole
/// tugriks (#856).
Future<int> septemberLeft(WidgetTester tester, AppDatabase db, int id) async {
  final data = (await tester.runAsync(db.loadLedger))!;
  return Budget.of(
    data,
    start: DateTime(2026, 9),
    end: DateTime(2026, 9, 30),
    today: DateTime(2026, 9, 16),
  ).lines[id]!.left;
}

/// The color of the first figure of [key]'s amount.
Color? toneIn(WidgetTester tester, String key) {
  Color? found;
  tester
      .widget<RichText>(
        find
            .descendant(
              of: find.byKey(ValueKey(key)),
              matching: find.byType(RichText),
            )
            .first,
      )
      .text
      .visitChildren((span) {
        if (span is TextSpan && (span.text ?? '').contains(RegExp(r'\d'))) {
          found = span.style?.color;
          return false;
        }
        return true;
      });
  return found;
}

/// A category's row, scrolled to and opened in Edit from its ⋯.
Future<void> openEdit(WidgetTester tester, int id) async {
  final menu = find.byKey(ValueKey('category-menu-$id'));
  await tester.scrollUntilVisible(
    menu,
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await reveal(tester, menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('category-edit')));
  await tester.pumpAndSettle();
}

// A bill's Edit, opened from its row: its switch is turned and Save
// pressed (#365).
Future<void> flipBill(WidgetTester tester, int id) async {
  await openEdit(tester, id);
  final flip = find.descendant(
    of: find.byKey(ValueKey('category-editor-$id')),
    matching: find.byType(Switch),
  );
  await reveal(tester, flip);
  await tester.pumpAndSettle();
  await tester.tap(flip);
  await tester.pumpAndSettle();
  await reveal(tester, find.byKey(const ValueKey('edit-save')));
  await tapAndWrite(tester, find.byKey(const ValueKey('edit-save')));
}

Future<void> openBudget(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('section-budget')));
  await tester.pumpAndSettle();
}

// Budget by month or by a pay's paychecks: in Settings (#474), then
// back to Budget.
Future<void> budgetBy(WidgetTester tester, int? pay) async {
  await tester.tap(find.text('Settings').first);
  await tester.pumpAndSettle();
  final choice = find.byKey(
    ValueKey(pay == null ? 'budget-by-month' : 'budget-by-$pay'),
  );
  await reveal(tester, choice);
  await tester.pumpAndSettle();
  await tapAndWait(tester, choice);
  await settle(tester);
  // The sidebar's Budget: Settings has a Budget card of its own.
  await tester.ensureVisible(find.byKey(const ValueKey('section-budget')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('section-budget')));
  await tester.pumpAndSettle();
  await settle(tester);
}

Future<void> categoryMenu(WidgetTester tester, String name, String item) async {
  // With Safety net under Saved the list is a row longer than the
  // window, so an Edit lower down can leave this row scrolled away.
  if (find.text(name).hitTestable().evaluate().isEmpty) {
    await tester.drag(find.byType(ListView).last, const Offset(0, 1000));
    await tester.pumpAndSettle();
  }
  // Under the income card (#234) a lower row can sit below the list's
  // edge.
  if (find.text(name).hitTestable().evaluate().isEmpty) {
    await reveal(tester, find.text(name));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text(name), buttons: kSecondaryButton);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(item)));
  await tester.pumpAndSettle();
}

/// Edit, from a category's menu: everything about it, under its row.
Future<void> editCategory(WidgetTester tester, String name) =>
    categoryMenu(tester, name, 'category-edit');

/// Stands in for the browser: keeps each link it was asked to open.
class FakeBrowser extends UrlLauncherPlatform {
  final opened = <String>[];

  /// Whether the system opens it; false is a browser that wouldn't.
  bool opens = true;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  /// How many times it was asked, whether or not it opened.
  int get asked => opened.length;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return opens;
  }
}

/// The clipboard, caught: what Copy put there. Only the clipboard's calls
/// are answered, and only until the test ends.
List<String> catchClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

/// Picks one of How often's choices on the income form.
Future<void> howOften(WidgetTester tester, String item) async {
  await tester.tap(find.byKey(const ValueKey('plan-repeat')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey(item)));
  await tester.pumpAndSettle();
}

/// Backups that only count the copy kept before the one-time split (#468):
/// an in-memory ledger has no file to copy.
class KeptBackups extends Backups {
  KeptBackups(super.db);
  int kept = 0;

  @override
  Future<File> keepBeforeSplit(DateTime now) async {
    kept++;
    return File('kept');
  }
}

/// Scrolls [f] into view as `tester.ensureVisible` does, to the top of
/// the lists it's in; inside a Budget section, a little further, so it
/// sits under the section's name staying at the top (#489) rather than
/// behind it.
Future<void> reveal(WidgetTester tester, Finder f) async {
  final element = tester.element(f);
  await Scrollable.ensureVisible(element);
  final section = element.findAncestorRenderObjectOfType<RenderHeadedSection>();
  if (section == null) return;
  final position = Scrollable.of(element).position;
  final name = section.firstChild!.size.height;
  position.jumpTo(math.max(position.minScrollExtent, position.pixels - name));
}

/// What a person does before clicking [f]: scrolls only if it can't be
/// clicked where it is, then waits for the scroll.
Future<void> shown(WidgetTester tester, Finder f) async {
  final box = tester.renderObject(f.first) as RenderBox;
  if (box.attached && box.hasSize) {
    final at = box.localToGlobal(box.size.center(Offset.zero));
    final hit = HitTestResult();
    tester.binding.hitTestInView(hit, at, tester.view.viewId);
    if (hit.path.any((e) => identical(e.target, box))) return;
  }
  await reveal(tester, f);
  await tester.pumpAndSettle();
}

/// A row lit in gold just now (#546); every row has a [SavedGlow], unlit.
final litGlowFinder = find.byWidgetPredicate(
  (w) => w is SavedGlow && w.glow != null,
);

/// Which of the screen's text fields is the entry row's Amount: the one
/// whose box groups an amount.
int amountAt(WidgetTester tester) => tester
    .widgetList<TextField>(find.byType(TextField))
    .toList()
    .indexWhere(
      (f) => f.inputFormatters?.any((x) => x is GroupedAmount) ?? false,
    );
