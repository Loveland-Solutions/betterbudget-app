import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'data/backup.dart';
import 'data/database.dart';
import 'data/keys.dart';
import 'data/ledger_file.dart';
import 'data/problem_log.dart';
import 'data/store_folder.dart';
import 'ui/amount_input.dart';
import 'ui/appearance.dart';
import 'ui/date_format.dart';
import 'ui/language.dart';
import 'ui/phone/phone_app.dart';
import 'ui/phone/phone_start.dart';
import 'ui/startup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A sum in an amount box shows its answer once the box is left (#547).
  SumAnswers.watch();
  // Restore opens the backup it's about to put back as a second database,
  // briefly, to check it.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // Before anything asks where the app's folder is.
  useStoreFolderIfPackaged();

  final dir = await getApplicationSupportDirectory();
  // A phone records and checks (ADR 0005); it never holds the ledger itself.
  if (Platform.isAndroid || Platform.isIOS) {
    usePhoneColors();
    final keys = KeyStore();
    // A phone with a key was in use before it had Settings (#534 piece 5).
    var inUse = false;
    try {
      inUse = await keys.readDataKey() != null;
    } catch (_) {
      // No store to read: as a phone started fresh.
    }
    final appearance = await AppearanceController.loadForPhone(
      File('${dir.path}/appearance'),
      inUse: inUse,
    );
    final language = await LanguageController.load(
      File('${dir.path}/language'),
    );
    final dates = await DateFormatController.load(
      File('${dir.path}/date-format'),
    );
    runApp(
      AppearanceScope(
        controller: appearance,
        child: LanguageScope(
          controller: language,
          child: DateFormatScope(
            controller: dates,
            child: PhoneFrame(
              child: PhoneStart(keys: keys, dir: dir),
            ),
          ),
        ),
      ),
    );
    return;
  }
  // Light, dark or the system's, chosen in Settings; known before the ledger
  // opens so the recovery-key screens match too.
  final appearance = await AppearanceController.load(
    File('${dir.path}/appearance'),
  );
  // English, Mongolian or the system's; the same small-file arrangement.
  final language = await LanguageController.load(File('${dir.path}/language'));
  // Dates the region's way, or as picked in Settings.
  final dates = await DateFormatController.load(
    File('${dir.path}/date-format'),
  );
  // Before anything opens it: a ledger under its earlier name gets the new one.
  final ledgerFile = await ledgerFileIn(dir);
  runApp(
    AppearanceScope(
      controller: appearance,
      child: LanguageScope(
        controller: language,
        child: DateFormatScope(
          controller: dates,
          child: BetterBudgetStartup(
            store: KeyStore(),
            ledgerFile: ledgerFile,
            // Beside the ledger, plain, so it's there when the ledger won't
            // open (#294).
            problems: ProblemLog(File('${dir.path}/problems')),
            open: (dataKey) async {
              final db = await AppDatabase.openEncrypted(dataKey);
              final backups = Backups(db, dataKey: dataKey);
              final ConversionReport report;
              try {
                report = await backups.convertPlainBackups();
              } catch (_) {
                // Try again opens it afresh; this one mustn't stay open beside.
                await db.close();
                rethrow;
              }
              return (
                db: db,
                backups: backups,
                report: report,
                // One copy a day beside the database (14 days, plus the first
                // of each of 12 months). Checked hourly too, for an app left
                // open past midnight.
                startDaily: () {
                  unawaited(backups.runDaily(DateTime.now()));
                  Timer.periodic(
                    const Duration(hours: 1),
                    (_) => backups.runDaily(DateTime.now()),
                  );
                },
              );
            },
          ),
        ),
      ),
    ),
  );
}
