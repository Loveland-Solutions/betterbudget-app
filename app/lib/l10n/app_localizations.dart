import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_mn.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of Words
/// returned by `Words.of(context)`.
///
/// Applications need to include `Words.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: Words.localizationsDelegates,
///   supportedLocales: Words.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the Words.supportedLocales
/// property.
abstract class Words {
  Words(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static Words of(BuildContext context) {
    return Localizations.of<Words>(context, Words)!;
  }

  static const LocalizationsDelegate<Words> delegate = _WordsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('mn'),
  ];

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @languageSameAsMac.
  ///
  /// In en, this message translates to:
  /// **'Same as this Mac'**
  String get languageSameAsMac;

  /// No description provided for @languageSameAsWindows.
  ///
  /// In en, this message translates to:
  /// **'Same as Windows'**
  String get languageSameAsWindows;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageMongolian.
  ///
  /// In en, this message translates to:
  /// **'Монгол'**
  String get languageMongolian;

  /// No description provided for @languageShowingNow.
  ///
  /// In en, this message translates to:
  /// **'Showing {language} now · changes when {system} does'**
  String languageShowingNow(String language, String system);

  /// No description provided for @languageUndoLabel.
  ///
  /// In en, this message translates to:
  /// **'Language: {choice}'**
  String languageUndoLabel(String choice);

  /// Settings, computer and phone: heading over how dates are written (Same as this Mac, 2026.12.25, 12/25/2026, 25/12/2026).
  ///
  /// In en, this message translates to:
  /// **'Date format'**
  String get dateFormatTitle;

  /// What Undo names after Settings' Date format is changed. choice is like 12/25/2026, or Same as this Mac.
  ///
  /// In en, this message translates to:
  /// **'Date format: {choice}'**
  String dateFormatUndoLabel(String choice);

  /// No description provided for @theMac.
  ///
  /// In en, this message translates to:
  /// **'the Mac'**
  String get theMac;

  /// No description provided for @windowsName.
  ///
  /// In en, this message translates to:
  /// **'Windows'**
  String get windowsName;

  /// A date inside a sentence or list, year left out. date is in numbers as Settings' Date format writes it (09.16, 09/16).
  ///
  /// In en, this message translates to:
  /// **'{date}'**
  String dayMonth(String date, int monthNumber, int dayNumber);

  /// A full date inside a sentence or list. date is in numbers as Settings' Date format writes it (2026.09.16, 09/16/2026).
  ///
  /// In en, this message translates to:
  /// **'{date}'**
  String dayMonthYear(String date, String year, int monthNumber, int dayNumber);

  /// A full date with its month's name, where the same numbers could be two dates (Import's Day first or Month first).
  ///
  /// In en, this message translates to:
  /// **'{month} {dayNumber}, {year}'**
  String dayNamedMonth(
    String month,
    String year,
    int monthNumber,
    int dayNumber,
  );

  /// The calendar's title.
  ///
  /// In en, this message translates to:
  /// **'{month} {year}'**
  String calendarMonth(String month, String year, int monthNumber);

  /// Twelve month names separated by |. Mongolian numbers its months, so its value is unused there.
  ///
  /// In en, this message translates to:
  /// **'January|February|March|April|May|June|July|August|September|October|November|December'**
  String get monthNames;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// Button in the “Where is your ledger?” dialog: go on with the empty ledger.
  ///
  /// In en, this message translates to:
  /// **'Start empty'**
  String get ledgerStartEmpty;

  /// Toast and undo-menu label after something new is added. name is a payee, account or category name.
  ///
  /// In en, this message translates to:
  /// **'{name} added'**
  String ledgerAdded(String name);

  /// Clause of the toast after a row is added, after " · ": the account's opening balance already holds the row's money, so it counts twice.
  ///
  /// In en, this message translates to:
  /// **'it’s dated on or before the opening balance ({amount} on {date}), which already counts it'**
  String ledgerOpeningCountsIt(String amount, String date);

  /// Clause of the toast after a row is added, after " · ": the opening balance of the named account (a transfer's other account, or the row's own in All accounts) already holds the row's money.
  ///
  /// In en, this message translates to:
  /// **'it’s dated on or before the opening balance of {account} ({amount} on {date}), which already counts it'**
  String ledgerOpeningOfCountsIt(String account, String amount, String date);

  /// Button on that toast when a transfer is already in both accounts' opening balances.
  ///
  /// In en, this message translates to:
  /// **'Take it out of both opening balances'**
  String get ledgerTakeOutOfBothOpenings;

  /// Toast and undo label after both accounts' opening balances were moved before a typed transfer; one per account, joined by " · ".
  ///
  /// In en, this message translates to:
  /// **'Opening balance of {account} now {amount} on {date}'**
  String ledgerOpeningOfNow(String account, String amount, String date);

  /// Clause of the toast after a row is deleted or its amount changed, after " · ": the row had been taken out of the account's opening balance (Take it out of the opening balance).
  ///
  /// In en, this message translates to:
  /// **'it was taken out of the opening balance'**
  String get ledgerOpeningTookIt;

  /// The same, naming the account: a transfer's other account, or All accounts.
  ///
  /// In en, this message translates to:
  /// **'it was taken out of the opening balance of {account}'**
  String ledgerOpeningOfTookIt(String account);

  /// The same for a transfer taken out of both accounts' opening balances.
  ///
  /// In en, this message translates to:
  /// **'Correct both opening balances'**
  String get ledgerCorrectBothOpenings;

  /// Button on the toast after a row taken out of the opening balance is deleted: the balance takes the row's money back. amount is where the balance comes to.
  ///
  /// In en, this message translates to:
  /// **'Opening balance back to {amount}'**
  String ledgerOpeningBackTo(String amount);

  /// Button on the toast after the amount of a row taken out of the opening balance changes: the balance comes to amount, as if the new amount had been taken out.
  ///
  /// In en, this message translates to:
  /// **'Make the opening balance {amount}'**
  String ledgerMakeOpening(String amount);

  /// Clause of the remember popup, after " · ", when it also says what the payee was remembered for before.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more row filed} other{{count} more rows filed}}'**
  String ledgerMoreRowsFiled(int count);

  /// Reconcile panel button on a card or loan when the bank says more is owed: posts the difference as an adjustment row, then locks.
  ///
  /// In en, this message translates to:
  /// **'Add {amount} to what you owe and lock'**
  String rowsAdjustOwedUpAndLock(String amount);

  /// The same when the bank says less is owed.
  ///
  /// In en, this message translates to:
  /// **'Take {amount} off what you owe and lock'**
  String rowsAdjustOwedDownAndLock(String amount);

  /// Button on that toast: the opening balance moves before the row, less its amount.
  ///
  /// In en, this message translates to:
  /// **'Take it out of the opening balance'**
  String get ledgerTakeOutOfOpening;

  /// Toast and undo label after the opening balance was moved before a typed row.
  ///
  /// In en, this message translates to:
  /// **'Opening balance now {amount} on {date}'**
  String ledgerOpeningNow(String amount, String date);

  /// Toast after a transaction is added from All accounts. name is the payee; account is the account it went into.
  ///
  /// In en, this message translates to:
  /// **'{name} added to {account}'**
  String ledgerAddedTo(String name, String account);

  /// Part of a toast, after " · ": the category typed in the row did not exist and was made.
  ///
  /// In en, this message translates to:
  /// **'new category “{name}”'**
  String ledgerNewCategory(String name);

  /// Part of a toast, after " · ": the new transaction is dated in the future. date is a full date.
  ///
  /// In en, this message translates to:
  /// **'scheduled for {date}'**
  String ledgerScheduledFor(String date);

  /// Part of a toast, after " · ": the saved row is hidden by the search or filter in force.
  ///
  /// In en, this message translates to:
  /// **'not in this view'**
  String get ledgerNotInThisView;

  /// Toast after a future-dated transaction is added. date is a full date.
  ///
  /// In en, this message translates to:
  /// **'Scheduled for {date} · not in balances until confirmed'**
  String ledgerScheduledToast(String date);

  /// Plain popup when a setting or a payee couldn't be written. The technical reason is behind Show details, not in this line.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save that change'**
  String get ledgerCouldntSave;

  /// Plain popup when the entry row couldn't be saved; reason is one of the app's own sentences, e.g. that the row is reconciled.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save: {reason}'**
  String ledgerCouldntSaveBecause(String reason);

  /// Button on the plain popup that says something didn't happen: shows the technical reason under it.
  ///
  /// In en, this message translates to:
  /// **'Show details'**
  String get ledgerShowDetails;

  /// The same button once the technical reason is showing: puts it away again.
  ///
  /// In en, this message translates to:
  /// **'Hide details'**
  String get ledgerHideDetails;

  /// Toast when Undo is pressed on an older toast. shortcut is ⌘Z or Ctrl+Z.
  ///
  /// In en, this message translates to:
  /// **'Undo the newer changes first · {shortcut}'**
  String ledgerUndoNewerFirst(String shortcut);

  /// Toast when ⌘Z is pressed with nothing to undo.
  ///
  /// In en, this message translates to:
  /// **'Nothing to undo'**
  String get ledgerNothingToUndo;

  /// Toast when ⌘⇧Z is pressed with nothing to redo.
  ///
  /// In en, this message translates to:
  /// **'Nothing to redo'**
  String get ledgerNothingToRedo;

  /// Popup when undo fails because the data changed. action is the undo label, e.g. "Coffee added", or "Filed under Bank fees" with the row's payee on the line under it.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t undo “{action}” · it was changed afterwards'**
  String ledgerCouldntUndo(String action);

  /// Popup when redo fails because the data changed. action is the undo label, e.g. "Coffee added", or "Filed under Bank fees" with the row's payee on the line under it.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t redo “{action}” · it was changed afterwards'**
  String ledgerCouldntRedo(String action);

  /// Popup after ⌘Z. action is what was undone, e.g. "Coffee added", or "Filed under Bank fees" with the row's payee on the line under it.
  ///
  /// In en, this message translates to:
  /// **'Undone · {action}'**
  String ledgerUndone(String action);

  /// Popup after ⌘⇧Z. action is what was redone, e.g. "Coffee added", or "Filed under Bank fees" with the row's payee on the line under it.
  ///
  /// In en, this message translates to:
  /// **'Redone · {action}'**
  String ledgerRedone(String action);

  /// Button at the top right of the popup card, in the page's bottom-right corner.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get ledgerUndo;

  /// Toast when leaving a row that has unsaved edits.
  ///
  /// In en, this message translates to:
  /// **'Save or cancel the open row first'**
  String get ledgerSaveOrDiscard;

  /// Undo-menu label after a scheduled transaction is confirmed. name is the payee.
  ///
  /// In en, this message translates to:
  /// **'{name} confirmed'**
  String ledgerConfirmed(String name);

  /// Toast start after a scheduled transaction is confirmed. when is "early" if confirmed before its date, else "other". amount is money like ₮45,000.
  ///
  /// In en, this message translates to:
  /// **'{when, select, early{{name} confirmed early · {amount}} other{{name} confirmed · {amount}}}'**
  String ledgerConfirmedAmount(String when, String name, String amount);

  /// Toast start after a scheduled transaction is confirmed for a different amount than planned. when is "early" or "other". amount and planned are money.
  ///
  /// In en, this message translates to:
  /// **'{when, select, early{{name} confirmed early · {amount}, planned {planned}} other{{name} confirmed · {amount}, planned {planned}}}'**
  String ledgerConfirmedAmountPlanned(
    String when,
    String name,
    String amount,
    String planned,
  );

  /// Part of the confirm toast, after " · ": part paid, the rest stays scheduled. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'{amount} still owed, due {date}'**
  String ledgerStillOwed(String amount, String date);

  /// Part of the confirm toast, after " · ": the confirmed row is dated today, not its planned day.
  ///
  /// In en, this message translates to:
  /// **'entered today, {date}'**
  String ledgerPostedToday(String date);

  /// Part of the confirm toast, after " · ": the confirmed row got a date other than planned.
  ///
  /// In en, this message translates to:
  /// **'entered {date}'**
  String ledgerPostedOn(String date);

  /// Part of the confirm toast, after " · ": a bill came in under its estimate.
  ///
  /// In en, this message translates to:
  /// **'{amount} under the estimate · lower it on the Budget page'**
  String ledgerUnderEstimate(String amount);

  /// Undo-menu label after a transaction is edited. name is the payee.
  ///
  /// In en, this message translates to:
  /// **'{name} edited'**
  String ledgerEdited(String name);

  /// Toast when an edit moves a transaction to a future date. date is a full date.
  ///
  /// In en, this message translates to:
  /// **'Moved to {date} · now scheduled, out of balances until confirmed'**
  String ledgerMovedToFuture(String date);

  /// Toast after a transaction is edited.
  ///
  /// In en, this message translates to:
  /// **'Changes saved'**
  String get ledgerChangesSaved;

  /// Reconcile panel, under the statement date field. example is today as month.day, e.g. 09.30.
  ///
  /// In en, this message translates to:
  /// **'Enter the date like {example}'**
  String ledgerTypeADate(String example);

  /// Reconcile panel, under the statement date field.
  ///
  /// In en, this message translates to:
  /// **'The statement can’t be after today'**
  String get ledgerStatementAfterToday;

  /// Reconcile panel, under the statement date field. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'Already reconciled through {date}'**
  String ledgerAlreadyReconciled(String date);

  /// Toast when the rows changed while reconciling.
  ///
  /// In en, this message translates to:
  /// **'The cleared rows changed · check the difference again'**
  String get ledgerClearedRowsChanged;

  /// Toast and undo-menu label after a reconcile. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'{account} reconciled through {date}'**
  String ledgerReconciledThrough(String account, String date);

  /// Part of the reconcile toast, after " · ": how many rows were locked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 locked} other{{count} locked}}'**
  String ledgerLocked(int count);

  /// Part of the reconcile toast, after " · ": a row making up the difference was added.
  ///
  /// In en, this message translates to:
  /// **'{amount} adjustment added'**
  String ledgerAdjustmentAdded(String amount);

  /// Toast and undo-menu label after the latest reconcile is taken back. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'Reconcile of {date} undone'**
  String ledgerReconcileUndone(String date);

  /// Part of the undo-reconcile toast, after " · ".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row back to cleared} other{{count} rows back to cleared}}'**
  String ledgerBackToCleared(int count);

  /// Undo-menu label after a row is marked cleared (the bank has it). name is the payee.
  ///
  /// In en, this message translates to:
  /// **'{name} marked cleared'**
  String ledgerMarkedCleared(String name);

  /// Undo-menu label after a row is marked uncleared (pending). name is the payee.
  ///
  /// In en, this message translates to:
  /// **'{name} marked uncleared'**
  String ledgerMarkedUncleared(String name);

  /// Toast when Delete is pressed on a transfer reconciled in the other account.
  ///
  /// In en, this message translates to:
  /// **'Can’t delete · this transfer is reconciled in {account}'**
  String ledgerCantDeleteTransfer(String account);

  /// Popup when C is pressed on a reconciled row.
  ///
  /// In en, this message translates to:
  /// **'Can’t mark it uncleared · it matches a bank statement'**
  String get ledgerCantUnclearReconciled;

  /// Toast when Delete is pressed on a reconciled row.
  ///
  /// In en, this message translates to:
  /// **'Can’t delete · it matches a bank statement'**
  String get ledgerCantDeleteReconciled;

  /// Toast and undo-menu label after a row, category or account is deleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted'**
  String ledgerDeleted(String name);

  /// Toast when moving a row to another account is refused; reason comes from the app.
  ///
  /// In en, this message translates to:
  /// **'Can’t move · {reason}'**
  String ledgerCantMove(String reason);

  /// Toast when moving a row to another account failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t move it'**
  String get ledgerCouldntMove;

  /// Toast and undo-menu label after a row is moved to another account. name is the payee.
  ///
  /// In en, this message translates to:
  /// **'{name} moved to {account}'**
  String ledgerMovedTo(String name, String account);

  /// Button on the toast after a row is moved to another account: opens that account with the row chosen.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get ledgerShowMoved;

  /// Toast after a transfer is moved to another account. payee is the account the money went to.
  ///
  /// In en, this message translates to:
  /// **'Transfer to {payee} moved to {account}'**
  String ledgerTransferToMovedTo(String payee, String account);

  /// Toast after a transfer is moved to another account. payee is the account the money came from.
  ///
  /// In en, this message translates to:
  /// **'Transfer from {payee} moved to {account}'**
  String ledgerTransferFromMovedTo(String payee, String account);

  /// Part of the move toast, after " · ": the moved row starts uncleared in its new account.
  ///
  /// In en, this message translates to:
  /// **'uncleared there until it clears'**
  String get ledgerUnclearedThere;

  /// Toast when pay setup is opened with no bank account.
  ///
  /// In en, this message translates to:
  /// **'Add a bank account first'**
  String get ledgerAddBankAccountFirst;

  /// Undo-menu label after a pay schedule is stopped.
  ///
  /// In en, this message translates to:
  /// **'Regular income stopped'**
  String get ledgerPayStopped;

  /// Toast after a pay schedule is stopped.
  ///
  /// In en, this message translates to:
  /// **'Not counting on this income any more · past paydays stay'**
  String get ledgerPayStoppedToast;

  /// Toast after stopping a pay and moving the categories per it. how is "Every month" or "Every pay period · Jenny".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Not counting on this income any more · 1 category now {how}} other{Not counting on this income any more · {count} categories now {how}}}'**
  String ledgerPayStoppedMoved(int count, String how);

  /// Toast and undo-menu label after a pay schedule is saved.
  ///
  /// In en, this message translates to:
  /// **'Regular income saved'**
  String get ledgerPaySaved;

  /// Toast after a pay schedule is saved. date is a full date.
  ///
  /// In en, this message translates to:
  /// **'Regular income saved · next payday {date}'**
  String ledgerPaySavedNext(String date);

  /// Undo-menu label after "I don’t have regular pay" is chosen.
  ///
  /// In en, this message translates to:
  /// **'No regular income'**
  String get ledgerNoRegularPay;

  /// Undo-menu label after Settings → "ask again" for pay.
  ///
  /// In en, this message translates to:
  /// **'Asking for regular income again'**
  String get ledgerAskingForPayAgain;

  /// Toast after "I don’t have regular pay" is chosen.
  ///
  /// In en, this message translates to:
  /// **'No regular income · the app won’t ask for it · the Budget page’s Income tab changes this'**
  String get ledgerNoRegularPayToast;

  /// Toast after Settings → ask for pay again.
  ///
  /// In en, this message translates to:
  /// **'The forecast will ask for your regular income again'**
  String get ledgerAskForPayAgainToast;

  /// Undo-menu label (no toast): the Budget page is now viewed by calendar month.
  ///
  /// In en, this message translates to:
  /// **'Budget viewed by month'**
  String get ledgerBudgetByMonth;

  /// Undo-menu label (no toast): the Budget page is now viewed by one pay's periods, named by the pay.
  ///
  /// In en, this message translates to:
  /// **'Budget viewed by pay period · {name}'**
  String ledgerBudgetByPayPeriod(String name);

  /// Settings → Appearance card, title.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get ledgerAppearanceTitle;

  /// Settings → Appearance card, choice button: light colors.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get ledgerAppearanceLight;

  /// Settings → Appearance card, choice button: dark colors.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get ledgerAppearanceDark;

  /// Undo-menu label after the appearance is changed. choice is the button chosen, e.g. "Dark".
  ///
  /// In en, this message translates to:
  /// **'Appearance: {choice}'**
  String ledgerAppearanceUndoLabel(String choice);

  /// Settings → Appearance card, under the choices when following the system. system is "the Mac" or "Windows".
  ///
  /// In en, this message translates to:
  /// **'Showing light now · changes when {system} does'**
  String ledgerShowingLightNow(String system);

  /// Settings → Appearance card, under the choices when following the system. system is "the Mac" or "Windows".
  ///
  /// In en, this message translates to:
  /// **'Showing dark now · changes when {system} does'**
  String ledgerShowingDarkNow(String system);

  /// Title of the All accounts register.
  ///
  /// In en, this message translates to:
  /// **'All accounts'**
  String get ledgerAllAccounts;

  /// All accounts, filter chip above the rows: showing one category.
  ///
  /// In en, this message translates to:
  /// **'Category: {name}'**
  String ledgerCategoryChip(String name);

  /// All accounts, filter chip above the rows: a payee's rows that are in a category other than the one it fills, opened from its card on the Payees page.
  ///
  /// In en, this message translates to:
  /// **'«{payee}» rows not in {category}'**
  String ledgerPayeeRowsChip(String payee, String category);

  /// Green button in the register's tab row: opens the entry row to type a transaction.
  ///
  /// In en, this message translates to:
  /// **'Manually add a transaction'**
  String get ledgerAdd;

  /// All accounts, beside the category chip: how many posted rows show. Followed by " · " and the total.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row} other{{count} rows}}'**
  String ledgerFilterRows(int count);

  /// All accounts, beside the category chip: the category’s total. kind is received / paidBack (Income) or spent / refunded (spending).
  ///
  /// In en, this message translates to:
  /// **'{kind, select, received{{amount} received} paidBack{{amount} paid back} refunded{{amount} refunded} other{{amount} spent}}'**
  String ledgerFilterTotal(String kind, String amount);

  /// Like ledgerFilterTotal, over all time: date is the first row’s full date.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, received{{amount} received since {date}} paidBack{{amount} paid back since {date}} refunded{{amount} refunded since {date}} other{{amount} spent since {date}}}'**
  String ledgerFilterTotalSince(String kind, String amount, String date);

  /// All accounts, after the category total and " · ": future rows not in the total.
  ///
  /// In en, this message translates to:
  /// **'{count} scheduled'**
  String ledgerFilterScheduled(int count);

  /// Toast when adding an account failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t add the account'**
  String get ledgerCouldntAddAccount;

  /// Toast when a new card's interest rate couldn't be saved; the account itself was added.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t keep the interest rate. The account was added; type the rate on Savings, step 2.'**
  String get ledgerCouldntKeepRate;

  /// Toast when a new account’s starting balance failed to save.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the balance'**
  String get ledgerCouldntSaveBalance;

  /// Toast when a change to an account failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t change the account'**
  String get ledgerCouldntChangeAccount;

  /// Toast when saving or stopping pay failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t change the regular income'**
  String get ledgerCouldntChangePay;

  /// Toast when switching budget by month / pay period failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t change the budget period'**
  String get ledgerCouldntChangeBudgetPeriod;

  /// Toast when a change to a category failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t change the category'**
  String get ledgerCouldntChangeCategory;

  /// Toast and undo-menu label after an account or category is renamed.
  ///
  /// In en, this message translates to:
  /// **'Renamed {old} to {name}'**
  String ledgerRenamed(String old, String name);

  /// Toast and undo-menu label after an account’s kind is changed to owed money.
  ///
  /// In en, this message translates to:
  /// **'{name} is now a credit card or loan'**
  String ledgerIsNowCardOrLoan(String name);

  /// Toast and undo-menu label after an account’s kind is changed to a bank account.
  ///
  /// In en, this message translates to:
  /// **'{name} is now a bank account'**
  String ledgerIsNowBankAccount(String name);

  /// Part of the change-kind toast, after " · ": the starting balance’s sign changed too.
  ///
  /// In en, this message translates to:
  /// **'its opening balance flipped with it'**
  String get ledgerOpeningBalanceFlipped;

  /// Title of the warning before archiving an account that still holds money or bills.
  ///
  /// In en, this message translates to:
  /// **'Archive {name}?'**
  String ledgerArchiveTitle(String name);

  /// Button in the archive warning.
  ///
  /// In en, this message translates to:
  /// **'Archive {name}'**
  String ledgerArchiveAction(String name);

  /// Undo-menu label after an account or category is archived.
  ///
  /// In en, this message translates to:
  /// **'{name} archived'**
  String ledgerArchived(String name);

  /// Toast and undo-menu label after an account is unarchived.
  ///
  /// In en, this message translates to:
  /// **'{name} back in the sidebar'**
  String ledgerBackInSidebar(String name);

  /// Toast after an account is archived.
  ///
  /// In en, this message translates to:
  /// **'{name} archived · Settings brings it back'**
  String ledgerAccountArchivedToast(String name);

  /// Title of the warning before deleting an account.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String ledgerDeleteTitle(String name);

  /// Red button in the delete-account warning.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String ledgerDeleteAction(String name);

  /// Toast when a new category’s name is taken.
  ///
  /// In en, this message translates to:
  /// **'{name} is already a category'**
  String ledgerAlreadyCategory(String name);

  /// Toast and undo-menu label after a category is unarchived.
  ///
  /// In en, this message translates to:
  /// **'{name} back in the menus'**
  String ledgerBackInMenus(String name);

  /// Toast after a category is archived.
  ///
  /// In en, this message translates to:
  /// **'{name} archived · its rows keep it; new rows can’t pick it'**
  String ledgerCategoryArchivedToast(String name);

  /// Toast after a category is renamed onto / deleted into another.
  ///
  /// In en, this message translates to:
  /// **'{name} merged into {target}'**
  String ledgerMergedInto(String name, String target);

  /// Part of the merge toast, after " · ".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row moved} other{{count} rows moved}}'**
  String ledgerRowsMoved(int count);

  /// Toast after a category with rows is deleted; target is the category they moved to.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted · {count, plural, =1{1 row} other{{count} rows}} moved to {target}'**
  String ledgerDeletedRowsMovedTo(String name, int count, String target);

  /// Confirm button of the system save dialog for "Back up to…".
  ///
  /// In en, this message translates to:
  /// **'Back Up'**
  String get ledgerBackUpButton;

  /// Toast when the system save dialog failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the save dialog'**
  String get ledgerCouldntOpenSaveDialog;

  /// Toast when saving a backup failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t back up · check the drive has room and try again'**
  String get ledgerCouldntBackUp;

  /// Toast after a backup is saved; file is its file name.
  ///
  /// In en, this message translates to:
  /// **'Backed up · {file}'**
  String ledgerBackedUp(String file);

  /// File type name in the system open dialog for "Restore from…".
  ///
  /// In en, this message translates to:
  /// **'BetterBudget backup'**
  String get ledgerBackupFileType;

  /// Confirm button of the system open dialog for "Restore from…".
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get ledgerChoose;

  /// Toast when the system open dialog failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the file dialog'**
  String get ledgerCouldntOpenFileDialog;

  /// Toast when the chosen backup can’t be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read that backup'**
  String get ledgerCouldntReadBackup;

  /// Toast when a restore failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t restore · nothing was changed'**
  String get ledgerCouldntRestore;

  /// Toast and undo-menu label after a restore. date is a full date.
  ///
  /// In en, this message translates to:
  /// **'Restored the copy from {date}'**
  String ledgerRestoredFrom(String date);

  /// Part of the restore toast, after " · ".
  ///
  /// In en, this message translates to:
  /// **'what you had is saved'**
  String get ledgerWhatYouHadIsSaved;

  /// Erase-everything dialog: an archived account in the list of what goes.
  ///
  /// In en, this message translates to:
  /// **'{name} (archived)'**
  String ledgerArchivedName(String name);

  /// Toast when erasing everything failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t start a new ledger · nothing was changed'**
  String get ledgerCouldntStartNewLedger;

  /// Undo-menu label after everything is erased.
  ///
  /// In en, this message translates to:
  /// **'New ledger started'**
  String get ledgerNewLedgerStarted;

  /// Toast after everything is erased.
  ///
  /// In en, this message translates to:
  /// **'Everything erased · what you had is saved in Backups'**
  String get ledgerEverythingErased;

  /// Shown instead of the app when the ledger can’t be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the ledger: {error}'**
  String ledgerCouldntOpenLedger(String error);

  /// Sidebar heading over accounts with no group.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get ledgerGroupAccounts;

  /// Sidebar heading over bank accounts and cash. Kept for a ledger made before cash was its own Type.
  ///
  /// In en, this message translates to:
  /// **'Cash & bank'**
  String get ledgerGroupCashBank;

  /// Sidebar heading over bank accounts (checking, savings).
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get ledgerGroupBank;

  /// Sidebar heading over cash accounts (a wallet, a tin).
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get ledgerGroupCash;

  /// Sidebar heading over credit cards and loans.
  ///
  /// In en, this message translates to:
  /// **'Credit'**
  String get ledgerGroupCredit;

  /// Sidebar section: the accounts and their transactions.
  ///
  /// In en, this message translates to:
  /// **'Ledger'**
  String get ledgerSectionLedger;

  /// Sidebar section.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get ledgerSectionBudget;

  /// Sidebar section: steps to getting financially prepared.
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get ledgerSectionSavings;

  /// Sidebar, bottom: label over the total of all accounts.
  ///
  /// In en, this message translates to:
  /// **'Net worth'**
  String get ledgerNetWorth;

  /// Sidebar, under net worth: money in archived accounts it includes.
  ///
  /// In en, this message translates to:
  /// **'incl. {amount} in archived'**
  String ledgerInclArchived(String amount);

  /// Sidebar, small line under Net worth, shown once it has been more than 30 days since Settings → Back up to… was last used on this computer (the owner read "elsewhere" as another machine having done it: say only what this computer did). Clicking it opens Settings. days is 31 or more.
  ///
  /// In en, this message translates to:
  /// **'Last backup {days} days ago'**
  String ledgerLastCopiedElsewhere(int days);

  /// Sidebar, small line under Net worth, shown after 30 days when the ledger has never been saved somewhere other than this computer with Settings → Back up to…. Clicking it opens Settings.
  ///
  /// In en, this message translates to:
  /// **'No backup yet'**
  String get ledgerNeverCopiedElsewhere;

  /// Settings → Backups card, row label (120px wide), shown while the ledger is stored on this computer only: when it was last saved somewhere else with the Back up to… button under it.
  ///
  /// In en, this message translates to:
  /// **'Backed up'**
  String get ledgerCopiedElsewhere;

  /// Settings → Backups card, value of the Copied elsewhere row when Back up to… has never been used on this computer. Names the button below it.
  ///
  /// In en, this message translates to:
  /// **'Not yet · Back up to… saves a copy to another drive'**
  String get ledgerCopiedElsewhereNever;

  /// Tooltip on the Settings gear’s coral dot.
  ///
  /// In en, this message translates to:
  /// **'The daily copy is failing'**
  String get ledgerDailyCopyFailing;

  /// Sidebar item and title of the Settings page.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get ledgerSettings;

  /// Sidebar item above Settings, and a line at the foot of the phone's Budget screen: opens lls.mn's contact form in the browser, with the app's version and the system filled in.
  ///
  /// In en, this message translates to:
  /// **'Send feedback…'**
  String get reportProblem;

  /// Failure popup when Send feedback… couldn't open the browser; says where to find the form instead.
  ///
  /// In en, this message translates to:
  /// **'The browser didn’t open. The form is at lls.mn/en/contact.'**
  String get reportProblemFailed;

  /// Button beside a failure's opened Details (the popup's and the screen shown when the ledger won't open): copies the failure's line and the technical reason, to paste into the Send feedback… form.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get detailsCopy;

  /// The Copy button beside a failure's Details, for two seconds after it copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get detailsCopied;

  /// Settings on a computer, and a line and page title at the foot of the phone's Budget: the record of problems the app ran into on this device (#294), shown only while it holds something.
  ///
  /// In en, this message translates to:
  /// **'Recent problems'**
  String get recentProblemsTitle;

  /// Settings → Recent problems, under the title. Copy all is the button below; Send feedback… is the line at the foot of the sidebar.
  ///
  /// In en, this message translates to:
  /// **'Kept on this computer only. To send them to us, choose Copy all, then paste them into the form that Send feedback… opens.'**
  String get recentProblemsNote;

  /// The phone's Recent problems page, under the title. Copy all and Send feedback… are the buttons below.
  ///
  /// In en, this message translates to:
  /// **'Kept on this phone only. To send them to us, choose Copy all, then Send feedback…, and paste them into the form it opens.'**
  String get phoneRecentProblemsNote;

  /// Recent problems: copies every problem kept (time, version, message, reason) to paste into the Send feedback… form. Reads Copied for two seconds after.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get recentProblemsCopyAll;

  /// Settings → Recent problems, under the newest five, when more are kept.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 earlier problem is in Copy all.} other{{count} earlier problems are in Copy all.}}'**
  String recentProblemsMore(int count);

  /// Kept in the phone's Recent problems when the folder chosen earlier couldn't be asked for, and the phone asked for the folder again.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t find the folder chosen before'**
  String get phoneProblemFolderLost;

  /// Kept in the phone's Recent problems when saving its waiting entries on the phone itself failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save this phone’s entries on the phone. While the app is open, it tries again every half minute.'**
  String get phoneProblemNotKept;

  /// Kept in Recent problems in place of the Couldn’t undo popup's line, which names the change (a payee, an amount); the record holds no amounts.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t undo a change'**
  String get problemCouldntUndo;

  /// Kept in Recent problems in place of the Couldn’t redo popup's line, which names the change; the record holds no amounts.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t redo a change'**
  String get problemCouldntRedo;

  /// Settings → Backups card, title.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get ledgerBackupsTitle;

  /// Settings → Backups card, row label (120px wide).
  ///
  /// In en, this message translates to:
  /// **'Daily copy'**
  String get ledgerDailyCopy;

  /// Settings → Backups: when a copy was made. day is Today, Yesterday or a date; time is 14:05.
  ///
  /// In en, this message translates to:
  /// **'{day} {time}'**
  String ledgerTimeAt(String day, String time);

  /// Settings → Backups card, Daily copy row, in coral: the daily copy fails. when is like "Today 14:05".
  ///
  /// In en, this message translates to:
  /// **'Failing · the last one is from {when}. Check the disk has room, and back up to another drive.'**
  String ledgerDailyCopyFailingSince(String when);

  /// Settings → Backups card, Daily copy row, in coral: the daily copy fails and none was ever made.
  ///
  /// In en, this message translates to:
  /// **'Failing. Check the disk has room, and back up to another drive.'**
  String get ledgerDailyCopyFailingNone;

  /// Settings → Backups card, Daily copy row: no copy yet.
  ///
  /// In en, this message translates to:
  /// **'None yet · one is made each day the app is open'**
  String get ledgerDailyCopyNone;

  /// Settings → Backups card, Daily copy row: when the newest was made.
  ///
  /// In en, this message translates to:
  /// **'{when} · on this computer'**
  String ledgerDailyCopyWhen(String when);

  /// Settings → Backups card, row label (120px wide): which copies are kept.
  ///
  /// In en, this message translates to:
  /// **'Kept'**
  String get ledgerKept;

  /// Settings → Backups card, Kept row.
  ///
  /// In en, this message translates to:
  /// **'The newest 14, plus the first of each month for a year'**
  String get ledgerKeptWhich;

  /// Settings → Backups card, button: save a copy to a place the user picks.
  ///
  /// In en, this message translates to:
  /// **'Back up to…'**
  String get ledgerBackUpTo;

  /// Settings → Backups card, button: put a backup back.
  ///
  /// In en, this message translates to:
  /// **'Restore from…'**
  String get ledgerRestoreFrom;

  /// Settings → Backups card, note under the buttons.
  ///
  /// In en, this message translates to:
  /// **'The daily copies are on this computer, so they won’t help if it’s lost or breaks: back up to another drive or a USB stick now and then. Restoring saves what you have first, and Undo brings it back.'**
  String get ledgerBackupsNote;

  /// Settings → Security card, title.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get ledgerSecurityTitle;

  /// Settings → Security card, when the recovery key was saved.
  ///
  /// In en, this message translates to:
  /// **'Your ledger and backups are encrypted. Your recovery key opens them on another computer, but only the copies you saved off this one (Back up to…) survive losing it. BetterBudget doesn’t keep a copy of the key.'**
  String get ledgerSecurityKeySaved;

  /// Settings → Security card, in coral, when the recovery key was never saved.
  ///
  /// In en, this message translates to:
  /// **'Your ledger and backups are encrypted. Your recovery key wasn’t saved or copied when it was shown, and BetterBudget doesn’t keep a copy: if this computer is lost, they can’t be opened.'**
  String get ledgerSecurityKeyNotSaved;

  /// Settings → Security card, button.
  ///
  /// In en, this message translates to:
  /// **'Check my recovery key…'**
  String get ledgerCheckRecoveryKey;

  /// Settings → Start over card, title.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get ledgerStartOverTitle;

  /// Settings → Start over card, text.
  ///
  /// In en, this message translates to:
  /// **'This erases every account and transaction in this ledger, so you start empty. You choose whether your categories stay. What you have now is saved in Backups first, and Undo brings it back.'**
  String get ledgerStartOverNote;

  /// Settings, bottom of the page: the app's version and, in brackets, its build number (the repo's commit count). Example: Version 0.1.0 (134).
  ///
  /// In en, this message translates to:
  /// **'Version {version} ({build})'**
  String settingsVersion(String version, String build);

  /// Settings, bottom of the page, under the version line: who helped design the app. Keep the name in Latin letters.
  ///
  /// In en, this message translates to:
  /// **'The Budget page was laid out with help from Cynthia G. Loveland.'**
  String get settingsCredit;

  /// Settings → Start over card, button.
  ///
  /// In en, this message translates to:
  /// **'Erase everything and start over…'**
  String get ledgerEraseAndStartOverButton;

  /// Restore dialog title.
  ///
  /// In en, this message translates to:
  /// **'Restore this backup?'**
  String get ledgerRestoreTitle;

  /// Restore dialog, row label (110px wide): when the backup was made.
  ///
  /// In en, this message translates to:
  /// **'Backup from'**
  String get ledgerBackupFrom;

  /// Restore dialog, row label (110px wide): what the backup holds.
  ///
  /// In en, this message translates to:
  /// **'It holds'**
  String get ledgerItHolds;

  /// Restore dialog, row label (110px wide): what the ledger holds now.
  ///
  /// In en, this message translates to:
  /// **'Here now'**
  String get ledgerHereNow;

  /// Restore dialog, row value.
  ///
  /// In en, this message translates to:
  /// **'{transactions, plural, =1{1 transaction} other{{transactions} transactions}} · {accounts, plural, =1{1 account} other{{accounts} accounts}}'**
  String ledgerCounts(int transactions, int accounts);

  /// Restore dialog, note.
  ///
  /// In en, this message translates to:
  /// **'Everything here is replaced by the backup. What you have now is saved first, and Undo brings it back.'**
  String get ledgerRestoreNote;

  /// Dialog button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get ledgerCancel;

  /// Restore dialog, main button.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get ledgerRestore;

  /// A card or loan’s balance in the sidebar and Erase-everything dialog.
  ///
  /// In en, this message translates to:
  /// **'{amount} owed'**
  String ledgerOwed(String amount);

  /// Erase-everything dialog, list of what goes.
  ///
  /// In en, this message translates to:
  /// **'Your regular income'**
  String get ledgerYourPay;

  /// Erase-everything dialog, list of what goes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reconciliation} other{{count} reconciliations}}'**
  String ledgerReconciles(int count);

  /// Erase-everything dialog, list of what goes.
  ///
  /// In en, this message translates to:
  /// **'Payees'**
  String get ledgerPayees;

  /// Erase-everything dialog, list of what goes.
  ///
  /// In en, this message translates to:
  /// **'Budget and Savings settings'**
  String get ledgerBudgetSavingsSettings;

  /// Erase-everything dialog, after the first 8 accounts.
  ///
  /// In en, this message translates to:
  /// **'+ {count, plural, =1{1 more account} other{{count} more accounts}}'**
  String ledgerMoreAccounts(int count);

  /// Erase-everything dialog, beside their date range.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction} other{{count} transactions}}'**
  String ledgerTransactionCount(int count);

  /// Erase-everything dialog title, in coral.
  ///
  /// In en, this message translates to:
  /// **'Erase everything and start over?'**
  String get ledgerEraseTitle;

  /// Erase-everything dialog, over the list of what goes.
  ///
  /// In en, this message translates to:
  /// **'All of this is erased:'**
  String get ledgerAllOfThisErased;

  /// Erase-everything dialog.
  ///
  /// In en, this message translates to:
  /// **'You start with no accounts and no money in the app.'**
  String get ledgerStartWithNothing;

  /// Erase-everything dialog, over the keep / erase choice.
  ///
  /// In en, this message translates to:
  /// **'Your {count, plural, =1{1 category} other{{count} categories}}'**
  String ledgerYourCategories(int count);

  /// Erase-everything dialog, choice: keep the categories with no rows.
  ///
  /// In en, this message translates to:
  /// **'Keep them, empty'**
  String get ledgerKeepThemEmpty;

  /// Erase-everything dialog, choice: erase the categories too.
  ///
  /// In en, this message translates to:
  /// **'Erase them too'**
  String get ledgerEraseThemToo;

  /// Erase-everything dialog, under the choice when keeping.
  ///
  /// In en, this message translates to:
  /// **'Kept with no rows in them, ready for your real accounts.'**
  String get ledgerKeptNoRows;

  /// Erase-everything dialog, under the choice when erasing.
  ///
  /// In en, this message translates to:
  /// **'You’ll add categories again on the Budget page.'**
  String get ledgerAddCategoriesAgain;

  /// Erase-everything dialog, note.
  ///
  /// In en, this message translates to:
  /// **'What you have now is saved in Backups first. Undo brings it back, and so does Restore from… later.'**
  String get ledgerEraseNote;

  /// Erase-everything dialog, red button.
  ///
  /// In en, this message translates to:
  /// **'Erase everything'**
  String get ledgerEraseEverything;

  /// Search field hint above the register (280px wide).
  ///
  /// In en, this message translates to:
  /// **'Search payee, memo, amount'**
  String get ledgerSearchHint;

  /// All accounts, filter chip: rows of the budget’s current span. period is "This month" or "This pay period"; start and end are month.day.
  ///
  /// In en, this message translates to:
  /// **'{period} · {start}–{end}'**
  String ledgerPeriodChip(String period, String start, String end);

  /// Under the row editor or as a toast: a reconciled row’s date and amount can’t change.
  ///
  /// In en, this message translates to:
  /// **'Reconciled · the date and amount match a bank statement'**
  String get ledgerDbReconciled;

  /// Under the row editor or as a toast: a transfer to the account it is in.
  ///
  /// In en, this message translates to:
  /// **'It can’t move money to its own account'**
  String get ledgerDbOwnAccount;

  /// Under the row editor: a scheduled row confirmed with a date after today.
  ///
  /// In en, this message translates to:
  /// **'It can’t be confirmed on a future date'**
  String get ledgerDbFutureConfirm;

  /// Toast after "Can’t move · ": opening balances and reconcile adjustments stay in their account.
  ///
  /// In en, this message translates to:
  /// **'An opening balance or adjustment stays put'**
  String get ledgerDbOpeningStays;

  /// Toast after "Can’t move · ": the transfer already touches the account picked.
  ///
  /// In en, this message translates to:
  /// **'It already moves money in that account'**
  String get ledgerDbAlreadyThere;

  /// Toast or editor error: the row is no longer in this account.
  ///
  /// In en, this message translates to:
  /// **'Not in this account'**
  String get ledgerDbNotInAccount;

  /// Toast after "Can’t move · ": the target isn’t an account.
  ///
  /// In en, this message translates to:
  /// **'Not an account'**
  String get ledgerDbNotAnAccount;

  /// Under the row editor: a split transaction’s amount or category.
  ///
  /// In en, this message translates to:
  /// **'Change a split’s categories in its own card'**
  String get ledgerDbSplitNotEditable;

  /// Toast after "Can’t move · ": the row changed meanwhile.
  ///
  /// In en, this message translates to:
  /// **'It was changed afterwards'**
  String get ledgerDbChangedSince;

  /// Toast when a change is refused (rare; usually a row changed in the meantime).
  ///
  /// In en, this message translates to:
  /// **'It still has rows; pick where they go'**
  String get ledgerDbStillHasRows;

  /// Toast when a change is refused (rare; usually a row changed in the meantime).
  ///
  /// In en, this message translates to:
  /// **'Not a single-category transaction'**
  String get ledgerDbNotSingleCategory;

  /// Toast when a change is refused (rare; usually a row changed in the meantime).
  ///
  /// In en, this message translates to:
  /// **'Regular income is money in'**
  String get ledgerDbPayIsIn;

  /// Toast when a change is refused (rare; usually a row changed in the meantime).
  ///
  /// In en, this message translates to:
  /// **'Not a category'**
  String get ledgerDbNotCategory;

  /// Toast when a change is refused (rare; usually a row changed in the meantime).
  ///
  /// In en, this message translates to:
  /// **'Same category'**
  String get ledgerDbSameCategory;

  /// Toast when a change is refused (rare; usually a row changed in the meantime).
  ///
  /// In en, this message translates to:
  /// **'That account was deleted'**
  String get ledgerDbAccountDeleted;

  /// Toast when a change is refused (rare; usually a row changed in the meantime).
  ///
  /// In en, this message translates to:
  /// **'Never reconciled'**
  String get ledgerDbNeverReconciled;

  /// Account header, balance sum: note beside the pending line; count = pending transactions
  ///
  /// In en, this message translates to:
  /// **'{count} not cleared yet'**
  String planNotClearedYet(int count);

  /// The phone's account header: name of the total (cleared + pending), the big number
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get planWorking;

  /// Account header on the computer, the answer of a sum written as on paper: planAccountBalance, plus or minus planUnclearedTransactions, a line, then this.
  ///
  /// In en, this message translates to:
  /// **'Working Balance'**
  String get planWorkingBalance;

  /// Account header on the computer, first line of the sum: what has cleared at the bank.
  ///
  /// In en, this message translates to:
  /// **'Account Balance'**
  String get planAccountBalance;

  /// Account header on the computer, second line of the sum: transactions entered that haven't cleared at the bank yet, added or taken away.
  ///
  /// In en, this message translates to:
  /// **'Uncleared Transactions'**
  String get planUnclearedTransactions;

  /// Account header, balance sum: name of the total on a credit card or loan
  ///
  /// In en, this message translates to:
  /// **'Owed'**
  String get planOwed;

  /// Account header, balance sum: the account was never reconciled
  ///
  /// In en, this message translates to:
  /// **'Never reconciled'**
  String get planNeverReconciled;

  /// Account header, balance sum: when the account was last reconciled; date like 09.16 / 9-р сарын 16
  ///
  /// In en, this message translates to:
  /// **'Last reconciled on {date}'**
  String planLastReconciled(String date);

  /// Account header, balance sum: button that starts reconciling
  ///
  /// In en, this message translates to:
  /// **'Reconcile'**
  String get planReconcile;

  /// Account header, forecast panel: gold note; several incomes are past due and not counted. amount like ₮2,500,000
  ///
  /// In en, this message translates to:
  /// **'+{amount} in, {count} not arrived'**
  String planLateSeveral(String amount, int count);

  /// Account header, forecast panel: gold note; an income due today has not arrived
  ///
  /// In en, this message translates to:
  /// **'+{amount} in, due today'**
  String planLateToday(String amount);

  /// Account header, forecast panel: gold note; an income is days late
  ///
  /// In en, this message translates to:
  /// **'+{amount} in, {days, plural, =1{1 day late} other{{days} days late}}'**
  String planLateDays(String amount, int days);

  /// Account header, forecast panel: after the late-income note; the late money is left out of the forecast
  ///
  /// In en, this message translates to:
  /// **' · not counted'**
  String get planLateNotCounted;

  /// Account header, forecast bill list: above the money due on the last day that the forecast leaves out, under a rule
  ///
  /// In en, this message translates to:
  /// **'Not counted: it may arrive after the payments go out.'**
  String get planNotCounted;

  /// Account header, forecast panel: headline when no bills or income are scheduled
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled'**
  String get planNothingScheduled;

  /// Account header, forecast panel (credit card): headline, the card will be overpaid after the last scheduled charge or payment
  ///
  /// In en, this message translates to:
  /// **'{amount} in credit after {date}'**
  String planCreditAfter(String amount, String date);

  /// Account header, forecast panel (credit card): headline, what will be owed after the last scheduled charge or payment
  ///
  /// In en, this message translates to:
  /// **'{amount} owed after {date}'**
  String planOwedAfterDate(String amount, String date);

  /// Account header, forecast panel (credit card): line under the headline, scheduled charges and their total
  ///
  /// In en, this message translates to:
  /// **'{charges, plural, =1{1 charge} other{{charges} charges}} · {chargeTotal} through {date}'**
  String planCardCharges(int charges, String chargeTotal, String date);

  /// Account header, forecast panel (credit card): line under the headline, scheduled payments to the card and their total
  ///
  /// In en, this message translates to:
  /// **'{payments, plural, =1{1 payment} other{{payments} payments}} · {paymentTotal} through {date}'**
  String planCardPayments(int payments, String paymentTotal, String date);

  /// Account header, forecast panel (credit card): line under the headline, scheduled charges and payments
  ///
  /// In en, this message translates to:
  /// **'{charges, plural, =1{1 charge} other{{charges} charges}} · {chargeTotal} · {payments, plural, =1{1 payment} other{{payments} payments}} · {paymentTotal} through {date}'**
  String planCardChargesPayments(
    int charges,
    String chargeTotal,
    int payments,
    String paymentTotal,
    String date,
  );

  /// Account header, forecast panel (credit card): line under the headline when nothing is scheduled
  ///
  /// In en, this message translates to:
  /// **'No charges or payments in the next 30 days'**
  String get planCardNothing;

  /// Account header, forecast panel: red headline, the balance is already below zero
  ///
  /// In en, this message translates to:
  /// **'Below zero now'**
  String get planBelowZeroNow;

  /// Account header, forecast panel: red headline, already below zero and going lower
  ///
  /// In en, this message translates to:
  /// **'Below zero now · up to {amount} short'**
  String planBelowZeroShort(String amount);

  /// Account header, forecast panel: red headline on payday, below zero unless today’s income arrives
  ///
  /// In en, this message translates to:
  /// **'Below zero now unless {amount} due today comes'**
  String planBelowZeroUnless(String amount);

  /// Account header, forecast panel: red headline on payday, money runs out on a date unless today’s income arrives
  ///
  /// In en, this message translates to:
  /// **'Runs out {date} unless {amount} due today comes'**
  String planRunsOutUnless(String date, String amount);

  /// Account header, forecast panel: red headline, the day money runs out and how short it gets
  ///
  /// In en, this message translates to:
  /// **'Runs out on {date} · up to {amount} short'**
  String planRunsOut(String date, String amount);

  /// Sidebar, tooltip on the coral dot beside an account: the day its balance first goes below zero and how far below it is that day
  ///
  /// In en, this message translates to:
  /// **'Runs out on {date} · {amount} short'**
  String planRunsOutBy(String date, String amount);

  /// Account header, the forecast's bill list: after a payday or bill the app expects from the pay plan or a category's plan past the scheduled one (not a row yet)
  ///
  /// In en, this message translates to:
  /// **'expected'**
  String get planExpected;

  /// Account header, forecast panel: after the bill count under the headline when some bills are the app's expectation past the scheduled rows (4 bills · ₮X through 12.15 · 2 of them expected)
  ///
  /// In en, this message translates to:
  /// **'{count} of them expected'**
  String planOfThemExpected(int count);

  /// Sidebar, in coral under an account's balance (#461): with what is due today, late bills among them, the account's balance goes to zero or below today. As planRunsOutZero, when the day is today.
  ///
  /// In en, this message translates to:
  /// **'Runs out today'**
  String get planRunsOutToday;

  /// Sidebar, tooltip of planRunsOutToday: as planRunsOutBy, when the day is today. {amount} is how far below zero the balance goes.
  ///
  /// In en, this message translates to:
  /// **'Runs out today · {amount} short'**
  String planRunsOutTodayBy(String amount);

  /// Account header, forecast panel: red headline when the balance lands exactly on zero that day (nothing left, nothing short yet); also the sidebar dot's tooltip
  ///
  /// In en, this message translates to:
  /// **'Runs out on {date}'**
  String planRunsOutZero(String date);

  /// Account header, forecast panel: coral line above the Forecast title when the balance goes below zero later than the span on screen reaches ({end} is the span's last day; {amount} is how far below zero it is that day); a click looks that far
  ///
  /// In en, this message translates to:
  /// **'After {end}: runs out on {date} · {amount} short'**
  String planShortAhead(String end, String date, String amount);

  /// Account header, forecast panel: the coral line above the Forecast title when the balance lands exactly on zero later than the span on screen reaches
  ///
  /// In en, this message translates to:
  /// **'After {end}: runs out on {date}'**
  String planShortAheadZero(String end, String date);

  /// Forecast, how-far-ahead buttons: run to the next payday, its pay drawn arriving. Beside 'Two paychecks'; the chart's end date says the date.
  ///
  /// In en, this message translates to:
  /// **'Next paycheck'**
  String get planSpanNextPay;

  /// Forecast, how-far-ahead buttons: run past the next payday to the one after, both paychecks drawn arriving (owner, 2026-12-15: the buttons should tell the truth).
  ///
  /// In en, this message translates to:
  /// **'Two paychecks'**
  String get planSpanTwoPays;

  /// Forecast, how-far-ahead buttons: a fixed number of days from today. Kept short: it sits in a row of buttons.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String planSpanDays(int count);

  /// Forecast, how-far-ahead buttons: a fixed number of months from today. Only shown for a ledger already set to it (6 months is no longer offered).
  ///
  /// In en, this message translates to:
  /// **'{count} months'**
  String planSpanMonths(int count);

  /// Forecast, how-far-ahead buttons: a year from today.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get planSpanYear;

  /// Forecast, how-far-ahead buttons: the last one, which opens the calendar to pick the day the forecast runs to (#397). Once a day is picked this button says that date instead, so the filled button still names the range drawn.
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get planSpanCustom;

  /// Forecast: tooltip on the Custom… button, and on the date it shows once one is picked.
  ///
  /// In en, this message translates to:
  /// **'Choose the day the forecast runs to.'**
  String get planSpanCustomTip;

  /// Forecast: what a screen reader says for the small information mark beside the word Forecast.
  ///
  /// In en, this message translates to:
  /// **'What the forecast is'**
  String get planForecastWhatLabel;

  /// Forecast tooltip, first sentence. The owner's own wording (2026-11-08). 'if the budget is followed' is what covers the money the budget plans to spend and the bills it expects before they are entered.
  ///
  /// In en, this message translates to:
  /// **'The forecast shows your financial short-term future if the budget is followed.'**
  String get planForecastWhatOne;

  /// Forecast tooltip, second sentence, after the first in the same paragraph. The owner's own wording (2026-11-08).
  ///
  /// In en, this message translates to:
  /// **'It puts scheduled payments and income on a timeline.'**
  String get planForecastWhatTwo;

  /// Forecast tooltip, second paragraph, first sentence. The owner's own wording (2026-11-08). 'working balance' is the Working line in the balances beside this card.
  ///
  /// In en, this message translates to:
  /// **'It starts with today’s working balance.'**
  String get planForecastWhatThree;

  /// Forecast, the ⓘ beside the word Forecast: the band between the line and the dashed line above it, shown only while there is one. Groceries, transport and the rest come out a day at a time rather than on a date, so they get no tick on the rail (#398).
  ///
  /// In en, this message translates to:
  /// **'The shaded band is the budget’s money that is spent each month, spread over the days.'**
  String get planForecastWhatBand;

  /// Forecast tooltip, second paragraph, second sentence. Points at the row of how-far-ahead buttons at the top right of the card.
  ///
  /// In en, this message translates to:
  /// **'You can change how far ahead it looks with the buttons above.'**
  String get planForecastWhatFour;

  /// Forecast tooltip, last paragraph (#805): pressing on the chart and dragging sideways picks a stretch of days, and letting go shows only those days, larger. The Zoom out button above the chart goes back.
  ///
  /// In en, this message translates to:
  /// **'Drag across the chart to look closer at those days.'**
  String get planForecastWhatZoom;

  /// Forecast, beside the Zoom out button while zoomed in (#805): the first and last day the chart shows, as the chart writes dates (12.05). The range buttons stay as they were, so this says which days are drawn.
  ///
  /// In en, this message translates to:
  /// **'{from}–{to}'**
  String forecastZoomedDays(String from, String to);

  /// Forecast, a button at the top right of the chart, shown only while the chart shows a stretch of days the person dragged across (#805). Clicking it shows the whole forecast again; Esc does the same.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get forecastZoomOut;

  /// Forecast, the button at the right end of the chips' row once an amount is set (#407): the amount the person asked to be warned under. Clicking it opens a box to change it.
  ///
  /// In en, this message translates to:
  /// **'Warn under {amount}'**
  String forecastWarnUnder(String amount);

  /// Forecast, the button at the right end of the chips' row while no amount is set (#407). Clicking it opens a box to type an amount the account is not to go under.
  ///
  /// In en, this message translates to:
  /// **'Warn under…'**
  String get forecastWarnUnderNone;

  /// Forecast, the box Warn under… opens (#407): its first line, over the amount field. {account} is the account's name.
  ///
  /// In en, this message translates to:
  /// **'Warn me before {account} goes under:'**
  String forecastWarnUnderAsk(String account);

  /// Forecast, the box Warn under… opens (#407): the line under the question, saying what the amount does.
  ///
  /// In en, this message translates to:
  /// **'A bar below this amount turns amber, and Accounts names the day.'**
  String get forecastWarnUnderHow;

  /// Forecast, the box Warn under… opens (#407): under the field when what was typed isn't an amount.
  ///
  /// In en, this message translates to:
  /// **'Type an amount, such as 500,000.'**
  String get forecastWarnUnderWrong;

  /// Forecast, the box Warn under… opens (#407): a button, shown only while an amount is set, that takes it away.
  ///
  /// In en, this message translates to:
  /// **'Turn off the warning'**
  String get forecastWarnUnderOff;

  /// Toast once an amount to be warned under is saved (#407).
  ///
  /// In en, this message translates to:
  /// **'Warning set: {account} under {amount}'**
  String forecastWarnUnderSet(String account, String amount);

  /// Toast once the amount to be warned under is taken away (#407).
  ///
  /// In en, this message translates to:
  /// **'Warning turned off for {account}'**
  String forecastWarnUnderCleared(String account);

  /// Sidebar, amber line under an account's balance (#407): the first day within 60 days its balance goes under the amount the person set for it.
  ///
  /// In en, this message translates to:
  /// **'Under {amount} on {date}'**
  String forecastUnderOn(String amount, String date);

  /// Sidebar, tooltip on the amber line under an account (#407): {balance} is how far under the amount the balance goes that day.
  ///
  /// In en, this message translates to:
  /// **'On {date} the balance is {balance} under the {amount} you set.'**
  String forecastUnderOnTip(String date, String balance, String amount);

  /// Sidebar, amber line under an account (#407) when the balance goes under the amount the person set today, from bills due today or late.
  ///
  /// In en, this message translates to:
  /// **'Under {amount} today'**
  String forecastUnderToday(String amount);

  /// Forecast, the line under the chart: what the bills before the end come to. Money moved to the person's own other account is NOT in this — that is planRailMoveOut. Money out keeps its minus, as everywhere else in the app.
  ///
  /// In en, this message translates to:
  /// **'Money out −{amount}'**
  String planRailOut(String amount);

  /// Forecast, the line under the chart: money going to one of the person's own other accounts before the end, such as a standing amount into savings. Neither owed to anyone nor spent, so it is counted apart from the bills. 'Transfer' is the word the register already prints on that row.
  ///
  /// In en, this message translates to:
  /// **'Transfer −{amount}'**
  String planRailMoveOut(String amount);

  /// Forecast, the line under the chart: money coming from one of the person's own other accounts before the end, such as taking some of the savings back. Not earned, so it is not money in: counting it there made a drawdown read as a small paycheck.
  ///
  /// In en, this message translates to:
  /// **'Transfer +{amount}'**
  String planRailMoveIn(String amount);

  /// Forecast, the line under the chart: how many bills are on the rail and what they come to. Money out keeps its minus. Set beside the income label with a · between; each is a whole message of its own.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment −{amount}} other{{count} payments −{amount}}}'**
  String planRailBills(int count, String amount);

  /// Forecast chart: the label inside the shaded band, at the point where it is widest, naming what the budget plans to spend. Without it a dashed line over a shaded band reads as a second scenario — a balance the household might have — rather than as their own money leaving (#398).
  ///
  /// In en, this message translates to:
  /// **'{amount} to spend'**
  String planBandLabel(String amount);

  /// Forecast, the line under the chart: what the budget plans to spend from this account before the end — groceries, transport and the rest, spread a day at a time rather than dated. It has no tick on the rail; it is the band between the line and the dashed one above it. Money out keeps its minus, as everywhere else in the app.
  ///
  /// In en, this message translates to:
  /// **'Spending −{amount}'**
  String planRailSpend(String amount);

  /// Forecast, the line under the chart: what arrives before the end that the person did not already own — a salary, a refund. Money taken from one of their own other accounts is NOT in this; that is planRailMoveIn.
  ///
  /// In en, this message translates to:
  /// **'Money in +{amount}'**
  String planRailIn(String amount);

  /// Account header, forecast panel: headline, the lowest the balance gets before next income
  ///
  /// In en, this message translates to:
  /// **'Lowest {amount} on {date}'**
  String planLowest(String amount, String date);

  /// One word set before the forecast chart's lowest balance, e.g. Lowest ₮1,342,250.
  ///
  /// In en, this message translates to:
  /// **'Lowest'**
  String get planLowestWord;

  /// Names the gray part of the area under the forecast's line: what is left of the money in the account today (#803).
  ///
  /// In en, this message translates to:
  /// **'Money you have today'**
  String get planMineName;

  /// Names the blue part of the area under the forecast's line: the part of the balance made of money that comes in after today, such as pay (#803).
  ///
  /// In en, this message translates to:
  /// **'Money in after today'**
  String get planToComeName;

  /// Set before the date of the gold dot on the forecast's line: the day the money in the account today is all spent, e.g. Today's money spent 01.15.
  ///
  /// In en, this message translates to:
  /// **'Today\'s money spent'**
  String get planMineGone;

  /// Phone, the forecast's key under its chart, beside a gold dot (#811): the day the money the account has today is all spent, as planMineGone and its date say on the computer's chart. {date} is like 01.15.
  ///
  /// In en, this message translates to:
  /// **'Today\'s money spent {date}'**
  String planMineGoneOn(String date);

  /// A line under a day's balance when pointing at the forecast: how much of it is money in the account today, e.g. ₮2,000,000 of what you have today. Tied to today, not to the day pointed at.
  ///
  /// In en, this message translates to:
  /// **'{amount} of what you have today'**
  String planMineLeft(String amount);

  /// A line under a day's balance when pointing at the forecast: how much of it is money that comes in after today, e.g. ₮5,500,000 of what comes in after today. Tied to today, not to the day pointed at.
  ///
  /// In en, this message translates to:
  /// **'{amount} of what comes in after today'**
  String planToComeLeft(String amount);

  /// Title of the forecast part of the account header, bold and centered.
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get planForecast;

  /// Forecast list, first line: the account's Working balance today.
  ///
  /// In en, this message translates to:
  /// **'Today’s balance'**
  String get planTodaysBalance;

  /// Forecast list: a payday the pay plan expects, with its amount. Deliberately general: the app doesn't know what kind of income it is.
  ///
  /// In en, this message translates to:
  /// **'Expected income'**
  String get planExpectedIncome;

  /// Forecast, under the list when pay is known but nothing is budgeted or scheduled to go out. The owner's wording (2026-09-30).
  ///
  /// In en, this message translates to:
  /// **'Fill in your budget and the forecast appears here.'**
  String get planNothingBudgeted;

  /// Forecast, small label above it: it runs up to that payday (the paycheck on that day isn't counted).
  ///
  /// In en, this message translates to:
  /// **'Until your income on {date}'**
  String planUntilPaycheck(String date);

  /// Forecast headline when no scheduled bill takes the balance below today's.
  ///
  /// In en, this message translates to:
  /// **'Lowest {amount}, today'**
  String planLowestToday(String amount);

  /// Forecast chart, label on the step up where the next paycheck lands.
  ///
  /// In en, this message translates to:
  /// **'+{amount} income'**
  String planChartPay(String amount);

  /// Forecast headline when the lowest point comes after the next paycheck, so it counts on that pay arriving on time and in full.
  ///
  /// In en, this message translates to:
  /// **'Lowest {amount} on {date}, after payday'**
  String planLowestAfterPay(String amount, String date);

  /// Account header, forecast panel: line under the headline when nothing is scheduled
  ///
  /// In en, this message translates to:
  /// **'No payments or income in the next 30 days'**
  String get planNoBillsOrIncome;

  /// Account header, forecast panel: line under the headline when no bills come before the next income
  ///
  /// In en, this message translates to:
  /// **'No payments through {date}'**
  String planNoBillsBefore(String date);

  /// Account header, forecast panel: line under the headline, money coming in (transfers, refunds) and no bills
  ///
  /// In en, this message translates to:
  /// **'+{amount} in through {date}'**
  String planInBefore(String amount, String date);

  /// Account header, forecast panel: clickable line under the headline, the bills before the end date and their total
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}} · {amount} through {date}'**
  String planBillsBefore(int count, String amount, String date);

  /// Account header, forecast panel: clickable line under the headline, bills and their total, plus money coming in
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment} other{{count} payments}} · {amount} through {date} · +{inAmount} in'**
  String planBillsBeforeIn(
    int count,
    String amount,
    String date,
    String inAmount,
  );

  /// Account header, forecast panel: small title above the headline when there is no payday ahead, or the 30-day span was chosen; also that choice in the span dropdown
  ///
  /// In en, this message translates to:
  /// **'Next 30 days'**
  String get planNext30Days;

  /// Account header, forecast panel: the small title and its dropdown's choices for a span of 60 or 90 days
  ///
  /// In en, this message translates to:
  /// **'Next {count} days'**
  String planNextDays(int count);

  /// Account header, forecast panel: the small title and its dropdown's choice for a span of six months
  ///
  /// In en, this message translates to:
  /// **'Next 6 months'**
  String get planNext6Months;

  /// Account header, forecast panel: the small title and its dropdown's choice for a span of a year from today
  ///
  /// In en, this message translates to:
  /// **'Next 12 months'**
  String get planNextYear;

  /// Account header, forecast panel: tooltip on the small title, which is a dropdown of spans (until the paycheck after next, 30, 60 or 90 days, 6 months, a year)
  ///
  /// In en, this message translates to:
  /// **'How far ahead the forecast looks'**
  String get planSpanTip;

  /// Account header, forecast panel: gold link after the small title; opens pay setup
  ///
  /// In en, this message translates to:
  /// **' · no payday ahead · Add your regular income →'**
  String get planAddPay;

  /// Account header, forecast panel: bill list header (left), the list runs until this date
  ///
  /// In en, this message translates to:
  /// **'Through {date}'**
  String planUntilDate(String date);

  /// Account header, forecast panel: bill list and dot card, the column/line with the balance after each bill
  ///
  /// In en, this message translates to:
  /// **'Balance after'**
  String get planBalanceAfter;

  /// Account header, forecast panel (credit card): bill list and dot card, what is owed after each
  ///
  /// In en, this message translates to:
  /// **'Owed after'**
  String get planOwedAfter;

  /// Account header, forecast panel: bill list and dot card, a scheduled transfer out to another account
  ///
  /// In en, this message translates to:
  /// **'To {account}'**
  String planTransferTo(String account);

  /// Account header, forecast panel: bill list and dot card, a scheduled transfer in from another account
  ///
  /// In en, this message translates to:
  /// **'From {account}'**
  String planTransferFrom(String account);

  /// Account header, forecast panel: dot card, under an income that varies; the forecast counts on the least
  ///
  /// In en, this message translates to:
  /// **'{category} · at least, an estimate'**
  String planAtLeastEstimate(String category);

  /// Budget page: page title
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get planBudget;

  /// Budget page: button, top right
  ///
  /// In en, this message translates to:
  /// **'Add category'**
  String get planAddCategory;

  /// Budget page, Income tab: tooltip on the top-right Add your pay / Add other pay button
  ///
  /// In en, this message translates to:
  /// **'Set up regular income: how much, how often, and the account it goes into'**
  String get setupAddPayTip;

  /// Budget page, Income tab, beside the Income line: this period's pay that has come, and what is still to come, the same figure as the sum at the top's still to come, per currency (refines the owner's received-of-expected wording, #461)
  ///
  /// In en, this message translates to:
  /// **'{received} received · {toCome} still to come'**
  String planIncomeToCome(String received, String toCome);

  /// Budget page, Income tab, beside the Income line: this period's pay that has come, when no more is still to come, per currency
  ///
  /// In en, this message translates to:
  /// **'{received} received'**
  String planIncomeReceived(String received);

  /// Budget page, the panel's top row: the second tab, beside Spending; it holds this period's income and the pay that is set up
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get planIncomeTab;

  /// Budget page, Income tab, under a pay's name: how much and when, and the account it is paid into, when no payday is scheduled
  ///
  /// In en, this message translates to:
  /// **'{amounts} · into {account}'**
  String planPayInto(String amounts, String account);

  /// Budget page, Income tab, under a pay's name: how much and when, the account it is paid into, and the next payday
  ///
  /// In en, this message translates to:
  /// **'{amounts} · into {account} · next {date}'**
  String planPayIntoNext(String amounts, String account, String date);

  /// Budget page: group title, and the kind toggle in the new-category form
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get planSpending;

  /// Budget page: link that shows archived categories
  ///
  /// In en, this message translates to:
  /// **'Show archived ({count})'**
  String planShowArchived(int count);

  /// Budget page: link that hides archived categories
  ///
  /// In en, this message translates to:
  /// **'Hide archived ({count})'**
  String planHideArchived(int count);

  /// Said on the phone's category Edit, under Archive and Delete, while the page holds changes Save would keep
  ///
  /// In en, this message translates to:
  /// **'Changes made on this page aren’t kept if you archive or delete.'**
  String get phoneEditUnsaved;

  /// Budget page: button on an archived category, un-archives it
  ///
  /// In en, this message translates to:
  /// **'Show in menus'**
  String get planShowInMenus;

  /// Budget page: the pay note beside the Income line; the user said there is no regular pay
  ///
  /// In en, this message translates to:
  /// **'No regular income'**
  String get planPaydayNoRegular;

  /// Budget page: the pay note beside the Income line, gold, when pay is not set up yet
  ///
  /// In en, this message translates to:
  /// **'Regular income not set up'**
  String get planPaydayNotSetUp;

  /// Budget page: added at the end of the pay note when there are more pay schedules
  ///
  /// In en, this message translates to:
  /// **' · {count, plural, =1{+1 more} other{+{count} more}}'**
  String planMorePay(int count);

  /// Budget page: gold suggestion in the pay note, pay that varies (two amounts a month)
  ///
  /// In en, this message translates to:
  /// **'The last 6 times it came, each was more than 5% over the estimate · raise it?'**
  String get planRaiseSplit;

  /// Budget page: gold suggestion in the pay note, pay that varies
  ///
  /// In en, this message translates to:
  /// **'Your lowest of the last 6 was {amount} · raise the estimate?'**
  String planRaiseLowest(String amount);

  /// Budget page: gold suggestion in the pay note, the same pay came in lower twice
  ///
  /// In en, this message translates to:
  /// **'The last 2 times it came it was {amount}, less than planned · change the amount?'**
  String planLastTwoLess(String amount);

  /// Budget page: gold suggestion in the pay note, the same pay came in different twice
  ///
  /// In en, this message translates to:
  /// **'The last 2 times it came it was {amount} · change the amount?'**
  String planLastTwoMore(String amount);

  /// Budget page: the pay note beside the Income line; pay is the amount and when (e.g. ₮2,100,000 monthly on the 25th)
  ///
  /// In en, this message translates to:
  /// **'Regular income: {pay}'**
  String planPaydayPay(String pay);

  /// Budget page: the pay note beside the Income line, with the next payday
  ///
  /// In en, this message translates to:
  /// **'Regular income: {pay} · next {date}'**
  String planPaydayPayNext(String pay, String date);

  /// Budget page: usage on a category with no transactions
  ///
  /// In en, this message translates to:
  /// **'no rows'**
  String get planNoRows;

  /// Budget page: usage on a category, how many transactions
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row} other{{count} rows}}'**
  String planUsageRows(int count);

  /// Budget page: usage on a category, how many transactions and the latest date
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row} other{{count} rows}} · last {date}'**
  String planUsageRowsLast(int count, String date);

  /// Budget page: usage on a category, scheduled transactions (joined to the rest with ·)
  ///
  /// In en, this message translates to:
  /// **'{count} scheduled'**
  String planUsageScheduled(int count);

  /// Budget page: tooltip on a category’s usage, opens its transactions
  ///
  /// In en, this message translates to:
  /// **'Show these rows'**
  String get planShowTheseRows;

  /// Budget page, Edit under a category's row: button that archives the category
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get planArchive;

  /// Budget page, a category's menu (⋯ or right-click): red, opens a confirmation when the category has rows
  ///
  /// In en, this message translates to:
  /// **'Delete…'**
  String get planDeleteMenu;

  /// New category and a category's Edit: title of the name field
  ///
  /// In en, this message translates to:
  /// **'Category name'**
  String get planCategoryName;

  /// Budget page, new category form and delete-category dialog: button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get planCancel;

  /// Budget page, New category window: button that adds the category and closes the window
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get planAdd;

  /// Budget page, New category window: button that adds this category and empties the window for the next one (the owner's words)
  ///
  /// In en, this message translates to:
  /// **'Add another'**
  String get planAddAnother;

  /// Budget page, New category window: line under the title after Add another, naming the categories added so far in this window
  ///
  /// In en, this message translates to:
  /// **'Added: {names}'**
  String planNewAdded(String names);

  /// New category window: under the name, after Add with no name typed
  ///
  /// In en, this message translates to:
  /// **'Type a name'**
  String get planEnterName;

  /// New category window: under the name while it's an existing category's; Add closes the window and opens that category's Edit
  ///
  /// In en, this message translates to:
  /// **'{name} is already a category. Add opens it.'**
  String planNameIsCategory(String name);

  /// New category window opened from the entry row's + New category: under the name while it's an existing category's; Add closes the window and puts that category in the row's Category
  ///
  /// In en, this message translates to:
  /// **'{name} is already a category. Add puts it in this row.'**
  String planNameIsCategoryInRow(String name);

  /// New category window: under the name while it's an archived category's; Add brings that category back with what the window set
  ///
  /// In en, this message translates to:
  /// **'{name} is archived. Add brings it back.'**
  String planNameArchived(String name);

  /// New category window: under the name while a bank, card or cash account has it; a category can't share an account's name
  ///
  /// In en, this message translates to:
  /// **'An account is already called {name}. Give the category another name.'**
  String planNameIsAccount(String name);

  /// Delete category dialog: body when merging and the category has no transactions
  ///
  /// In en, this message translates to:
  /// **'Nothing is filed under it yet.'**
  String get planNothingFiled;

  /// Delete category dialog: body, followed by a category picker
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row is filed under it. It moves to:} other{{count} rows are filed under it. They move to:}}'**
  String planRowsFiled(int count);

  /// Delete category dialog: body, some of the transactions are scheduled
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row is filed under it, {scheduled} of them scheduled. It moves to:} other{{count} rows are filed under it, {scheduled} of them scheduled. They move to:}}'**
  String planRowsFiledScheduled(int count, int scheduled);

  /// Delete category dialog: gold note, moving spending rows into Income
  ///
  /// In en, this message translates to:
  /// **'{name} is income: money in these rows will count as income, and money out will take away from it.'**
  String planIntoIncome(String name);

  /// Delete category dialog: gold note, moving rows (some scheduled) into Income
  ///
  /// In en, this message translates to:
  /// **'{name} is income: money in these rows will count as income, money out will take away from it, and scheduled money in can end a forecast.'**
  String planIntoIncomeScheduled(String name);

  /// Delete category dialog: title when a rename matched another category
  ///
  /// In en, this message translates to:
  /// **'Merge {name} into {into}?'**
  String planMergeTitle(String name, String into);

  /// Delete category dialog: title
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String planDeleteTitle(String name);

  /// Delete category dialog: red, when there is nowhere to move the rows
  ///
  /// In en, this message translates to:
  /// **'There’s no other category to move them to. Add one first.'**
  String get planNoOtherCategory;

  /// Delete category dialog: picker button before a category is picked
  ///
  /// In en, this message translates to:
  /// **'Pick a category'**
  String get planPickCategory;

  /// Delete category dialog: red confirm button, disabled until a category is picked
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String planDeleteButton(String name);

  /// Delete category dialog: red confirm button when merging
  ///
  /// In en, this message translates to:
  /// **'Merge into {into}'**
  String planMergeButton(String into);

  /// Delete category dialog: red confirm button; into is a category name
  ///
  /// In en, this message translates to:
  /// **'Move to {into} and delete'**
  String planMoveAndDelete(String into);

  /// Savings page: page title
  ///
  /// In en, this message translates to:
  /// **'Savings'**
  String get planSavings;

  /// Savings page: subtitle beside the title
  ///
  /// In en, this message translates to:
  /// **'Every step is done'**
  String get planAllStepsDone;

  /// Savings page: subtitle beside the title
  ///
  /// In en, this message translates to:
  /// **'Getting prepared, one step at a time'**
  String get planOneStepAtATime;

  /// Savings page, step title (step 1): a month of expenses set aside
  ///
  /// In en, this message translates to:
  /// **'Build a safety net'**
  String get planStepOneMonth;

  /// Savings page, step title (step 2): every credit card and loan except the mortgage
  ///
  /// In en, this message translates to:
  /// **'Eliminate debt'**
  String get planStepConsumerDebt;

  /// Savings page, step title (step 3): three to six months of expenses set aside
  ///
  /// In en, this message translates to:
  /// **'Build three to six months of savings'**
  String get planStepMoreMonths;

  /// Savings page, step title (step 4): retirement and the mortgage
  ///
  /// In en, this message translates to:
  /// **'Save for the future'**
  String get planStepFuture;

  /// Savings page, step 4 (Save for the future): heading of its first part
  ///
  /// In en, this message translates to:
  /// **'Saving for retirement'**
  String get planStepRetirement;

  /// Savings page, step 4 (Save for the future): heading of its second part
  ///
  /// In en, this message translates to:
  /// **'Paying off the mortgage'**
  String get planStepLongLoans;

  /// Savings page: blue tag beside the current step’s title
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get planNow;

  /// Savings page: grey tag beside a step the user set aside
  ///
  /// In en, this message translates to:
  /// **'Skipped for now'**
  String get planSetAside;

  /// Budget page: end of the note under a category's name, a one-time amount that has all been assigned
  ///
  /// In en, this message translates to:
  /// **'set aside'**
  String get planSetAsideState;

  /// Savings page: toast and undo label after setting a step aside
  ///
  /// In en, this message translates to:
  /// **'“{step}” skipped for now'**
  String planSetAsideUndo(String step);

  /// Savings page: toast and undo label after bringing a step back
  ///
  /// In en, this message translates to:
  /// **'“{step}” back in the steps'**
  String planBackInStepsUndo(String step);

  /// Savings page, safety net step: nothing budgeted and not enough history to know a month
  ///
  /// In en, this message translates to:
  /// **'A month of your expenses isn’t known yet. It comes from your budget once you fill that in, or you can type it.'**
  String get planMonthUnknown;

  /// Savings page, emergency fund steps: history but no spending
  ///
  /// In en, this message translates to:
  /// **'There’s no spending in the last {days} days. Type what you spend in a month.'**
  String planMonthNoSpending(int days);

  /// Savings page, safety net step: the month is what the budget holds for this month; amount like ₮2,400,000
  ///
  /// In en, this message translates to:
  /// **'A month of expenses: {amount}, from your budget'**
  String planMonthBudget(String amount);

  /// Savings page, emergency fund steps: the month the user typed
  ///
  /// In en, this message translates to:
  /// **'A month of expenses: {amount}, as you typed it'**
  String planMonthTyped(String amount);

  /// Savings page, emergency fund steps: averaged month. loans is yes when mortgage/student loan payments are counted
  ///
  /// In en, this message translates to:
  /// **'A month of expenses: {amount}, the average of the last 3 months{loans, select, yes{, loan payments included} other{}}'**
  String planMonthAverage3(String amount, String loans);

  /// Savings page, emergency fund steps: averaged month over under 3 months of history (28+ days)
  ///
  /// In en, this message translates to:
  /// **'A month of expenses: {amount}, the average of the last {days} days{loans, select, yes{, loan payments included} other{}}'**
  String planMonthAverageDays(String amount, int days, String loans);

  /// Savings page, emergency fund steps: progress, what is in the fund of the goal
  ///
  /// In en, this message translates to:
  /// **'{fund} of {target}'**
  String planFundOf(String fund, String target);

  /// Savings page, emergency fund steps: progress and what is still missing
  ///
  /// In en, this message translates to:
  /// **'{fund} of {target} · {left} to go'**
  String planFundOfToGo(String fund, String target, String left);

  /// Savings page, emergency fund steps: guidance when no account is picked
  ///
  /// In en, this message translates to:
  /// **'Your safety net is the {category} category in your budget: money you assign to it and don’t spend. A separate savings account is the best place to keep it; until you have one, it can sit in the account you spend from.'**
  String planWhichAccount(String category);

  /// The name the app gives its built-in Safety net budget category when it makes it
  ///
  /// In en, this message translates to:
  /// **'Safety net'**
  String get planFundCategoryName;

  /// Savings page, safety net step: how much of the safety net is already in the account(s) its category is paid from, and how much is still elsewhere; names is one or more account names
  ///
  /// In en, this message translates to:
  /// **'{there} in {names} · {move} still to move there'**
  String planFundWhere(String there, String names, String move);

  /// Savings page, safety net step: the whole safety net is in the account(s) its category is paid from
  ///
  /// In en, this message translates to:
  /// **'All of it is in {names}'**
  String planFundAllIn(String names);

  /// Savings page, safety net step: guidance when the category uses every account; Edit and Paid from are the Budget page’s own words
  ///
  /// In en, this message translates to:
  /// **'Keeping it in a savings account? On the Budget page, open {category}’s Edit and set “Account paid from” to that account. This step then shows how much you’ve moved there.'**
  String planFundSetPaidFrom(String category);

  /// Savings page, safety net step: money not assigned in the budget, above a button offering to assign it to the safety net
  ///
  /// In en, this message translates to:
  /// **'{amount} in your budget isn’t assigned to a category yet.'**
  String planFundNotAssigned(String amount);

  /// Budget page: quiet heading above the safety net’s category, under the spending categories
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get planSaved;

  /// Budget page, Spending tab: the first line of the tooltip on a bill's Left while it holds money, above the Move money tip (#482). It replaces the line that sat under the Bills heading.
  ///
  /// In en, this message translates to:
  /// **'Put aside for its next payment.'**
  String get planBillLeftTip;

  /// Savings page, step 1: guidance
  ///
  /// In en, this message translates to:
  /// **'Keep it where you can reach it. If you use it, fill it back up before anything else.'**
  String get planKeepReachable;

  /// Savings page, step 1: guidance; names are the cards and loans owing
  ///
  /// In en, this message translates to:
  /// **'Until it’s full, pay only the minimums on {names}.'**
  String planMinimumsOn(String names);

  /// Savings page, step 3: guidance
  ///
  /// In en, this message translates to:
  /// **'Enough to get through losing a job or a long illness.'**
  String get planEnoughForJobLoss;

  /// Savings page, retirement step: answered yes
  ///
  /// In en, this message translates to:
  /// **'You’re putting money into it'**
  String get planRetirementYes;

  /// Savings page, retirement step: what it means, before an answer
  ///
  /// In en, this message translates to:
  /// **'Are you putting money into a retirement plan, from your pay or on your own?'**
  String get planRetirementWhat;

  /// Savings page, retirement step: guidance
  ///
  /// In en, this message translates to:
  /// **'If your employer matches what you put in, put in at least enough to get all of it.'**
  String get planEmployerMatch;

  /// Savings page, retirement step: answer button (to “saving for retirement”)
  ///
  /// In en, this message translates to:
  /// **'I am'**
  String get planIAm;

  /// Savings page: undo label after answering a step yes
  ///
  /// In en, this message translates to:
  /// **'{step}: yes'**
  String planAnswerYesUndo(String step);

  /// Savings page: undo label after answering a step not yet
  ///
  /// In en, this message translates to:
  /// **'{step}: not yet'**
  String planAnswerNotYetUndo(String step);

  /// Savings page, consumer debt step: nothing owed
  ///
  /// In en, this message translates to:
  /// **'No credit cards or loans owing'**
  String get planNoCardsOwing;

  /// Savings page, consumer debt step: total owed
  ///
  /// In en, this message translates to:
  /// **'{amount} owed'**
  String planAmountOwed(String amount);

  /// Savings page, consumer debt step: guidance
  ///
  /// In en, this message translates to:
  /// **'Pay the minimum on each, and everything extra on the first one in the list. When it’s paid off, put its payment toward the next.'**
  String get planPayExtraGuide;

  /// Savings page, mortgage step: the user said there are none
  ///
  /// In en, this message translates to:
  /// **'You have none'**
  String get planLongNone;

  /// Savings page, mortgage step: question before an answer
  ///
  /// In en, this message translates to:
  /// **'Do you have a mortgage?'**
  String get planLongAsk;

  /// Savings page, mortgage part of step 4: guidance; Eliminate debt is step 2’s title
  ///
  /// In en, this message translates to:
  /// **'If a loan under Eliminate debt is the mortgage, mark it there.'**
  String get planLongMarkThere;

  /// Savings page, mortgage step: answer button
  ///
  /// In en, this message translates to:
  /// **'I have none'**
  String get planIHaveNone;

  /// Savings page, mortgage step: answer button
  ///
  /// In en, this message translates to:
  /// **'I\'m paying extra on it'**
  String get planPayingExtraOnThem;

  /// Savings page: answer button
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get planNotYet;

  /// Savings page, mortgage step: undo label
  ///
  /// In en, this message translates to:
  /// **'No mortgage'**
  String get planNoLongLoansUndo;

  /// Savings page, mortgage step: undo label
  ///
  /// In en, this message translates to:
  /// **'Paying extra on the mortgage'**
  String get planPayingExtraUndo;

  /// Savings page, mortgage step: undo label
  ///
  /// In en, this message translates to:
  /// **'Mortgage: not paying extra yet'**
  String get planLoansNotYetUndo;

  /// Savings page, mortgage step: undo label
  ///
  /// In en, this message translates to:
  /// **'Not paying extra on the mortgage'**
  String get planNotPayingExtraUndo;

  /// Savings page, mortgage step: nothing left owing
  ///
  /// In en, this message translates to:
  /// **'Paid off'**
  String get planPaidOff;

  /// Savings page, mortgage step: total still owed
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String planAmountLeft(String amount);

  /// Savings page, mortgage step: answer button
  ///
  /// In en, this message translates to:
  /// **'Paying extra'**
  String get planPayingExtra;

  /// A short list of category names: all but the last joined by commas, then the last (Groceries, Gas and Household).
  ///
  /// In en, this message translates to:
  /// **'{names} and {last}'**
  String planNamesAnd(String names, String last);

  /// Savings page: toast and undo label after clearing the typed month
  ///
  /// In en, this message translates to:
  /// **'Your own month of expenses taken off'**
  String get planMonthBackToAverage;

  /// Savings page: toast and undo label after typing a month
  ///
  /// In en, this message translates to:
  /// **'A month of expenses: {amount}'**
  String planMonthSet(String amount);

  /// Savings page, step 1: gold button when no month is known
  ///
  /// In en, this message translates to:
  /// **'Type a month of expenses'**
  String get planTypeMonth;

  /// Savings page, step 1: button when the user typed the month
  ///
  /// In en, this message translates to:
  /// **'Change the amount'**
  String get planChangeMonth;

  /// Savings page, step 1: button when the month is averaged
  ///
  /// In en, this message translates to:
  /// **'Type your own amount'**
  String get planTypeOwnMonth;

  /// Savings page, step 1: field hint
  ///
  /// In en, this message translates to:
  /// **'A month of expenses'**
  String get planMonthHint;

  /// Savings page, step 1, beside the month field; and the Budget page, Edit under a category's row: button that keeps what was changed
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get planSave;

  /// Savings page, step 1: note beside the month field
  ///
  /// In en, this message translates to:
  /// **'Clear the field to use your budget or your average spending'**
  String get planEmptyToAverage;

  /// Savings page, step 3: choice of 3 to 6 months
  ///
  /// In en, this message translates to:
  /// **'{count} months'**
  String planMonthsChoice(int count);

  /// Savings page, step 3: undo label
  ///
  /// In en, this message translates to:
  /// **'Aiming for {count} months'**
  String planAimingFor(int count);

  /// Savings page: what a card or loan counts as (menu and label)
  ///
  /// In en, this message translates to:
  /// **'Mortgage'**
  String get planRoleMortgage;

  /// Savings page: what a card counts as (menu and label)
  ///
  /// In en, this message translates to:
  /// **'Paid in full every month'**
  String get planRolePaidMonthly;

  /// Savings page: what a card or loan counts as (menu and label)
  ///
  /// In en, this message translates to:
  /// **'Debt to pay off'**
  String get planRoleConsumer;

  /// Savings page: undo label
  ///
  /// In en, this message translates to:
  /// **'{account} counts as mortgage'**
  String planCountsAsMortgage(String account);

  /// Savings page: undo label
  ///
  /// In en, this message translates to:
  /// **'{account} counts as paid in full every month'**
  String planCountsAsPaidMonthly(String account);

  /// Savings page: undo label
  ///
  /// In en, this message translates to:
  /// **'{account} counts as debt to pay off'**
  String planCountsAsConsumer(String account);

  /// Savings page: a card or loan line with nothing owed
  ///
  /// In en, this message translates to:
  /// **'nothing owed'**
  String get planNothingOwed;

  /// Savings page: toast and undo label after picking the debt to pay extra on
  ///
  /// In en, this message translates to:
  /// **'Paying extra on {account}'**
  String planPayingExtraOn(String account);

  /// Savings page: menu item on a debt line
  ///
  /// In en, this message translates to:
  /// **'Pay extra on this one'**
  String get planPayExtraOnThis;

  /// Savings page: blue tag on the debt to pay extra on
  ///
  /// In en, this message translates to:
  /// **'Pay extra here'**
  String get planPayExtraHere;

  /// Savings page, step 2: on a debt's line with no interest rate yet; a click opens the field
  ///
  /// In en, this message translates to:
  /// **'Add interest rate'**
  String get planRateAdd;

  /// Savings page, step 2: a debt's interest rate, said by the month
  ///
  /// In en, this message translates to:
  /// **'{rate}% a month'**
  String planRateMonthly(String rate);

  /// Savings page, step 2: a debt's interest rate, said by the year
  ///
  /// In en, this message translates to:
  /// **'{rate}% a year'**
  String planRateYearly(String rate);

  /// Tooltip on the ⓘ beside a debt's interest rate on Savings, step 2
  ///
  /// In en, this message translates to:
  /// **'Step 2 uses this rate for the interest each debt costs a month, and for when it’s all paid off.'**
  String get planRateTip;

  /// Interest rate field: the switch that reads the rate as a month's (сарын хүү)
  ///
  /// In en, this message translates to:
  /// **'a month'**
  String get planRatePerMonth;

  /// Interest rate field: the switch that reads the rate as a year's (жилийн хүү)
  ///
  /// In en, this message translates to:
  /// **'a year'**
  String get planRatePerYear;

  /// Savings page, step 2: under a debt, what its rate costs a month
  ///
  /// In en, this message translates to:
  /// **'about {amount} a month in interest'**
  String planInterestAMonth(String amount);

  /// Popup and undo label after an interest rate is saved; rate is e.g. “2% a month”
  ///
  /// In en, this message translates to:
  /// **'Interest rate for {name}: {rate}'**
  String planRateSet(String name, String rate);

  /// Popup and undo label after an interest rate is emptied and saved
  ///
  /// In en, this message translates to:
  /// **'Interest rate for {name} taken off'**
  String planRateRemoved(String name);

  /// Beside the interest rate field while a rate is set
  ///
  /// In en, this message translates to:
  /// **'Clear the field to take the rate off'**
  String get planRateEmptyToRemove;

  /// Under the interest rate field, a warning when a month's rate is very high; nothing is refused
  ///
  /// In en, this message translates to:
  /// **'{rate}% a month is {year}% a year. If your bank’s {rate}% is a year’s rate, pick a year.'**
  String planRateLooksYearly(String rate, String year);

  /// Under the interest rate field, a warning when a tugrik debt's yearly rate is very low; nothing is refused
  ///
  /// In en, this message translates to:
  /// **'{rate}% a year is {month}% a month. If your bank’s {rate}% is a month’s rate, pick a month.'**
  String planRateLooksMonthly(String rate, String month);

  /// Add account form: label of the interest rate line, shown for a credit card or loan
  ///
  /// In en, this message translates to:
  /// **'Interest rate'**
  String get setupRate;

  /// Add account form: under the interest rate line
  ///
  /// In en, this message translates to:
  /// **'Step 2 of Savings uses it for the interest this debt costs a month, and for when it’s paid off.'**
  String get setupRateHint;

  /// Savings page: warning under a card marked paid in full every month; date like 2026.09.16
  ///
  /// In en, this message translates to:
  /// **'What it owed five weeks ago isn’t paid off: a balance has carried since {date}. It’s left out of the debt to pay off only because it’s marked paid in full every month.'**
  String planCarried(String date);

  /// Savings, step 2, under a card counted as debt to pay off that has paid off what it owed five weeks ago: it may be a card paid in full every month, not marked so. “Paid in full every month” is planRolePaidMonthly, in the menu on the line
  ///
  /// In en, this message translates to:
  /// **'What it owed five weeks ago is paid off. If you pay it in full every month, mark it “Paid in full every month”.'**
  String get planLooksPaidInFull;

  /// Savings page: step ⋯ menu item on a set-aside step
  ///
  /// In en, this message translates to:
  /// **'Bring it back'**
  String get planBringBack;

  /// Savings page: step ⋯ menu item
  ///
  /// In en, this message translates to:
  /// **'Skip this step for now'**
  String get planSetStepAside;

  /// Register, Scheduled tab, shown when the list is empty
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled'**
  String get rowsNothingScheduled;

  /// Register, after the payee of the next scheduled row shown at the top of All: it is the next of this many scheduled transactions. Clickable, opens the Scheduled tab
  ///
  /// In en, this message translates to:
  /// **'next of {count} scheduled'**
  String rowsNextOfScheduled(int count);

  /// Register, on the one scheduled row shown at the top of All when it is past its date and so are others: how many other scheduled rows are past their date (1 or more). Follows 'due 7 days ago'. Clickable, opens the Scheduled tab. Lowercase in English.
  ///
  /// In en, this message translates to:
  /// **'{count} more overdue'**
  String rowsMoreOverdue(int count);

  /// Register, after the payee of the only scheduled row shown at the top of All
  ///
  /// In en, this message translates to:
  /// **'scheduled'**
  String get rowsScheduledOnly;

  /// Register, shown when an account has no transactions to list
  ///
  /// In en, this message translates to:
  /// **'No transactions'**
  String get rowsNoTransactions;

  /// Register, shown when the search finds nothing. search is what the user typed
  ///
  /// In en, this message translates to:
  /// **'Nothing matches “{search}”'**
  String rowsNothingMatches(String search);

  /// Register title line while reconciling: the list shows rows not yet reconciled dated up to the statement date. date is a full date
  ///
  /// In en, this message translates to:
  /// **'Not reconciled, through {date}'**
  String rowsNotReconciledThrough(String date);

  /// Register column header
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get rowsColumnDate;

  /// Register column header: who the money went to or came from
  ///
  /// In en, this message translates to:
  /// **'Payee'**
  String get rowsColumnPayee;

  /// Register column header
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get rowsColumnCategory;

  /// Register column header
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get rowsColumnAmount;

  /// Register column header, the running balance after each row
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get rowsColumnBalance;

  /// Register column header on a credit card or loan: the running amount owed after each row
  ///
  /// In en, this message translates to:
  /// **'Owed'**
  String get rowsColumnOwed;

  /// Register column header while reconciling: running balance of cleared rows only. Short column
  ///
  /// In en, this message translates to:
  /// **'Cleared balance'**
  String get rowsColumnClearedBalance;

  /// Register column header in All accounts view: which account each row is in
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get rowsColumnAccount;

  /// Register filter tab: every transaction
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get rowsTabAll;

  /// Register filter tab: transactions the bank hasn’t settled yet (pending)
  ///
  /// In en, this message translates to:
  /// **'Uncleared'**
  String get rowsTabUncleared;

  /// Register filter tab, shown after a click on Account Balance (planAccountBalance) in the header: the transactions that amount is made of, cleared and reconciled
  ///
  /// In en, this message translates to:
  /// **'In Account Balance'**
  String get rowsTabInAccountBalance;

  /// Register filter tab: future bills and income not yet confirmed
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get rowsTabScheduled;

  /// Popup's second line after a row's category is changed: which row it is, since a bank repeats payees. {date} is like 09.15, {amount} like −₮200 (money out has a minus), {payee} the row's payee.
  ///
  /// In en, this message translates to:
  /// **'{date} · {amount} · {payee}'**
  String ledgerRowLine(String date, String amount, String payee);

  /// As ledgerRowLine, for a row with no payee: its date and amount.
  ///
  /// In en, this message translates to:
  /// **'{date} · {amount}'**
  String ledgerRowLineNoPayee(String date, String amount);

  /// Popup at the bottom, and the undo label, after a row's category is picked from its dropdown. The row's payee is on the line under it. category may be Income, or Income and a pay's name.
  ///
  /// In en, this message translates to:
  /// **'Filed under {category}'**
  String ledgerFiledUnder(Object category);

  /// Button in the popup card after a row's category is picked from the dropdown: remember it for this payee, and file the payee's other rows still in Not categorized now. One sentence, so "file" carries over to the rows. The payee and the category are on the lines above it, so it names neither. count is those other rows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Remember this for next time} =1{Remember this for next time, and file 1 more row now} other{Remember this for next time, and file {count} more rows now}}'**
  String ledgerAlwaysFile(int count);

  /// Clause of that popup, after " · ", when the payee was already remembered for another category, which this replaces.
  ///
  /// In en, this message translates to:
  /// **'it was {category} before'**
  String ledgerRememberedBefore(String category);

  /// Popup card after Remember is clicked; with count 0 it is also the undo label ("Undone · Income remembered for next time": the rows are back, so it doesn't say they were filed). The payee is on the line under it. category may be Income, or Income and a pay's name.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{{category} remembered for next time} =1{{category} remembered for next time · 1 more row filed} other{{category} remembered for next time · {count} more rows filed}}'**
  String ledgerAlwaysFiled(int count, Object category);

  /// A row's category dropdown and chip: income that is one pay's paycheck. pay is the name the person gave the pay (Loveland Solutions).
  ///
  /// In en, this message translates to:
  /// **'Income · {pay}'**
  String rowsIncomeFrom(Object pay);

  /// A row's category dropdown and chip: income that is the paycheck of the one pay set up, when it has no name.
  ///
  /// In en, this message translates to:
  /// **'Income · regular income'**
  String get rowsIncomePaycheck;

  /// Register filter tab, shown only while rows wait in the Not categorized category (imported rows the app couldn’t match to a category): click shows just those rows. A count follows in brackets. Same words as the category’s name.
  ///
  /// In en, this message translates to:
  /// **'Not categorized'**
  String get rowsTabUncategorized;

  /// Button in the action bar under a selected transaction
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get rowsEdit;

  /// Button in the action bar under a selected transaction, opens a list of categories
  ///
  /// In en, this message translates to:
  /// **'Categorize'**
  String get rowsCategorize;

  /// Button in the action bar under a selected transaction: mark it as settled at the bank
  ///
  /// In en, this message translates to:
  /// **'Mark cleared'**
  String get rowsMarkCleared;

  /// Button in the action bar under a selected transaction: mark it as not yet settled at the bank
  ///
  /// In en, this message translates to:
  /// **'Mark uncleared'**
  String get rowsMarkUncleared;

  /// Button in the action bar under a selected transaction, opens a list of accounts to move it to (it was entered in the wrong account). Not a transfer
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get rowsMoveTo;

  /// Button in the action bar under a selected transaction
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get rowsDelete;

  /// Action bar under a reconciled transaction: why Delete and clearing are missing
  ///
  /// In en, this message translates to:
  /// **'Reconciled · date and amount locked'**
  String get rowsReconciledLocked;

  /// Action bar under a reconciled transaction. date is the statement date it was reconciled against (month and day)
  ///
  /// In en, this message translates to:
  /// **'Reconciled on {date} · date and amount locked'**
  String rowsReconciledOnLocked(String date);

  /// Button in the action bar under a row locked by the account’s latest reconcile
  ///
  /// In en, this message translates to:
  /// **'Undo this reconciliation'**
  String get rowsUndoThisReconcile;

  /// Bar under a reconciled row (not a transfer): what can still be changed. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'Reconciled on {date} · its category, payee and memo can still change'**
  String rowsReconciledOnCanChange(String date);

  /// Bar under a reconciled transfer: what can still be changed. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'Reconciled on {date} · its payee and memo can still change'**
  String rowsReconciledOnCanChangeTransfer(String date);

  /// Button under a reconciled row's amount in its Edit: opens it, taking back reconciles when saved.
  ///
  /// In en, this message translates to:
  /// **'Change the amount…'**
  String get rowsChangeLockedAmount;

  /// Under a reconciled row's amount once Change the amount… is clicked. dates are month.day, joined by commas.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Saving undoes the reconciliation of {dates}, and you’ll need to reconcile that statement again.} other{Saving undoes the reconciliations of {dates}, since each later one builds on the first, and you’ll need to reconcile those {count} statements again.}}'**
  String rowsTakesBackReconciles(int count, String dates);

  /// Toast clause after an amount a reconcile locked was changed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reconciliation undone} other{{count} reconciliations undone}}'**
  String ledgerReconcilesTakenBack(int count);

  /// Action bar under a transfer whose other side was reconciled in another account. account is that account’s name
  ///
  /// In en, this message translates to:
  /// **'Reconciled in {account} · date and amount locked'**
  String rowsReconciledInLocked(String account);

  /// Tooltip on the status symbol at the start of a register row. status is uncleared, cleared or reconciled
  ///
  /// In en, this message translates to:
  /// **'{status, select, uncleared{Uncleared — the bank hasn’t cleared it yet, even if it shows there as pending. Click once it clears.} cleared{Cleared — the bank has cleared it. Click to mark uncleared.} other{Reconciled — matches a statement, so its date and amount are locked.}}'**
  String rowsStatusTip(String status);

  /// Tooltip on the status symbol of a transfer, when the status shown is the other side’s. account is the other account’s name; status is uncleared, cleared or reconciled
  ///
  /// In en, this message translates to:
  /// **'{status, select, uncleared{In {account}: Uncleared — the bank hasn’t cleared it yet, even if it shows there as pending. Click once it clears.} cleared{In {account}: Cleared — the bank has cleared it. Click to mark uncleared.} other{In {account}: Reconciled — matches a statement, so its date and amount are locked.}}'**
  String rowsStatusTipIn(String account, String status);

  /// Register row of a transfer out: the quiet word shown BEFORE the other account’s name (which is shown bold). Leave empty if your language puts the word after the name
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get rowsTransferToBefore;

  /// Register row of a transfer out: the quiet word shown AFTER the other account’s name. Empty in English ("To Golomt Visa")
  ///
  /// In en, this message translates to:
  /// **''**
  String get rowsTransferToAfter;

  /// Register row of a transfer in: the quiet word shown BEFORE the other account’s name (which is shown bold). Leave empty if your language puts the word after the name
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get rowsTransferFromBefore;

  /// Register row of a transfer in: the quiet word shown AFTER the other account’s name. Empty in English ("From Golomt Visa")
  ///
  /// In en, this message translates to:
  /// **''**
  String get rowsTransferFromAfter;

  /// Scheduled register row of a transfer out. account is the other account’s name
  ///
  /// In en, this message translates to:
  /// **'To {account}'**
  String rowsScheduledTransferTo(String account);

  /// Scheduled register row of a transfer in. account is the other account’s name
  ///
  /// In en, this message translates to:
  /// **'From {account}'**
  String rowsScheduledTransferFrom(String account);

  /// Tooltip on the small bank before a register row's cleared mark, on a row that came from a bank file (#557)
  ///
  /// In en, this message translates to:
  /// **'Brought in from the bank\'s file.'**
  String get rowsBankTipImported;

  /// Tooltip on the small bank before a register row's cleared mark, on a row a bank's file has, when the bank's day isn't the row's own; date is the bank's (#557)
  ///
  /// In en, this message translates to:
  /// **'The bank\'s file has this row, dated {date}.'**
  String rowsBankTipMatched(String date);

  /// As rowsBankTipMatched, for a bank whose file gives its rows ids instead of dates
  ///
  /// In en, this message translates to:
  /// **'The bank\'s file has this row.'**
  String get rowsBankTipMatchedNoDay;

  /// Tooltip on the small bank before a register row's cleared mark, when the row's amount was changed after the bank's file matched it (#557)
  ///
  /// In en, this message translates to:
  /// **'The bank\'s file has this row as {amount}, dated {date}.'**
  String rowsBankTipOtherAmount(String amount, String date);

  /// Tooltip on the calendar symbol of a scheduled register row
  ///
  /// In en, this message translates to:
  /// **'Scheduled — not in any balance until confirmed'**
  String get rowsScheduledTip;

  /// Button on a scheduled row, and the entry row’s button when confirming one: it happened, make it a real transaction
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get rowsConfirm;

  /// Last line of the category list while typing a name that isn’t a category yet; picking it creates one. name is what was typed
  ///
  /// In en, this message translates to:
  /// **'+ New category “{name}”'**
  String rowsNewCategoryOption(String name);

  /// Entry row, note by Add when the category typed is an account’s name: → before an account means a transfer to it
  ///
  /// In en, this message translates to:
  /// **'Did you mean “→ {account}”?'**
  String rowsDidYouMeanTransfer(String account);

  /// Entry row, note by Add when the category typed is part of one existing name. first is that category
  ///
  /// In en, this message translates to:
  /// **'“{typed}” isn’t a category · pick {first}, or + New category'**
  String rowsNotACategoryPickOne(String typed, String first);

  /// Entry row, note by Add when the category typed is part of existing names. first and second are two of them
  ///
  /// In en, this message translates to:
  /// **'“{typed}” isn’t a category · pick {first} or {second}, or + New category'**
  String rowsNotACategoryPickTwo(String typed, String first, String second);

  /// Entry row, note by Add: saving will create this category
  ///
  /// In en, this message translates to:
  /// **'new category'**
  String get rowsNewCategoryNote;

  /// Entry row, line under a transfer being typed, before an amount is typed: which way it goes. from and to are account names
  ///
  /// In en, this message translates to:
  /// **'From {from} to {to}'**
  String rowsTransferFromTo(String from, String to);

  /// Entry row, line under a transfer being typed: which way the money goes. amount is formatted money; from and to are account names
  ///
  /// In en, this message translates to:
  /// **'{amount} from {from} to {to}'**
  String rowsTransferAmountFromTo(String amount, String from, String to);

  /// Popup at the bottom when an entry row can’t be saved: a transfer to the account the row is in
  ///
  /// In en, this message translates to:
  /// **'Can’t transfer to the same account'**
  String get rowsErrorSameAccount;

  /// Popup at the bottom when an entry row can’t be saved: the → name typed in Category isn’t an account
  ///
  /// In en, this message translates to:
  /// **'No account “{name}”'**
  String rowsErrorNoAccount(String name);

  /// Popup at the bottom when an entry row can’t be saved: the amount typed isn’t a number. typed is what was typed
  ///
  /// In en, this message translates to:
  /// **'“{typed}” isn’t an amount'**
  String rowsErrorAmount(String typed);

  /// The box under the new-transaction row and a row's Edit (owner, 2026-10-12). Ticked, the category is remembered for the payee when the row is saved, as the popup's offer does.
  ///
  /// In en, this message translates to:
  /// **'Remember this category for this payee'**
  String get rowsRemember;

  /// Entry row button when editing an existing transaction
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get rowsSave;

  /// Entry row button that adds the new transaction
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get rowsAdd;

  /// Entry row, note by Add while the amount is a calculation (100+50): its result. sum is formatted money
  ///
  /// In en, this message translates to:
  /// **'= {sum}'**
  String rowsSum(String sum);

  /// Entry row, note by Add: a calculation’s result, then a note such as “new category”
  ///
  /// In en, this message translates to:
  /// **'= {sum} · {note}'**
  String rowsSumWithNote(String sum, String note);

  /// Entry row, note by Add: the one required field still empty. field is when (the date), account, payee, category or amount
  ///
  /// In en, this message translates to:
  /// **'{field, select, when{Type a date} account{Choose an account} payee{Type a payee} category{Choose a category} other{Type an amount}}'**
  String rowsNeeds(String field);

  /// Popup when Enter is pressed on a row with a required field empty: the first one. field is when (the date), account, payee, category or amount
  ///
  /// In en, this message translates to:
  /// **'{field, select, when{Enter a date} account{Pick an account} payee{Enter a payee} category{Pick a category} other{Enter an amount}}'**
  String rowsEnterMissing(String field);

  /// Entry row, note by Add: how many required fields are still empty (2 or more)
  ///
  /// In en, this message translates to:
  /// **'{count} more to fill in'**
  String rowsNeedsMore(int count);

  /// Entry row, button beside Save while editing a transaction: closes the row without saving
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get rowsCancelEdit;

  /// Entry row's Category list, at the top beside Split while no new name is typed: opens the New category window
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get rowsNewCategoryBlank;

  /// First entry in an entry row’s Category list, beside the split icon: opens the card that shares the amount over several categories (one receipt for groceries and clothing).
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get rowsSplitOption;

  /// Split, under the parts' amounts: how much of the total has no category yet, e.g. '₮37,500.00 left'.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String rowsSplitLeft(String amount);

  /// Phone's split page, under what's left to place: a button that puts what is left on the line the pad is typing into, e.g. 'Put ₮37,500 on Clothing'.
  ///
  /// In en, this message translates to:
  /// **'Put {amount} on {category}'**
  String phoneSplitPutOn(String amount, String category);

  /// Split, inside an empty part's amount box: a button that puts what is left of the total in that part, e.g. 'Put ₮37,500 here'.
  ///
  /// In en, this message translates to:
  /// **'Put {amount} here'**
  String rowsSplitPutHere(String amount);

  /// Split, under a part with an amount and no category, once the person has left it: e.g. 'Which category is ₮37,500.00 for?'.
  ///
  /// In en, this message translates to:
  /// **'Which category is {amount} for?'**
  String rowsSplitWhichCategory(String amount);

  /// Split card, top right: the lines add up to more than the total, e.g. '₮2,000.00 too much'.
  ///
  /// In en, this message translates to:
  /// **'{amount} too much'**
  String rowsSplitTooMuch(String amount);

  /// Split card, top right, when no total was typed in Amount: what the lines add up to. Done puts it in Amount.
  ///
  /// In en, this message translates to:
  /// **'{amount} in all'**
  String rowsSplitInAll(String amount);

  /// Split card, under the heading, while Amount is empty and lines have amounts: the lines' total will be saved as money out of the account. A button beside it changes it to money in.
  ///
  /// In en, this message translates to:
  /// **'The total is money out.'**
  String get rowsSplitIsOut;

  /// Split card, under the heading, while Amount is empty: the lines' total will be saved as money into the account (a refund, or every line is Income). A button beside it changes it to money out.
  ///
  /// In en, this message translates to:
  /// **'The total is money in.'**
  String get rowsSplitIsIn;

  /// Split card: button beside 'The total is money out.'; one click makes the total money in.
  ///
  /// In en, this message translates to:
  /// **'Change to money in'**
  String get rowsSplitMakeIn;

  /// Split card: button beside 'The total is money in.'; one click makes the total money out.
  ///
  /// In en, this message translates to:
  /// **'Change to money out'**
  String get rowsSplitMakeOut;

  /// Split card, under the heading: the lines go both ways and add up to 0 (a ₮37,500 shirt returned for ₮37,500 of groceries on one receipt). The row is saved with a total of 0.
  ///
  /// In en, this message translates to:
  /// **'The lines even out, so the account’s balance doesn’t change.'**
  String get rowsSplitEven;

  /// The phone's open split row, in the Category box: how many categories it is shared over. Tapping opens its lines.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Split · 1 category} other{Split · {count} categories}}'**
  String rowsSplitSummary(int count);

  /// Split card: adds a line for one more category.
  ///
  /// In en, this message translates to:
  /// **'+ Another category'**
  String get rowsSplitAnother;

  /// Split card: tooltip on the ✕ beside a line.
  ///
  /// In en, this message translates to:
  /// **'Take this category off'**
  String get rowsSplitRemove;

  /// Split card: closes it and keeps its lines; the row is then saved with Add or Save as usual.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get rowsSplitDone;

  /// Popup at the bottom when a split row can’t be saved: part of the total has no category yet, e.g. 'Place the last ₮37,500.00'.
  ///
  /// In en, this message translates to:
  /// **'Place the last {amount}'**
  String rowsErrorSplitLeft(String amount);

  /// Popup at the bottom when a split row can’t be saved: its lines add up to more than its amount.
  ///
  /// In en, this message translates to:
  /// **'The lines are {amount} more than the total'**
  String rowsErrorSplitTooMuch(String amount);

  /// Popup at the bottom when a split row can’t be saved: a line has an amount but no category.
  ///
  /// In en, this message translates to:
  /// **'Pick a category for {amount}'**
  String rowsErrorSplitNoCategory(String amount);

  /// Popup at the bottom when a split row can’t be saved: a line names a category that doesn’t exist. New categories are made from the row’s own Category field or the Budget page.
  ///
  /// In en, this message translates to:
  /// **'There’s no category “{name}”'**
  String rowsErrorSplitUnknown(String name);

  /// Popup at the bottom when a split row can’t be saved: two lines name the same category. A split names each category once.
  ///
  /// In en, this message translates to:
  /// **'“{name}” is already on another line'**
  String rowsErrorSplitTwice(String name);

  /// Phone app: heading of the page that shares one entry over several categories.
  ///
  /// In en, this message translates to:
  /// **'Split'**
  String get phoneSplitTitle;

  /// Phone app, split page, top right: how much of the total has no category yet, e.g. '₮37,500 to place'. Not 'left': on the phone that is what a budget has.
  ///
  /// In en, this message translates to:
  /// **'{amount} to place'**
  String phoneSplitToPlace(String amount);

  /// Phone app, waiting list: asked before a category made on this phone is deleted while a split entry uses it. The whole entry goes, so {amount} is the entries' whole total.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete {name} and the 1 entry that uses it ({amount} in all, other categories’ shares included)?} other{Delete {name} and the {count} entries that use it ({amount} in all, other categories’ shares included)?}}'**
  String phoneDeleteCategoryWhole(int count, String name, String amount);

  /// Phone app, waiting list, under a split entry one of whose categories no longer exists in the ledger: the computer takes that share in as Not categorized.
  ///
  /// In en, this message translates to:
  /// **'A category in it was deleted on your computer. That part will come in as Not categorized.'**
  String get phoneWaitingCategoryGone;

  /// Phone app, split page: a toggle on one line of a receipt that is money out, marking that line as money coming back (a shirt returned on the same receipt as groceries bought). Its share then counts the other way.
  ///
  /// In en, this message translates to:
  /// **'Returned'**
  String get phoneSplitReturned;

  /// Phone app, split page: a toggle on one line of a receipt that is money in (a refund), marking that line as money going out on the same receipt. Its share then counts the other way.
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get phoneSplitSpent;

  /// Phone app, entry screen, top left: shown while a waiting entry opened from the waiting list is being changed. Save replaces it.
  ///
  /// In en, this message translates to:
  /// **'Changing an entry that’s waiting'**
  String get phoneFixing;

  /// Phone app, entry screen, top: the entry being changed was taken in by the computer meanwhile, so saving can no longer replace it.
  ///
  /// In en, this message translates to:
  /// **'Your computer has taken this entry in. Save will add it as a new one.'**
  String get phoneFixingTaken;

  /// Phone app, toast after Save of a changed waiting entry that the computer took in before Save was pressed: nothing typed is lost, but both are now in the ledger.
  ///
  /// In en, this message translates to:
  /// **'Your computer had already taken in the first one, so this is saved as a new entry. Fix or delete the first one on your computer.'**
  String get phoneSavedAsNew;

  /// Phone app, waiting list: asked when a waiting entry is tapped while something is typed on the entry screen.
  ///
  /// In en, this message translates to:
  /// **'Open this entry? What you’ve typed on the entry screen will be cleared.'**
  String get phoneOpenWaiting;

  /// Phone app: the button that opens a waiting entry on the entry screen to change it.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get phoneOpen;

  /// Under the row editor: a split’s lines and its total differ.
  ///
  /// In en, this message translates to:
  /// **'The split’s lines don’t add up to its amount'**
  String get ledgerDbSplitDoesntAddUp;

  /// Tooltip on a locked date, amount or transfer account while editing a reconciled transaction
  ///
  /// In en, this message translates to:
  /// **'Reconciled · this matches a bank statement, so it can’t change'**
  String get rowsReconciledTip;

  /// Tooltip on the locked category while editing an account's opening balance.
  ///
  /// In en, this message translates to:
  /// **'An opening balance belongs to its account'**
  String get rowsOpeningBalanceTip;

  /// Tooltip on the locked category while editing the difference a reconcile posted.
  ///
  /// In en, this message translates to:
  /// **'An adjustment belongs to its account'**
  String get rowsAdjustmentTip;

  /// Tooltip on the locked category while editing a transfer whose other account is deleted.
  ///
  /// In en, this message translates to:
  /// **'The other account is deleted'**
  String get rowsOtherAccountDeleted;

  /// Tooltip on the locked category while editing a transfer whose other account is archived.
  ///
  /// In en, this message translates to:
  /// **'The other account is archived'**
  String get rowsOtherAccountArchived;

  /// Entry row, placeholder in the payee field while editing
  ///
  /// In en, this message translates to:
  /// **'Payee'**
  String get rowsHintPayee;

  /// Entry row, placeholder in the payee field of a new transaction
  ///
  /// In en, this message translates to:
  /// **'New transaction — payee'**
  String get rowsHintNewPayee;

  /// Entry row, placeholder in the memo field
  ///
  /// In en, this message translates to:
  /// **'Memo'**
  String get rowsHintMemo;

  /// Entry row, placeholder in the category field
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get rowsHintCategory;

  /// Placeholder in a date field (entry row, statement date)
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get rowsHintDate;

  /// Entry row in All accounts, placeholder in the account picker: which account the new row goes in
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get rowsHintAccount;

  /// Confirming money in that came short, line under the entry row; two choices follow. amount is formatted money
  ///
  /// In en, this message translates to:
  /// **'{amount} less than planned:'**
  String rowsLessThanPlanned(String amount);

  /// Choice after “less than planned”: the missing part is still to come, kept scheduled on this date (month and day)
  ///
  /// In en, this message translates to:
  /// **'Still owed, due {date}'**
  String rowsStillOwedDue(String date);

  /// Choice after “less than planned”: nothing more is coming
  ///
  /// In en, this message translates to:
  /// **'Paid in full'**
  String get rowsPaidInFull;

  /// Tooltip on Swap, beside the line saying which way a transfer goes
  ///
  /// In en, this message translates to:
  /// **'Turn it around'**
  String get rowsTurnItAround;

  /// Small button beside the line saying which way a transfer goes: turns its direction around
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get rowsSwap;

  /// Date picker calendar, tooltip on the left arrow
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get rowsPreviousMonth;

  /// Date picker calendar, tooltip on the right arrow
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get rowsNextMonth;

  /// Date picker calendar, the weekday column heads, Monday first, separated by |. Two letters each
  ///
  /// In en, this message translates to:
  /// **'Mo|Tu|We|Th|Fr|Sa|Su'**
  String get rowsWeekdayInitials;

  /// Date picker calendar, under the days when a future day is hovered or picked
  ///
  /// In en, this message translates to:
  /// **'After today · it will be scheduled'**
  String get rowsAfterTodayScheduled;

  /// Tooltip on the entry row’s Add / Save button. key is the Enter key’s name
  ///
  /// In en, this message translates to:
  /// **'Or press {key} in any field'**
  String rowsOrPressKey(String key);

  /// Title of the reconcile panel that replaces the balance header while matching the account to a bank statement
  ///
  /// In en, this message translates to:
  /// **'Reconcile'**
  String get rowsReconcileTitle;

  /// Reconcile panel, label beside the date field. Short label column
  ///
  /// In en, this message translates to:
  /// **'Statement date'**
  String get rowsStatementDate;

  /// Reconcile panel on a credit card or loan, label beside the field for what the bank says is owed. Short label column
  ///
  /// In en, this message translates to:
  /// **'Bank says you owe'**
  String get rowsBankSaysYouOwe;

  /// Reconcile panel, label beside the field for the balance on the bank statement. Short label column
  ///
  /// In en, this message translates to:
  /// **'Bank balance'**
  String get rowsBankBalance;

  /// Reconcile panel, beside the empty bank balance field: bank apps also show an available balance (minus pending holds), which won’t match
  ///
  /// In en, this message translates to:
  /// **'Not the “available” balance'**
  String get rowsNotAvailableBalance;

  /// Reconcile panel, label: total of the cleared rows in this app. Short label column
  ///
  /// In en, this message translates to:
  /// **'Cleared here'**
  String get rowsClearedHere;

  /// Reconcile panel, label: the difference between the bank and this app
  ///
  /// In en, this message translates to:
  /// **'Off by'**
  String get rowsOffBy;

  /// Reconcile panel, shown in place of the difference when it is zero
  ///
  /// In en, this message translates to:
  /// **'Matches'**
  String get rowsMatches;

  /// Reconcile panel, beside the difference: the bank’s balance is lower than here
  ///
  /// In en, this message translates to:
  /// **'Bank is lower'**
  String get rowsBankIsLower;

  /// Reconcile panel, beside the difference: the bank’s balance is higher than here
  ///
  /// In en, this message translates to:
  /// **'Bank is higher'**
  String get rowsBankIsHigher;

  /// Reconcile panel on a credit card or loan, beside the difference
  ///
  /// In en, this message translates to:
  /// **'Bank says you owe less'**
  String get rowsBankSaysOweLess;

  /// Reconcile panel on a credit card or loan, beside the difference
  ///
  /// In en, this message translates to:
  /// **'Bank says you owe more'**
  String get rowsBankSaysOweMore;

  /// Reconcile panel, under the difference when no single row explains it
  ///
  /// In en, this message translates to:
  /// **'Clear the rows your bank shows'**
  String get rowsHintClearRows;

  /// Reconcile panel, under the difference: this one uncleared row is exactly the difference. date is month and day; amount is formatted money
  ///
  /// In en, this message translates to:
  /// **'{payee} on {date} is {amount} and isn’t cleared'**
  String rowsHintNotCleared(String payee, String date, String amount);

  /// Reconcile panel, under the difference: this row dated after the statement date is exactly the difference
  ///
  /// In en, this message translates to:
  /// **'{payee} is {amount} but dated {date}, after the statement'**
  String rowsHintDatedAfter(String payee, String date, String amount);

  /// Reconcile panel, under the difference: this cleared row is exactly the difference, maybe not at the bank yet
  ///
  /// In en, this message translates to:
  /// **'{payee} on {date} is {amount} and cleared here · not at the bank yet?'**
  String rowsHintClearedEarly(String payee, String date, String amount);

  /// Reconcile panel button: stop reconciling
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get rowsCancel;

  /// Reconcile panel button when the bank's balance is higher than the cleared one: posts the difference as an adjustment row, then locks. The balance is as the bank shows it (on a card, what's owed). amount is formatted money
  ///
  /// In en, this message translates to:
  /// **'Add {amount} to the balance and lock'**
  String rowsAdjustUpAndLock(String amount);

  /// The same when the bank's balance is lower.
  ///
  /// In en, this message translates to:
  /// **'Take {amount} off the balance and lock'**
  String rowsAdjustDownAndLock(String amount);

  /// Reconcile panel button when there’s nothing new to lock
  ///
  /// In en, this message translates to:
  /// **'Mark reconciled'**
  String get rowsMarkReconciled;

  /// Reconcile panel button, dimmed until the numbers match: locks the cleared rows against the statement
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Lock 1 transaction} other{Lock {count} transactions}}'**
  String rowsLockTransactions(int count);

  /// Archive-account warning: what a card or loan still owes. amount is money like ₮120,000.
  ///
  /// In en, this message translates to:
  /// **'You still owe {amount} on it.'**
  String setupOwedStill(String amount);

  /// Archive-account warning: a card or loan paid past zero.
  ///
  /// In en, this message translates to:
  /// **'It’s {amount} in credit: the bank owes you.'**
  String setupInCredit(String amount);

  /// Archive-account warning: money still in a bank account.
  ///
  /// In en, this message translates to:
  /// **'{amount} is still in it.'**
  String setupStillIn(String amount);

  /// Setup, Money you have, in place of All / Some / None when a currency's bank and cash accounts are below zero (#617). {amount} reads ₮400,000.
  ///
  /// In en, this message translates to:
  /// **'Your accounts are {amount} overdrawn, so your budget starts {amount} short.'**
  String setupOverdrawn(String amount);

  /// Sidebar, under the accounts; also the New account page's main button.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get setupAddAccount;

  /// New account page title; also the name given (and shown as the hint) when the name is left empty.
  ///
  /// In en, this message translates to:
  /// **'New account'**
  String get setupNewAccount;

  /// Pay setup, label beside the name field (first line): what the user calls this pay, to tell two earners' apart. Short.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get setupName;

  /// New account page, label beside the two kinds of account.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get setupKind;

  /// New account page, a kind of account (checking or savings). Short button.
  ///
  /// In en, this message translates to:
  /// **'Bank account'**
  String get setupKindBank;

  /// New account page, a kind of account: cash in hand, a wallet or a tin. Short button.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get setupKindCash;

  /// New account page, note under the kinds when Cash is picked.
  ///
  /// In en, this message translates to:
  /// **'Cash you hold: a wallet, a tin at home. There’s no statement to check it against, so it’s yours to keep true — type what you spend.'**
  String get setupKindCashHint;

  /// New account page, a kind of account (credit card, loan, Storepay). Short button.
  ///
  /// In en, this message translates to:
  /// **'Credit card or loan'**
  String get setupKindOwed;

  /// New account page, note under the kinds when Credit card or loan is picked.
  ///
  /// In en, this message translates to:
  /// **'A credit card, a loan or Storepay: shows what you owe, as a positive amount, the way the bank does.'**
  String get setupKindOwedHint;

  /// New account page, note under the kinds when Bank account is picked.
  ///
  /// In en, this message translates to:
  /// **'Checking or savings, at a bank.'**
  String get setupKindBankHint;

  /// Button that closes a form or dialog without doing anything (new account page, account warnings, pay setup).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get setupCancel;

  /// First screen of a new card or loan account, title, when the date is today.
  ///
  /// In en, this message translates to:
  /// **'What do you owe on it today?'**
  String get setupStartOwedToday;

  /// First screen of a new bank account, title, when the date is today.
  ///
  /// In en, this message translates to:
  /// **'What’s in this account today?'**
  String get setupStartInToday;

  /// First screen of a new card or loan account, title, when an earlier date is typed. date is like 09.16 / 9-р сарын 16.
  ///
  /// In en, this message translates to:
  /// **'What did you owe on it on {date}?'**
  String setupStartOwedOn(String date);

  /// First screen of a new bank account, title, when an earlier date is typed. date is like 09.16 / 9-р сарын 16.
  ///
  /// In en, this message translates to:
  /// **'What was in it on {date}?'**
  String setupStartInOn(String date);

  /// First screen of a new card or loan account, label beside the amount field.
  ///
  /// In en, this message translates to:
  /// **'You owe'**
  String get setupYouOwe;

  /// First screen of a new bank account, label beside the amount field.
  ///
  /// In en, this message translates to:
  /// **'Balance'**
  String get setupBalance;

  /// First screen of a new account, label beside the date field ("as of this date").
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get setupOn;

  /// First screen of a new account, red note when the typed amount isn't a number. text is what was typed.
  ///
  /// In en, this message translates to:
  /// **'“{text}” isn’t an amount'**
  String setupCantRead(String text);

  /// Red note when a typed date can't be read. example is today as 2026.09.30.
  ///
  /// In en, this message translates to:
  /// **'Enter the date like {example}'**
  String setupDateShouldLook(String example);

  /// A new card or loan's first screen, under the amount. zero is ₮0 or $0.
  ///
  /// In en, this message translates to:
  /// **'What you’ve used, not the available limit · empty starts at {zero}'**
  String setupStartOwedHint(Object zero);

  /// A new bank account's first screen, under the amount. zero is ₮0 or $0.
  ///
  /// In en, this message translates to:
  /// **'From the bank app, a statement or what you count, not the “available” balance · empty starts at {zero}'**
  String setupStartBankHint(Object zero);

  /// New account, beside Start account: answer the balance question with the bank's file instead of typing. Opens the Mac's open dialog, then the import window.
  ///
  /// In en, this message translates to:
  /// **'Or import a file from your bank'**
  String get setupStartImport;

  /// First screen of a new account, main button.
  ///
  /// In en, this message translates to:
  /// **'Start account'**
  String get setupStartAccount;

  /// Account menu (⋯ beside the name, or right-click in the sidebar).
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get setupRename;

  /// Account menu: turn a card or loan account into a bank account.
  ///
  /// In en, this message translates to:
  /// **'Change to bank account'**
  String get setupToBank;

  /// Account menu: turn a bank account into a card or loan account.
  ///
  /// In en, this message translates to:
  /// **'Change to credit card or loan'**
  String get setupToOwed;

  /// Account menu: take the account out of the sidebar (asks first).
  ///
  /// In en, this message translates to:
  /// **'Archive…'**
  String get setupArchiveMenu;

  /// Account menu: delete the account (asks first).
  ///
  /// In en, this message translates to:
  /// **'Delete…'**
  String get setupDeleteMenu;

  /// Tooltip on the account name at the top of its page.
  ///
  /// In en, this message translates to:
  /// **'Click to rename'**
  String get setupClickToRename;

  /// Archive-account warning. balance is one of the sentences about what's in the account (e.g. "₮5,000 is still in it.").
  ///
  /// In en, this message translates to:
  /// **'{balance} It stays in net worth, but the account won’t be in the sidebar.'**
  String setupArchiveBalance(String balance);

  /// Archive-account warning: future bills or income on the account. list is up to three "payee date" items, comma-separated.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 scheduled row ({list}) won’t show in any forecast.} other{{count} scheduled rows ({list}) won’t show in any forecast.}}'**
  String setupArchiveScheduled(int count, String list);

  /// Archive-account warning: future transfers to another account. list is up to three "payee date" items.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 scheduled transfer stays on the other account’s forecast ({list}). Delete it there if cancelled.} other{{count} scheduled transfers stay on the other account’s forecast ({list}). Delete them there if cancelled.}}'**
  String setupArchiveTransfers(int count, String list);

  /// Delete-account warning, first line, when the account has no transactions.
  ///
  /// In en, this message translates to:
  /// **'This deletes the account. It has no rows of its own.'**
  String get setupDeleteNoRows;

  /// Delete-account warning, first line. count is how many transactions it has.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This deletes the account and its 1 row.} other{This deletes the account and its {count} rows.}}'**
  String setupDeleteRows(int count);

  /// Delete-account warning, first line, when some of its transactions are reconciled.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This deletes the account and its 1 row, {reconciled} of them reconciled.} other{This deletes the account and its {count} rows, {reconciled} of them reconciled.}}'**
  String setupDeleteRowsReconciled(int count, int reconciled);

  /// Delete-account warning: deleting money you have.
  ///
  /// In en, this message translates to:
  /// **'Net worth goes down by {amount}.'**
  String setupWorthDown(String amount);

  /// Delete-account warning: deleting an overdrawn bank account.
  ///
  /// In en, this message translates to:
  /// **'Net worth goes up by {amount}.'**
  String setupWorthUp(String amount);

  /// Delete-account warning: deleting a card or loan that still owes.
  ///
  /// In en, this message translates to:
  /// **'Net worth goes up by {amount}, since what you owe on it is no longer counted.'**
  String setupWorthUpOwed(String amount);

  /// Delete-account warning: scheduled transfers with other accounts that stay. list is up to three "account date" items.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One is still scheduled ({list}). Confirmed later, it moves money from an account that no longer exists; delete it there if cancelled.} other{{count} are still scheduled ({list}). Confirmed later, they move money from an account that no longer exists; delete them there if cancelled.}}'**
  String setupDeletePending(int count, String list);

  /// Delete-account warning: transfers with one other account stay there. other is that account; label is how the deleted one will be named there, e.g. “Khan (deleted)”.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Its 1 transfer with {other} stay on {other} as “{label}”.} other{Its {count} transfers with {other} stay on {other} as “{label}”.}}'**
  String setupKeptOne(int count, String other, String label);

  /// Delete-account warning: transfers with several other accounts stay there. label is how the deleted account will be named, e.g. “Khan (deleted)”; list is items like "3 on Khan", comma-separated.
  ///
  /// In en, this message translates to:
  /// **'Its transfers stay on the other accounts as “{label}”: {list}.'**
  String setupKeptMany(String label, String list);

  /// Delete-account warning, one item of the list: how many transfers stay on an account.
  ///
  /// In en, this message translates to:
  /// **'{count} on {account}'**
  String setupKeptOn(int count, String account);

  /// Settings, card title: accounts taken out of the sidebar.
  ///
  /// In en, this message translates to:
  /// **'Archived accounts'**
  String get setupArchived;

  /// Settings → Archived accounts: what an archived card or loan owes.
  ///
  /// In en, this message translates to:
  /// **'{amount} owed'**
  String setupAmountOwed(String amount);

  /// Settings → Archived accounts, button that un-archives.
  ///
  /// In en, this message translates to:
  /// **'Show in sidebar'**
  String get setupShowInSidebar;

  /// Sidebar, top: every account's rows in one register.
  ///
  /// In en, this message translates to:
  /// **'All accounts'**
  String get setupAllAccounts;

  /// Tooltip on ✕ of a filter chip on All accounts. Esc is the key.
  ///
  /// In en, this message translates to:
  /// **'Show every row · Esc'**
  String get setupShowEveryRow;

  /// Pay setup, note by Save when the amount is empty.
  ///
  /// In en, this message translates to:
  /// **'Type how much comes in'**
  String get setupAmountMissing;

  /// Pay setup (twice a month, different amounts), note when one amount is empty. day is startDayOn: English "10th", Mongolian "10-нд".
  ///
  /// In en, this message translates to:
  /// **'Type how much comes in on the {day}'**
  String setupAmountMissingOn(String day);

  /// Pay setup (twice a month, different amounts), note before the days are typed.
  ///
  /// In en, this message translates to:
  /// **'Type how much comes in on the first payday'**
  String get setupAmountMissingFirst;

  /// Pay setup (twice a month, different amounts), note before the days are typed.
  ///
  /// In en, this message translates to:
  /// **'Type how much comes in on the second payday'**
  String get setupAmountMissingSecond;

  /// Pay setup, label beside one payday's amount (twice a month). Short. day is startDayOn: English "10th", Mongolian "10-нд".
  ///
  /// In en, this message translates to:
  /// **'On the {day}'**
  String setupOnDay(String day);

  /// Pay setup, label beside one payday's amount when pay varies. Short. day is startDayOn: English "10th", Mongolian "10-нд".
  ///
  /// In en, this message translates to:
  /// **'At least on the {day}'**
  String setupAtLeastOnDay(String day);

  /// Pay setup, label beside the first payday's amount before the days are typed. Short.
  ///
  /// In en, this message translates to:
  /// **'On the first payday'**
  String get setupOnFirst;

  /// Pay setup, label beside the second payday's amount before the days are typed. Short.
  ///
  /// In en, this message translates to:
  /// **'On the second payday'**
  String get setupOnSecond;

  /// Pay setup, label as above when pay varies. Short.
  ///
  /// In en, this message translates to:
  /// **'At least on the first payday'**
  String get setupAtLeastOnFirst;

  /// Pay setup, label as above when pay varies. Short.
  ///
  /// In en, this message translates to:
  /// **'At least on the second payday'**
  String get setupAtLeastOnSecond;

  /// Pay setup, note when a twice-a-month day is missing.
  ///
  /// In en, this message translates to:
  /// **'Say which two days of the month.'**
  String get setupWhichTwoDays;

  /// Pay setup, note when both twice-a-month days are the same.
  ///
  /// In en, this message translates to:
  /// **'Use two different days of the month.'**
  String get setupTwoDifferentDays;

  /// Pay setup, note when the every-few-weeks start date is missing. example is today as 2026.09.30.
  ///
  /// In en, this message translates to:
  /// **'When is a payday? ({example})'**
  String setupWhenPayday(String example);

  /// Pay setup dialog title for new pay; the Budget page's Income tab button when there is no pay yet.
  ///
  /// In en, this message translates to:
  /// **'Add your regular income'**
  String get setupAddYourPay;

  /// Pay setup dialog title when editing pay.
  ///
  /// In en, this message translates to:
  /// **'Your regular income'**
  String get setupYourPay;

  /// Pay setup, label beside the account pay goes into. Also the phone app’s Ledger, in place of Paid from, when the entry is money in: the account a refund or income went into. Short.
  ///
  /// In en, this message translates to:
  /// **'Paid into'**
  String get setupPaidInto;

  /// Pay setup, label beside the employer field. Short.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get setupFrom;

  /// Pay setup, hint in the empty employer field.
  ///
  /// In en, this message translates to:
  /// **'Who it’s from (optional)'**
  String get setupEmployerHint;

  /// Pay setup, hint in the empty name field.
  ///
  /// In en, this message translates to:
  /// **'Jenny’s job, or Child support'**
  String get setupNameHint;

  /// Pay setup, label beside "About the same each time" / "It varies". Short.
  ///
  /// In en, this message translates to:
  /// **'The amount is'**
  String get setupPayIs;

  /// Pay setup, choice: the amount doesn't change.
  ///
  /// In en, this message translates to:
  /// **'About the same each time'**
  String get setupPaySame;

  /// Pay setup, choice: the amount changes each time.
  ///
  /// In en, this message translates to:
  /// **'It varies'**
  String get setupPayVaries;

  /// Pay setup, label beside the amount when pay varies. Short.
  ///
  /// In en, this message translates to:
  /// **'Expect at least'**
  String get setupExpectAtLeast;

  /// Pay setup, label beside the amount. Short.
  ///
  /// In en, this message translates to:
  /// **'Each payday'**
  String get setupEachPayday;

  /// Pay setup (twice a month), choice: one amount both days.
  ///
  /// In en, this message translates to:
  /// **'Both paydays bring the same amount'**
  String get setupSameEachPaycheck;

  /// Pay setup (twice a month), choice: an advance one day, the rest the other.
  ///
  /// In en, this message translates to:
  /// **'The two paydays bring different amounts'**
  String get setupDifferentEachPaycheck;

  /// Pay setup, note: the one paycheck found in the ledger.
  ///
  /// In en, this message translates to:
  /// **'The last time it came: {amount}'**
  String setupLastPaycheck(String amount);

  /// Pay setup, note: the range of recent paychecks found (count is 2 or more).
  ///
  /// In en, this message translates to:
  /// **'Your last {count} paychecks: lowest {lowest} · highest {highest}'**
  String setupLastPaychecks(int count, String lowest, String highest);

  /// Pay setup, amber warning when the typed amount is above some recent paychecks.
  ///
  /// In en, this message translates to:
  /// **'Higher than {above} of your last {count} paychecks: the forecast may show more than comes in.'**
  String setupHigherThan(int above, int count);

  /// Pay setup and a bill's Edit, twice a month: the words around the two day-of-month boxes. first and second are where the boxes go.
  ///
  /// In en, this message translates to:
  /// **'On the {first} and the {second}'**
  String setupOnDaysField(String first, String second);

  /// Pay setup, amber note when both twice-a-month days are the 28th or later.
  ///
  /// In en, this message translates to:
  /// **'In shorter months both days land on the last day: one payday that month, not two.'**
  String get setupDaysMeet;

  /// Pay setup, label: where a payday that falls on a weekend moves. Short.
  ///
  /// In en, this message translates to:
  /// **'On a weekend'**
  String get setupOnWeekend;

  /// Was the pay setup's "Budget by" choice; unused since 2026-10-05, kept for the Mongolian review sheet.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get setupMonth;

  /// Pay setup, note for every-two-weeks pay (26 paydays).
  ///
  /// In en, this message translates to:
  /// **'{count} paydays a year, so some months count an extra one.'**
  String setupPaydaysAYear(int count);

  /// Pay setup, summary by Save. date is a full date in a sentence.
  ///
  /// In en, this message translates to:
  /// **'Next payday {date} · {amount}'**
  String setupNextPayday(String date, String amount);

  /// Pay setup, summary by Save when pay varies.
  ///
  /// In en, this message translates to:
  /// **'Next payday {date} · {amount} or more'**
  String setupNextPaydayOrMore(String date, String amount);

  /// Pay setup, summary by Save when pay comes more than once a month.
  ///
  /// In en, this message translates to:
  /// **'Next payday {date} · {amount} · about {perMonth} a month'**
  String setupNextPaydayMonthly(String date, String amount, String perMonth);

  /// Pay setup, summary by Save when pay varies and comes more than once a month.
  ///
  /// In en, this message translates to:
  /// **'Next payday {date} · {amount} or more · about {perMonth} a month'**
  String setupNextPaydayOrMoreMonthly(
    String date,
    String amount,
    String perMonth,
  );

  /// Pay setup, under the form, when Save is tried with the name empty: every paycheck has a name.
  ///
  /// In en, this message translates to:
  /// **'Type a name.'**
  String get setupNameMissing;

  /// Pay form, the date a repeating income starts from.
  ///
  /// In en, this message translates to:
  /// **'First payday'**
  String get setupFirstPayday;

  /// Pay form, when how often has a number or dates still missing.
  ///
  /// In en, this message translates to:
  /// **'Say how often it comes.'**
  String get setupHowOftenMissing;

  /// Pay form, when Ends says a date or a number of times and none is typed.
  ///
  /// In en, this message translates to:
  /// **'Say when it ends.'**
  String get setupEndsMissing;

  /// Pay setup, When: a choice beside Monthly, Twice a month, Every few weeks, for pay with no set day. Saving it is the same as “I don’t have regular pay”.
  ///
  /// In en, this message translates to:
  /// **'No set day'**
  String get setupNoSetDay;

  /// Pay form, when the end date is before the first payday.
  ///
  /// In en, this message translates to:
  /// **'It ends before its first payday.'**
  String get setupEndsEarly;

  /// Pay form, the label of the two days of the month for pay twice a month.
  ///
  /// In en, this message translates to:
  /// **'Paydays'**
  String get setupPaydays;

  /// Pay setup, under the form when When is No set day: what saving it does.
  ///
  /// In en, this message translates to:
  /// **'With no set day, the forecast doesn’t expect it. When it comes, mark it as Income.'**
  String get setupNoSetDayMeans;

  /// Pay setup, button: self-employed or between jobs; stops asking for pay.
  ///
  /// In en, this message translates to:
  /// **'I don’t have regular income'**
  String get setupNoRegularPay;

  /// Pay setup (editing), red button that removes the pay schedule.
  ///
  /// In en, this message translates to:
  /// **'Stop counting on this income'**
  String get setupStopPay;

  /// Budget's Income tab, a regular income's right-click menu: opens its form (#339).
  ///
  /// In en, this message translates to:
  /// **'Edit…'**
  String get payMenuEdit;

  /// Budget's Income tab, a regular income's right-click menu, coral: stops counting on it at once, with Undo; past paydays stay (#339).
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get payMenuDelete;

  /// The same Delete when categories are budgeted per this income: it first asks where they go (#339).
  ///
  /// In en, this message translates to:
  /// **'Delete…'**
  String get payMenuDeleteAsks;

  /// Toast after a regular income is stopped (its form's Stop, or Delete in its right-click menu, #339), when a payday was still to come. {amount} is like ₮1,050,000 and {date} like 11.25.
  ///
  /// In en, this message translates to:
  /// **'{name} stopped. {amount} still to come on {date} won’t be expected. Paydays that came stay.'**
  String ledgerPayStoppedNext(String name, String amount, String date);

  /// Toast after a regular income is stopped, when no payday was still to come (#339).
  ///
  /// In en, this message translates to:
  /// **'{name} stopped. Paydays that came stay.'**
  String ledgerPayStoppedNoNext(String name);

  /// Toast's second line after a regular income is stopped: the categories that were budgeted per it, moved where its popup said. {how} is like "Every month" or "Every pay period · Jenny" (#339).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category is now {how}.} other{{count} categories are now {how}.}}'**
  String ledgerPayStoppedMovedNow(int count, String how);

  /// Toast's second line when the stopped income's pay periods were what the Budget page ran by: it runs by month now (#339).
  ///
  /// In en, this message translates to:
  /// **'The budget now goes by month.'**
  String get ledgerPayStoppedByMonth;

  /// Dialog title when stopping a pay that categories are budgeted per. Coral.
  ///
  /// In en, this message translates to:
  /// **'Stop counting on this income?'**
  String get stopPayTitle;

  /// Stop-pay dialog: which categories have a set amount each of its pay periods or a bill every payday of it. names is a comma list.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category is set by this income’s pay periods: {names}} other{{count} categories are set by this income’s pay periods: {names}}}'**
  String stopPayPerIt(int count, String names);

  /// Stop-pay dialog, label over the choices: Every month, or another pay's periods.
  ///
  /// In en, this message translates to:
  /// **'From now, budget them by:'**
  String get stopPayFromNow;

  /// Stop-pay dialog, under Every month when some of the categories are bills every payday of this pay. names is a comma list.
  ///
  /// In en, this message translates to:
  /// **'Recurring payments that came every payday will come every month, starting on their next payday: {names}.'**
  String stopPayBillsMonthly(String names);

  /// Pay setup, main button.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get setupSavePay;

  /// Budget page, Income tab (a pay's line) and a pay's title: an account that was archived.
  ///
  /// In en, this message translates to:
  /// **'{name} (archived · no paydays until it’s back)'**
  String setupNameArchived(String name);

  /// A pay with no name and no employer, when there is more than one pay: Income into the account it goes into (the Income tab, the view dropdown, How often).
  ///
  /// In en, this message translates to:
  /// **'{category} into {account}'**
  String setupCategoryInto(String category, String account);

  /// Was Settings → Budget's label beside the pay list; unused since 2026-10-05 (pay is listed on the Budget page's Income tab).
  ///
  /// In en, this message translates to:
  /// **'Regular income'**
  String get setupPay;

  /// Budget page, Income tab, one pay. amounts is like "₮2,100,000 · monthly on the 25th".
  ///
  /// In en, this message translates to:
  /// **'{category} · {amounts} · into {account}'**
  String setupPayLine(String category, String amounts, String account);

  /// Budget page, Income tab, button beside a pay.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get setupEdit;

  /// Budget page, Income tab, after "I don't have regular pay".
  ///
  /// In en, this message translates to:
  /// **'You said you don’t have regular income, so the forecast doesn’t ask for it.'**
  String get setupSaidNoPay;

  /// Budget page, Income tab, button that undoes "I don't have regular pay".
  ///
  /// In en, this message translates to:
  /// **'Ask me again'**
  String get setupAskAgain;

  /// Budget page, Income tab, the add button when some pay is already set up.
  ///
  /// In en, this message translates to:
  /// **'Add regular income'**
  String get setupAddOtherPay;

  /// Suggested file name in the Save dialog when saving the recovery key to a text file. Keep .txt.
  ///
  /// In en, this message translates to:
  /// **'BetterBudget recovery key.txt'**
  String get startKeyFileName;

  /// Confirm button of the macOS Save dialog for the recovery key file.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get startSave;

  /// Whole content of the text file the recovery key is saved to (Save… on the recovery key screen). key is the key itself (letters and digits); date is 2026.09.30. Keep the blank lines.
  ///
  /// In en, this message translates to:
  /// **'BetterBudget recovery key\n\n{key}\n\nMade {date}.\n\nIt opens your BetterBudget ledger and its backups on another computer, or on a phone that records spending. BetterBudget doesn’t keep a copy, and it can’t be replaced: without it, the ledger can’t be opened anywhere else.\n\nKeep it somewhere safe, away from this computer, where the other person who manages the money can find it. Don’t keep this file in the same folder as your backups.\n'**
  String startKeyFileText(String key, String date);

  /// Recovery key setup screen (shown once at first launch), title.
  ///
  /// In en, this message translates to:
  /// **'Your recovery key'**
  String get startKeyTitle;

  /// Recovery key setup screen, paragraph under the title, above the key.
  ///
  /// In en, this message translates to:
  /// **'BetterBudget encrypts your ledger and its backups. This key opens them on another computer, and on each phone that records spending. This is the only time it’s shown: BetterBudget doesn’t keep a copy, and it can’t be replaced.'**
  String get startKeyIntro;

  /// Recovery key setup screen, small note right under the key.
  ///
  /// In en, this message translates to:
  /// **'Keep it away from this computer, where the other person who manages the money can find it: printed with your important papers, or on another drive.'**
  String get startKeyWhere;

  /// Recovery key setup screen, button that opens a Save dialog to save the key to a file.
  ///
  /// In en, this message translates to:
  /// **'Save…'**
  String get startSaveEllipsis;

  /// Recovery key setup screen, the Save… button once the key file was saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get startSaved;

  /// Recovery key setup screen, button that copies the key.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get startCopy;

  /// Recovery key setup screen, the Copy button once the key was copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get startCopied;

  /// Recovery key setup screen, shown when an existing unencrypted ledger is about to be encrypted. 'Back up to…' is the name of the button in Settings → Backups; use the same name.
  ///
  /// In en, this message translates to:
  /// **'Copies you saved elsewhere with Back up to… before today aren’t encrypted. Replace them with a new Back up to….'**
  String get startOldCopies;

  /// Recovery key setup screen, red warning after the key was copied but not saved.
  ///
  /// In en, this message translates to:
  /// **'Copied · paste it somewhere off this computer before you continue. The clipboard is cleared in a minute.'**
  String get startCopiedWarning;

  /// Recovery key setup screen, red warning while the key is neither saved nor copied.
  ///
  /// In en, this message translates to:
  /// **'If you continue without saving or copying it, it’s gone: BetterBudget can’t show it again, and if this computer is lost, your ledger and its backups can’t be opened.'**
  String get startNotKeptWarning;

  /// Button on the recovery key setup and entry screens.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get startContinue;

  /// Recovery key entry screen (this computer has no key), title.
  ///
  /// In en, this message translates to:
  /// **'Enter your recovery key'**
  String get startEnterTitle;

  /// Recovery key entry screen, red text button when a ledger is already on this computer; opens a warning.
  ///
  /// In en, this message translates to:
  /// **'Start a new ledger instead…'**
  String get startNewLedgerInstead;

  /// Warning dialog before starting fresh when a ledger is on this computer, title.
  ///
  /// In en, this message translates to:
  /// **'Start a new ledger?'**
  String get startSetAsideTitle;

  /// Start a new ledger? dialog, body. name is a file name like betterbudget.set-aside-20260930-101500.sqlite.
  ///
  /// In en, this message translates to:
  /// **'The ledger already on this computer can only be opened with its own recovery key. It won’t be deleted: it’s moved aside as {name}, in BetterBudget’s folder, so you can open it later if you find its key.'**
  String startSetAsideBodyNamed(String name);

  /// Start a new ledger? dialog, body, when the new file name isn't known.
  ///
  /// In en, this message translates to:
  /// **'The ledger already on this computer can only be opened with its own recovery key. It won’t be deleted: it’s moved aside, in BetterBudget’s folder, so you can open it later if you find its key.'**
  String get startSetAsideBody;

  /// Cancel button in the recovery key dialogs.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get startCancel;

  /// Start a new ledger? dialog, red confirm button.
  ///
  /// In en, this message translates to:
  /// **'Move it aside and start new'**
  String get startSetAsideConfirm;

  /// Settings → Security → Check my recovery key… dialog, title.
  ///
  /// In en, this message translates to:
  /// **'Check your recovery key'**
  String get startCheckTitle;

  /// Check your recovery key dialog, text above the field.
  ///
  /// In en, this message translates to:
  /// **'Type the key you saved. BetterBudget checks whether it opens this ledger. It never shows the key.'**
  String get startCheckBody;

  /// Check your recovery key dialog, button.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get startCheckAction;

  /// Check your recovery key dialog, error under the field when the key is wrong.
  ///
  /// In en, this message translates to:
  /// **'No · this key doesn’t open this ledger'**
  String get startCheckNo;

  /// Check your recovery key dialog, green line when the key is right.
  ///
  /// In en, this message translates to:
  /// **'Yes · this key opens this ledger'**
  String get startCheckYes;

  /// Dialog when restoring a backup made under another ledger's key, title.
  ///
  /// In en, this message translates to:
  /// **'This backup has its own key'**
  String get startBackupKeyTitle;

  /// Backup with its own key dialog, text above the field.
  ///
  /// In en, this message translates to:
  /// **'It isn’t encrypted with this ledger’s key. It may be from another ledger: type that ledger’s recovery key to restore it. Your own key doesn’t change.'**
  String get startBackupKeyBody;

  /// Backup with its own key dialog, button.
  ///
  /// In en, this message translates to:
  /// **'Open backup'**
  String get startBackupKeyAction;

  /// Check your recovery key dialog, button once the key matched.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get startClose;

  /// Error under the recovery key field when Cyrillic letters are typed. The key is Latin letters and digits; ABC is the macOS keyboard name.
  ///
  /// In en, this message translates to:
  /// **'Your keyboard is typing Cyrillic · switch to ABC to type the key'**
  String get startKeyCyrillic;

  /// Error under the recovery key field when too few or too many characters are typed, e.g. '17 of 25 characters'.
  ///
  /// In en, this message translates to:
  /// **'{typed} of {total} characters'**
  String startKeyLength(int typed, int total);

  /// Error under the recovery key field when the key's check character doesn't match (a typo).
  ///
  /// In en, this message translates to:
  /// **'A character is wrong · check the key against your copy'**
  String get startKeyChecksum;

  /// Recovery key entry screen, message under the title when the stored key doesn't fit the ledger.
  ///
  /// In en, this message translates to:
  /// **'The key kept on this computer doesn’t open the ledger here. Type the ledger’s recovery key to open it.'**
  String get startEntryKeptKeyWrong;

  /// Recovery key entry screen, message when this computer has no key but has a ledger.
  ///
  /// In en, this message translates to:
  /// **'There’s a ledger on this computer. Type its recovery key to open it.'**
  String get startEntryLedgerHere;

  /// Recovery key entry screen (Linux without a keychain), message when there's a ledger here.
  ///
  /// In en, this message translates to:
  /// **'This computer has no keychain BetterBudget can use, so it asks for your recovery key each time it opens. There’s a ledger on this computer. Type its recovery key to open it.'**
  String get startEntryLedgerHereEveryLaunch;

  /// Recovery key entry screen, error under the field.
  ///
  /// In en, this message translates to:
  /// **'That key doesn’t open the ledger on this computer'**
  String get startKeyWrongHere;

  /// Recovery key entry screen, error under the field. error is a technical error type name, left in English.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t keep the key on this computer · {error}'**
  String startCouldntKeepKey(String error);

  /// Full-screen heading at launch, after the recovery key setup, when the key couldn't be stored.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t keep the key on this computer'**
  String get startCouldntKeepKeyNothingEncrypted;

  /// Full-screen error at launch, the line under 'Couldn’t keep the key on this computer'.
  ///
  /// In en, this message translates to:
  /// **'Nothing was encrypted.'**
  String get startNothingEncrypted;

  /// Full-screen heading at launch when the ledger couldn't be opened.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open your ledger'**
  String get startCouldntOpen;

  /// Full-screen heading at launch when the computer's keychain wouldn't give the ledger's key.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read the key kept on this computer'**
  String get startCouldntReadKey;

  /// Full-screen error at launch, the line under 'Couldn’t read the key kept on this computer'.
  ///
  /// In en, this message translates to:
  /// **'Your ledger hasn’t been touched.'**
  String get startLedgerNotTouched;

  /// Full-screen heading at launch when the ledger was saved by a newer version of the app than this one (an old copy of the app was opened). No Try again: it can't work.
  ///
  /// In en, this message translates to:
  /// **'Your ledger was saved by a newer BetterBudget'**
  String get startNewerLedger;

  /// Full-screen error at launch, the line under 'Your ledger was saved by a newer BetterBudget'.
  ///
  /// In en, this message translates to:
  /// **'Nothing in it was changed. Update BetterBudget on this computer, or open the newer copy you already have.'**
  String get startNewerLedgerNote;

  /// Button on the full-screen error at launch: does the step that failed again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get startTryAgain;

  /// Link on the full-screen error at launch: shows the technical error under it.
  ///
  /// In en, this message translates to:
  /// **'Show details'**
  String get startShowDetails;

  /// Toast after launch when some old backup copies couldn't be encrypted. names is a comma-separated list of file names.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 old copy couldn’t be encrypted and is still readable: {names}} other{{count} old copies couldn’t be encrypted and are still readable: {names}}}'**
  String startCopiesFailed(int count, String names);

  /// Toast after launch when old backup copies were encrypted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Encrypted 1 old copy of your ledger} other{Encrypted {count} old copies of your ledger}}'**
  String startCopiesEncrypted(int count);

  /// Reason shown after 'Couldn’t open the ledger · ' when encrypting the ledger file failed its check. name is a file name.
  ///
  /// In en, this message translates to:
  /// **'The encrypted copy of {name} didn’t check out'**
  String startEncryptedCopyFailed(String name);

  /// Settings → Backups, restore error toast: there's no ledger file to restore into.
  ///
  /// In en, this message translates to:
  /// **'Nothing to restore into'**
  String get startRestoreNothingInto;

  /// Settings → Backups, restore error toast.
  ///
  /// In en, this message translates to:
  /// **'That backup is from a newer BetterBudget · update the app first'**
  String get startRestoreNewer;

  /// Settings → Backups, restore error toast.
  ///
  /// In en, this message translates to:
  /// **'That file isn’t a BetterBudget backup'**
  String get startRestoreNotABackup;

  /// Settings → Backups, restore error.
  ///
  /// In en, this message translates to:
  /// **'That backup can’t be opened with this ledger’s key · it may be from another ledger, or damaged'**
  String get startRestoreNeedsKey;

  /// Backup with its own key dialog, error under the key field.
  ///
  /// In en, this message translates to:
  /// **'That key doesn’t open this backup · it may be from another ledger, or damaged'**
  String get startRestoreWrongKey;

  /// Settings → Backups, restore error toast.
  ///
  /// In en, this message translates to:
  /// **'That backup is damaged'**
  String get startRestoreDamaged;

  /// Settings → Backups, restore error toast.
  ///
  /// In en, this message translates to:
  /// **'That backup has no accounts in it'**
  String get startRestoreNoAccounts;

  /// Name of a transaction's cleared state: the bank hasn't confirmed it yet (pending). Shown in the header key and register tabs.
  ///
  /// In en, this message translates to:
  /// **'Uncleared'**
  String get startUncleared;

  /// Name of a transaction's cleared state: the bank has it.
  ///
  /// In en, this message translates to:
  /// **'Cleared'**
  String get startCleared;

  /// Name of a transaction's cleared state: matched to a bank statement and locked.
  ///
  /// In en, this message translates to:
  /// **'Reconciled'**
  String get startReconciled;

  /// Register row, payee of an account's opening balance.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get startOpeningBalance;

  /// Register row, category column of an account's opening balance (the account the app keeps them in). Singular: each row is one account's.
  ///
  /// In en, this message translates to:
  /// **'Opening balance'**
  String get startOpeningBalances;

  /// Register row, category column of the difference a reconcile posted to match a bank statement.
  ///
  /// In en, this message translates to:
  /// **'Balance adjustments'**
  String get startBalanceAdjustments;

  /// Register row, payee of the difference a reconcile posted to match a bank statement.
  ///
  /// In en, this message translates to:
  /// **'Reconcile adjustment'**
  String get startReconcileAdjustment;

  /// Register row, category column of a transfer between two accounts.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get startTransfer;

  /// Register row, category column of a split transaction, e.g. '3 categories'.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 category} other{{count} categories}}'**
  String startSplitCategories(int count);

  /// How a row names an account that was deleted, e.g. 'TDB Checking (deleted)'.
  ///
  /// In en, this message translates to:
  /// **'{name} (deleted)'**
  String startDeletedAccount(String name);

  /// Register row, small note on a pending row the bank still hasn't confirmed after 14+ days. Lowercase in English.
  ///
  /// In en, this message translates to:
  /// **'not cleared for {days} days'**
  String startStaleNote(int days);

  /// Register row, small note on a row still not cleared though the account was reconciled to a bank statement dated on or after it: the bank's statement didn't have it, so it may never have happened. date is a day like 09.10. Lowercase in English.
  ///
  /// In en, this message translates to:
  /// **'not on the {date} statement'**
  String startNotOnStatement(String date);

  /// Register row and bill list, small note on a scheduled bill or income one day past its date. Lowercase in English.
  ///
  /// In en, this message translates to:
  /// **'due yesterday'**
  String get startDueYesterday;

  /// Register row and bill list, small note on a scheduled bill or income past its date, e.g. 'due 7 days ago'.
  ///
  /// In en, this message translates to:
  /// **'due {days} days ago'**
  String startDueDaysAgo(int days);

  /// Register row, small note on a scheduled bill or income one day past its date: Working leaves scheduled rows out until they are confirmed. Lowercase in English.
  ///
  /// In en, this message translates to:
  /// **'due yesterday · not in Working yet'**
  String get rowsDueYesterdayNotInWorking;

  /// Register row, small note on a scheduled bill or income past its date, e.g. 'due 7 days ago · not in Working yet': Working leaves scheduled rows out until they are confirmed. The forecast's bill list says only startDueDaysAgo, since the forecast counts it as today.
  ///
  /// In en, this message translates to:
  /// **'due {days} days ago · not in Working yet'**
  String rowsDueDaysAgoNotInWorking(int days);

  /// A day of the month something happens on, inside the pay phrases below: English '25th'. Mongolian puts the dative ending on the number ('25-нд', '2-т'); isTwo is 'yes' when the number ends in 2 (хоёр → хоёрт).
  ///
  /// In en, this message translates to:
  /// **'{ordinal}'**
  String startDayOn(String ordinal, int day, String isTwo);

  /// How often pay comes, e.g. 'monthly on the 25th'. day comes from startDayOn. Lowercase in English: it's used inside lines.
  ///
  /// In en, this message translates to:
  /// **'monthly on the {day}'**
  String startPayMonthly(String day);

  /// Pay twice a month, e.g. 'on the 10th and 25th'. first and second come from startDayOn; firstDay is the bare number of the first day.
  ///
  /// In en, this message translates to:
  /// **'on the {first} and {second}'**
  String startPayTwiceMonthly(String first, String second, int firstDay);

  /// How often pay comes.
  ///
  /// In en, this message translates to:
  /// **'every week'**
  String get startPayEveryWeek;

  /// How often pay comes, e.g. 'every 2 weeks'.
  ///
  /// In en, this message translates to:
  /// **'every {weeks} weeks'**
  String startPayEveryWeeks(int weeks);

  /// Pay line, e.g. '₮2,100,000 monthly on the 25th'. when is one of the pay phrases above.
  ///
  /// In en, this message translates to:
  /// **'{amount} {when}'**
  String startPayAmountWhen(String amount, String when);

  /// Pay line for pay that varies, e.g. '₮2,100,000 or more monthly on the 25th'.
  ///
  /// In en, this message translates to:
  /// **'{amount} or more {when}'**
  String startPayAmountOrMoreWhen(String amount, String when);

  /// Pay line in Settings, e.g. '₮2,100,000 · monthly on the 25th'.
  ///
  /// In en, this message translates to:
  /// **'{amount} · {when}'**
  String startPayAmountDotWhen(String amount, String when);

  /// Pay line in Settings for pay that varies, e.g. '₮2,100,000 or more · monthly on the 25th'.
  ///
  /// In en, this message translates to:
  /// **'{amount} or more · {when}'**
  String startPayAmountOrMoreDotWhen(String amount, String when);

  /// Pay twice a month with a different amount each payday, e.g. '₮500,000 on the 10th and ₮1,600,000 on the 25th'. The days come from startDayOn.
  ///
  /// In en, this message translates to:
  /// **'{first} on the {firstDay} and {second} on the {secondDay}'**
  String startPaySplit(
    String first,
    String firstDay,
    String second,
    String secondDay,
  );

  /// Like startPaySplit, for pay that varies: 'at least ₮500,000 on the 10th and ₮1,600,000 on the 25th'.
  ///
  /// In en, this message translates to:
  /// **'at least {first} on the {firstDay} and {second} on the {secondDay}'**
  String startPaySplitAtLeast(
    String first,
    String firstDay,
    String second,
    String secondDay,
  );

  /// Name of the budget span when budgeting by pay period, e.g. on a filter chip before its dates.
  ///
  /// In en, this message translates to:
  /// **'This pay period'**
  String get startThisPayPeriod;

  /// Name of the budget span when budgeting by calendar month, e.g. on a filter chip before its dates.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get startThisMonth;

  /// Register tab row, beside Add: button that opens a bank file to bring its rows in.
  ///
  /// In en, this message translates to:
  /// **'Import transactions…'**
  String get importButton;

  /// Import window title. account is the account's name.
  ///
  /// In en, this message translates to:
  /// **'Import into {account}'**
  String importTitle(Object account);

  /// Open dialog: name of the file type group for .xls and .xlsx.
  ///
  /// In en, this message translates to:
  /// **'Excel files'**
  String get importExcelFiles;

  /// Open dialog: name of the file type group for .csv and .txt.
  ///
  /// In en, this message translates to:
  /// **'Text files (CSV)'**
  String get importTextFiles;

  /// Open dialog: name of the file type group for .ofx, .qfx and .qbo, the download banks label Quicken or Microsoft Money.
  ///
  /// In en, this message translates to:
  /// **'Bank downloads (OFX, QFX, QBO)'**
  String get importOfxFiles;

  /// Toast when a picked file can't be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read {file}. BetterBudget reads Excel (.xls, .xlsx), CSV and OFX files.'**
  String importCouldntRead(Object file);

  /// Heading of the phone's page when a bank file is sent to BetterBudget from another app: the person taps the bank account or card it is from.
  ///
  /// In en, this message translates to:
  /// **'Which account is this file for?'**
  String get importWhichAccount;

  /// Said on the phone when a bank file is sent to BetterBudget from another app and the ledger has no bank account or card to put it in.
  ///
  /// In en, this message translates to:
  /// **'To import {file}, first add the bank account or card it’s from on Accounts.'**
  String importSentNoAccount(Object file);

  /// Under a bank file's name on the phone's "Which account is this file for?" page: the first and last days of the file's rows.
  ///
  /// In en, this message translates to:
  /// **'Rows from {from} to {to}'**
  String importFileDays(Object from, Object to);

  /// Under a bank file's name on the phone's "Which account is this file for?" page, when all its rows are on one day.
  ///
  /// In en, this message translates to:
  /// **'Rows on {day}'**
  String importFileOneDay(Object day);

  /// Said when a bank file is locked with a password (an Excel file saved with one), so it can't be read.
  ///
  /// In en, this message translates to:
  /// **'{file} is locked. Open it in Excel or Numbers (type its password if it asks for one), save a copy without a password, and import that copy.'**
  String importLocked(Object file);

  /// Plain popup when a file of a kind BetterBudget reads (Excel, CSV, OFX) couldn't be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read {file}. The file may be damaged; download it from your bank again.'**
  String importCouldntReadDamaged(Object file);

  /// Toast when a file has nothing that looks like a transaction.
  ///
  /// In en, this message translates to:
  /// **'{file} has no rows with a date in them.'**
  String importNoDates(Object file);

  /// Import window, when the file has the same layout as the last one imported into this account.
  ///
  /// In en, this message translates to:
  /// **'Read with the columns you set for this account last time.'**
  String get importSavedColumns;

  /// Import window: button that shows the file's columns to change what each holds.
  ///
  /// In en, this message translates to:
  /// **'Change columns'**
  String get importChangeColumns;

  /// Import window, above the file's columns.
  ///
  /// In en, this message translates to:
  /// **'Choose what each column holds. The app filled in its best guess; check the date and the amount.'**
  String get importColumnsHint;

  /// Import window, a column's choice: the column is left out.
  ///
  /// In en, this message translates to:
  /// **'Not used'**
  String get importRoleIgnore;

  /// Import window, a column's choice.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get importRoleDate;

  /// Import window, a column's choice: one column with money in and out, signed.
  ///
  /// In en, this message translates to:
  /// **'Amount (+ in, − out)'**
  String get importRoleAmount;

  /// Import window, a column's choice.
  ///
  /// In en, this message translates to:
  /// **'Money in'**
  String get importRoleIn;

  /// Import window, a column's choice.
  ///
  /// In en, this message translates to:
  /// **'Money out'**
  String get importRoleOut;

  /// Import window, a column's choice: who the money went to or came from.
  ///
  /// In en, this message translates to:
  /// **'Payee'**
  String get importRolePayee;

  /// Import window, a column's choice: the bank's description.
  ///
  /// In en, this message translates to:
  /// **'Memo'**
  String get importRoleMemo;

  /// Import window, a column's choice: the bank's running balance after each row, used to check the reading.
  ///
  /// In en, this message translates to:
  /// **'Bank’s balance'**
  String get importRoleBalance;

  /// Import window, when no rows can be read yet.
  ///
  /// In en, this message translates to:
  /// **'Choose the date column and the amount (or money in and money out).'**
  String get importNeedDateAmount;

  /// Import window, before two choices, when a date like 03.04 could be read either way.
  ///
  /// In en, this message translates to:
  /// **'Dates in this file:'**
  String get importDateOrder;

  /// Import window, date choice. date is the file's first date read this way, in words.
  ///
  /// In en, this message translates to:
  /// **'Day first: {date}'**
  String importDayFirst(Object date);

  /// Import window, date choice. date is the file's first date read this way, in words.
  ///
  /// In en, this message translates to:
  /// **'Month first: {date}'**
  String importMonthFirst(Object date);

  /// Import window, before two choices, when one column holds the amount.
  ///
  /// In en, this message translates to:
  /// **'In the amount column:'**
  String get importSignLabel;

  /// Import window, sign choice (the usual).
  ///
  /// In en, this message translates to:
  /// **'minus is money out'**
  String get importMinusOut;

  /// Import window, sign choice (some card statements).
  ///
  /// In en, this message translates to:
  /// **'plus is money out'**
  String get importPlusOut;

  /// Import window: how many of the file's rows the import will write or clear.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row to import} other{{count} rows to import}}'**
  String importCountToImport(int count);

  /// Import window: how many of the file's rows won't come in, because they're already in the ledger or the opening balance.
  ///
  /// In en, this message translates to:
  /// **'{count} skipped'**
  String importCountSkipped(int count);

  /// Import window, after the line saying the balance is apart from the bank: what the rows skipped for the opening balance add up to.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The 1 row the opening balance already counts comes to {amount}.} other{The {count} rows the opening balance already counts come to {amount}.}}'**
  String importHeldCome(int count, Object amount);

  /// Import window warning: the balance column doesn't agree with the amounts.
  ///
  /// In en, this message translates to:
  /// **'Row {row} of the file: the bank’s balance is {found}, but the amounts before it come to {expected}. A column may be set wrong. You can still import.'**
  String importBalanceOff(int row, Object found, Object expected);

  /// Import window, after the balance warning, when more than one row is off.
  ///
  /// In en, this message translates to:
  /// **'{count} rows don’t add up in all.'**
  String importBalanceOffCount(int count);

  /// Import window: the account's cleared balance after importing equals the file's last balance.
  ///
  /// In en, this message translates to:
  /// **'After this, the cleared balance matches the bank: {amount}.'**
  String importClearedMatches(Object amount);

  /// Import window: the account's cleared balance after importing differs from the file's last balance.
  ///
  /// In en, this message translates to:
  /// **'{diff} apart from the bank. After this, the cleared balance is {ours}; the bank’s file ends at {bank}. Rows from before this file, or ones not cleared, can make the difference.'**
  String importClearedDiffers(Object ours, Object bank, Object diff);

  /// Import window, an OFX file: the account's cleared balance after importing equals the one balance the file gives. date in words.
  ///
  /// In en, this message translates to:
  /// **'After this, the cleared balance matches the bank’s on {date}: {amount}.'**
  String importClearedMatchesOn(Object amount, Object date);

  /// Import window, an OFX file: the account's cleared balance after importing differs from the one balance the file gives. date in words.
  ///
  /// In en, this message translates to:
  /// **'{diff} apart from the bank. After this, the cleared balance is {ours}; the bank’s was {bank} on {date}. Rows after that day, rows from before this file, or ones not cleared, can make the difference.'**
  String importClearedDiffersOn(
    Object ours,
    Object bank,
    Object date,
    Object diff,
  );

  /// Import window for a new account: the balance before the file's first row and after its last, which the account's opening balance is made from. from/to in words.
  ///
  /// In en, this message translates to:
  /// **'This file starts at {start} on {from} and ends at {end} on {to}. The account starts from it.'**
  String importStartsEnds(Object start, Object from, Object end, Object to);

  /// Import window for a new credit card or loan: what was owed before the file's first row and after its last. from/to in words.
  ///
  /// In en, this message translates to:
  /// **'This file starts with {start} owed on {from} and ends with {end} owed on {to}. The account starts from it.'**
  String importStartsEndsOwed(Object start, Object from, Object end, Object to);

  /// Import window for a new account: label before the date the file's rows come in from.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get importStartFrom;

  /// Import window for a new account: button beside the Start from date that sets it back to the file's first row.
  ///
  /// In en, this message translates to:
  /// **'The whole file'**
  String get importWholeFile;

  /// Import window for a new account, beside the Start from date: rows dated before it don't come in.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 earlier row in this file is left out} other{{count} earlier rows in this file are left out}}'**
  String importEarlierLeftOut(int count);

  /// Import window for a new account started partway into its file: the balance worked out for the start day, and the file's last balance. from/to in words.
  ///
  /// In en, this message translates to:
  /// **'The account starts on {from} at {start}. The file ends at {end} on {to}.'**
  String importStartsOn(Object from, Object start, Object end, Object to);

  /// Import window for a new credit card or loan started partway into its file. from/to in words.
  ///
  /// In en, this message translates to:
  /// **'The account starts on {from} with {start} owed. The file ends with {end} owed on {to}.'**
  String importStartsOnOwed(Object from, Object start, Object end, Object to);

  /// Import window for a new account whose file has no balance in it; question is the new account's own question (What's in this account today? / What do you owe on it today?), a whole sentence.
  ///
  /// In en, this message translates to:
  /// **'This file doesn’t give a balance. {question}'**
  String importNoBalance(Object question);

  /// Import window for a new account, beside the amount field shown when the file has no balance.
  ///
  /// In en, this message translates to:
  /// **'Empty starts the account at {zero} before the file’s first row'**
  String importNoBalanceHint(Object zero);

  /// Import window: a bill waiting for Confirm that a bank row of exactly its amount pays (#597). bank is the bank's words for the row.
  ///
  /// In en, this message translates to:
  /// **'{name} {amount}, due {due}, was paid on {paid} by “{bank}”: it’s confirmed and cleared.'**
  String importBillPaid(
    String name,
    String amount,
    String due,
    String paid,
    String bank,
  );

  /// Import window: after three named bills, how many more the file's rows pay (#597).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more payment waiting for Confirm is paid the same way.} other{{count} more payments waiting for Confirm are paid the same way.}}'**
  String importBillsPaidMore(int count);

  /// What an import that only paid bills waiting for Confirm did, as the name of the action Undo takes back (#597).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment made} other{{count} payments made}}'**
  String importBillsPaidLabel(int count);

  /// Import button when the file brings nothing new and clears rows, a bill waiting for Confirm among them (#597).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Clear 1 row} other{Clear {count} rows}}'**
  String importDoOnlyClearRows(int count);

  /// Import window, main button. count is new rows plus matched ones.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Import 1 row} other{Import {count} rows}}'**
  String importDo(int count);

  /// Import window, in place of the main button when every row is already in.
  ///
  /// In en, this message translates to:
  /// **'Nothing new in this file'**
  String get importNothingNew;

  /// Import window button.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get importCancel;

  /// Toast and undo-menu label after an import.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Imported 1 row} other{Imported {count} rows}}'**
  String importDone(int count);

  /// Part of the import toast, after " · ".
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 typed row now cleared} other{{count} typed rows now cleared}}'**
  String importMatchedToast(int count);

  /// Part of the import toast, after " · ": rows whose payee has no earlier category went to the app's holding category.
  ///
  /// In en, this message translates to:
  /// **'{count} in “{name}”'**
  String importUncategorizedToast(int count, Object name);

  /// Name of the category the app makes for imported rows whose payee has no earlier category. Saved in the language showing when it's made.
  ///
  /// In en, this message translates to:
  /// **'Not categorized'**
  String get importUncategorized;

  /// Plain popup when importing failed for a reason the app has no words for; the technical reason is behind Show details.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t import those rows'**
  String get importCouldntImportRows;

  /// Toast when an import fails; nothing was written.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t import: {problem}'**
  String importCouldntImport(Object problem);

  /// Import window, main button when typed rows match too. count is new rows, cleared the typed rows that become cleared.
  ///
  /// In en, this message translates to:
  /// **'Import {count} rows · clear {cleared}'**
  String importDoClear(int count, int cleared);

  /// Import window, main button when nothing is new but typed rows match.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Clear 1 typed row} other{Clear {count} typed rows}}'**
  String importDoOnlyClear(int count);

  /// Import window warning. rows is a list of row numbers, like 12, 15, 40.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Row {rows} of the file has a date but no amount this can read, so it’s left out.} other{Rows {rows} of the file have a date but no amount this can read, so they’re left out.}}'**
  String importNoAmountRows(int count, Object rows);

  /// Import window warning: new rows overlap dates already imported. from/to in words.
  ///
  /// In en, this message translates to:
  /// **'The new rows fall between {from} and {to}, where this account already has {count} imported rows. If this file repeats an earlier one in another form, they’re duplicates.'**
  String importOverlap(Object from, Object to, int count);

  /// Import window button under the overlap warning.
  ///
  /// In en, this message translates to:
  /// **'Leave the new rows out'**
  String get importLeaveNewOut;

  /// Import preview: an uncleared typed row near a new bank row of another amount; maybe the same purchase.
  ///
  /// In en, this message translates to:
  /// **'You typed {payee} {typed} on {typedDate}. The bank has {bank} on {bankDate}.'**
  String importMaybeSame(
    String payee,
    String typed,
    String typedDate,
    String bank,
    String bankDate,
  );

  /// Button under importMaybeSame: the bank row matches the typed one, which takes the bank's amount.
  ///
  /// In en, this message translates to:
  /// **'Same purchase: take the bank’s {amount}'**
  String importSamePurchase(String amount);

  /// Import window note: typed rows the bank file doesn't have (another amount, or not posted).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row you typed between {from} and {to} isn’t in this file: {list}. It stays not cleared.} other{{count} rows you typed between {from} and {to} aren’t in this file: {list}. They stay not cleared.}}'**
  String importUnmatched(int count, Object from, Object to, Object list);

  /// One typed row in the importUnmatched list.
  ///
  /// In en, this message translates to:
  /// **'{payee} {amount} on {date}'**
  String importUnmatchedItem(Object payee, Object amount, Object date);

  /// Last item of the importUnmatched list when it's cut short.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String importUnmatchedMore(int count);

  /// Entry row, under a transfer from an account in another currency: before the field for what left it.
  ///
  /// In en, this message translates to:
  /// **'Sent from {account}:'**
  String rowsLeftOther(Object account);

  /// Entry row, under a transfer to an account in another currency: before the field for what arrives there.
  ///
  /// In en, this message translates to:
  /// **'Arrives in {account}:'**
  String rowsArrivesOther(Object account);

  /// Popup at the bottom when an entry row can’t be saved: a transfer between currencies needs the other side's amount.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount sent from {account}'**
  String rowsErrorLeftOther(Object account);

  /// Popup at the bottom when an entry row can’t be saved: a transfer between currencies needs the other side's amount.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount arriving in {account}'**
  String rowsErrorArrivesOther(Object account);

  /// Entry row, after both amounts of a transfer between currencies: the rate they make. rate is what one unit of the dearer currency costs in the other, like ₮3,450.00; one is that unit, like $1 or €1.
  ///
  /// In en, this message translates to:
  /// **'{rate} per {one}'**
  String rowsRatePer(String rate, String one);

  /// Toast when a row can't move to an account in another currency.
  ///
  /// In en, this message translates to:
  /// **'That account is in another currency'**
  String get ledgerDbOtherCurrency;

  /// Toast when a transfer between currencies has only one amount.
  ///
  /// In en, this message translates to:
  /// **'Accounts in two currencies need a transfer with both amounts'**
  String get ledgerDbNeedsOtherAmount;

  /// New account page: label before the currency choice.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get setupCurrency;

  /// New account page, under the currency choice.
  ///
  /// In en, this message translates to:
  /// **'Every amount in this account is in it, and it can’t be changed later yet. Net worth shows each currency on its own line.'**
  String get setupCurrencyHint;

  /// Register, memo line of a transfer between currencies: the other account, what it got or sent in its currency, and the rate (rate like ₮3,450.00, one like $1).
  ///
  /// In en, this message translates to:
  /// **'{account}: {amount} · {rate} per {one}'**
  String rowsExchangeNote(
    Object account,
    Object amount,
    Object rate,
    String one,
  );

  /// Savings page, one item in savingsOnlyOne's list: an account in another currency and what is in it (a minus when overdrawn)
  ///
  /// In en, this message translates to:
  /// **'{account} {amount}'**
  String savingsOtherHeld(String account, String amount);

  /// Savings page, one item in savingsOnlyOne's list: a card or loan in another currency and what is owed on it
  ///
  /// In en, this message translates to:
  /// **'{account} {amount} owed'**
  String savingsOtherOwed(String account, String amount);

  /// Savings page: under the steps, when some accounts are in another currency than the one Savings counts (the Safety net category's, else the one most accounts are in). accounts is their names; currency is that currency's name, like Mongolian Tugrik.
  ///
  /// In en, this message translates to:
  /// **'Not counted here yet: {accounts}. Savings counts one currency for now: {currency}.'**
  String savingsOnlyOne(String accounts, String currency);

  /// Import window: coral warning when the file names one currency (tugrik or dollars) and the account is in another. fileCurrency and accountCurrency are currency names, like US Dollar; example is an amount as the file means it, asIs as it would be read.
  ///
  /// In en, this message translates to:
  /// **'This file looks like it’s in {fileCurrency}, and {account} is in {accountCurrency}. Amounts come in as they are: {example} would become {asIs}.'**
  String importFileIn(
    String fileCurrency,
    String account,
    String accountCurrency,
    String example,
    String asIs,
  );

  /// After “Couldn’t open the ledger · ”: an older build opened a ledger a newer one saved, and refused.
  ///
  /// In en, this message translates to:
  /// **'it was saved by a newer version of BetterBudget. Open it with that version; nothing here was changed.'**
  String get ledgerNewerLedger;

  /// Import window warning: new rows dated on or before the account's opening balance's day would count twice.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row is dated on or before this account’s opening balance ({amount} on {date}), which already counts it.} other{{count} rows are dated on or before this account’s opening balance ({amount} on {date}), which already counts them.}}'**
  String importBeforeOpening(int count, Object amount, Object date);

  /// Import window choice (the default): move the opening balance before the file's rows, at the amount that keeps today's balance.
  ///
  /// In en, this message translates to:
  /// **'Move the opening balance to {date} at {amount}'**
  String importMoveOpening(Object date, Object amount);

  /// Import window choice: keep the opening balance where it is.
  ///
  /// In en, this message translates to:
  /// **'Leave it (those rows count twice)'**
  String get importKeepOpening;

  /// Import window warning (#700): the bank's file ends before the day of the account's opening balance and doesn't come to it, so the rows between those days are missing from the file. missing is what those rows come to, signed.
  ///
  /// In en, this message translates to:
  /// **'This file ends on {fileEnd}, before this account’s opening balance ({amount} on {date}). The file ends at {bankEnd}, so rows worth {missing} from between those days aren’t in it.'**
  String importEndsEarly(
    Object fileEnd,
    Object amount,
    Object date,
    Object bankEnd,
    Object missing,
  );

  /// Import window choice under importEndsEarly (the default): the opening balance goes before the file's rows at what the file says the account held then.
  ///
  /// In en, this message translates to:
  /// **'Start the account at {amount} on {date}, as the file says'**
  String importStartAsFile(Object amount, Object date);

  /// Import window choice under importEndsEarly: the opening balance goes before the file's rows at the amount that keeps the balance given for its day; start is that amount, often below zero, which the bank never showed.
  ///
  /// In en, this message translates to:
  /// **'Keep {amount} for {date}: the account would start at {start}'**
  String importKeepStated(Object amount, Object date, Object start);

  /// Line under importEndsEarly's choices: the rows missing come from a file running to the opening balance's day.
  ///
  /// In en, this message translates to:
  /// **'Next, export from your bank through {date} and import that too.'**
  String importExportThrough(Object date);

  /// Line on an account's page after an import started the account where a bank file that ended early starts (#700): the balance given for date, what the rows here come to by then, and last, the day of the newest row from a bank's file.
  ///
  /// In en, this message translates to:
  /// **'You gave {given} for {date}, and the rows here come to {here} by then. Rows after {last} aren’t here yet.'**
  String ledgerStatedApart(Object given, Object date, Object here, Object last);

  /// The same line when no row up to that day came from a bank's file.
  ///
  /// In en, this message translates to:
  /// **'You gave {given} for {date}, and the rows here come to {here} by then. Some rows up to that day aren’t here yet.'**
  String ledgerStatedApartNoBank(Object given, Object date, Object here);

  /// The same line once rows from a bank's file reach the day: nothing is missing, so the balance given may be what's wrong.
  ///
  /// In en, this message translates to:
  /// **'You gave {given} for {date}, but the rows here come to {here} by then, and the bank’s rows reach that day. The balance you gave may be off.'**
  String ledgerStatedApartReached(Object given, Object date, Object here);

  /// Button on that line: the account's page stops saying it.
  ///
  /// In en, this message translates to:
  /// **'Stop showing this'**
  String get ledgerStatedHide;

  /// Toast and undo label after Stop showing this.
  ///
  /// In en, this message translates to:
  /// **'Stopped showing how far this account is from {amount} on {date}'**
  String ledgerStatedHidden(Object amount, Object date);

  /// Part of the import toast, after " · ": the opening balance moved before the file's rows.
  ///
  /// In en, this message translates to:
  /// **'opening balance now {amount} on {date}'**
  String importOpeningMovedToast(Object date, Object amount);

  /// Budget page: column title over what's assigned to each spending category this period (rule 26; owner's word, 2026-09-30, for the unclear "Put in")
  ///
  /// In en, this message translates to:
  /// **'Assigned'**
  String get planAssigned;

  /// Budget page: column title over what each spending category spent this period
  ///
  /// In en, this message translates to:
  /// **'Spent'**
  String get planSpent;

  /// Budget page: the period title when budgeting by pay period and it isn't the current one
  ///
  /// In en, this message translates to:
  /// **'Pay period'**
  String get planPayPeriod;

  /// Budget page, the view dropdown beside the period: by calendar month (the other choices are each pay's name). Short.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get planViewMonth;

  /// Budget page, tooltip on the view dropdown beside the period.
  ///
  /// In en, this message translates to:
  /// **'View by month, or by the periods of one regular income'**
  String get planViewTip;

  /// Budget page: the period shown, beside the arrows. name is a month name, "This month", "This pay period" or "Pay period"; start and end are month.day
  ///
  /// In en, this message translates to:
  /// **'{name} · {start}–{end}'**
  String planPeriodTitle(String name, String start, String end);

  /// Budget page: tooltip on the ‹ arrow
  ///
  /// In en, this message translates to:
  /// **'Previous period'**
  String get planPeriodPrev;

  /// Budget page: tooltip on the › arrow
  ///
  /// In en, this message translates to:
  /// **'Next period'**
  String get planPeriodNext;

  /// Budget page: link beside the period title when another period is showing
  ///
  /// In en, this message translates to:
  /// **'Back to today'**
  String get planBackToToday;

  /// Budget page: tooltip on a category's Assigned amount
  ///
  /// In en, this message translates to:
  /// **'Click to type how much to assign · Tab for the next'**
  String get planAssignTip;

  /// Undo history label for typing a category's Assigned amount (shown in Undone/Redone toasts)
  ///
  /// In en, this message translates to:
  /// **'Assign {amount} to {category}'**
  String planAssignUndo(String amount, String category);

  /// Budget page, Edit under a category's row: a line at the bottom left; usage is e.g. "42 rows · last 09.12 · 1 scheduled"; clicking it opens every row, all time
  ///
  /// In en, this message translates to:
  /// **'{usage} · show them'**
  String planShowAllRows(String usage);

  /// Budget page, gold note after the first amount is assigned in a period that already started (owner's call: offer to start next period)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{amount} was spent in 1 category before anything was assigned. It counts against it this period.} other{{amount} was spent in {count} categories before anything was assigned. It counts against them this period.}}'**
  String planStartOffer(String amount, int count);

  /// Budget page: button on the first-period note; moves what was assigned to the next period, which is where the budget then starts
  ///
  /// In en, this message translates to:
  /// **'Start the budget on {date} instead'**
  String planStartLater(String date);

  /// Budget page: button on the first-period note; closes it
  ///
  /// In en, this message translates to:
  /// **'Keep it as it is'**
  String get planStartKeep;

  /// Undo history label and toast for moving the budget's start to the next period
  ///
  /// In en, this message translates to:
  /// **'Start the budget on {date}'**
  String planStartLaterUndo(String date);

  /// Toast after deleting a category, or changing it to income, that held money in the budget
  ///
  /// In en, this message translates to:
  /// **'{amount} assigned to {category} goes back to Left to assign'**
  String planMoneyBack(String amount, String category);

  /// Account menu on a mortgage or student loan: submenu title; picks the spending category its payments come out of in the budget
  ///
  /// In en, this message translates to:
  /// **'Payments come out of'**
  String get setupLoanPaidFrom;

  /// Account menu, loan's payments submenu: its payments come out of the money not assigned
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get setupLoanNoCategory;

  /// Toast and undo label after picking the category a loan's payments come out of
  ///
  /// In en, this message translates to:
  /// **'{loan} paid from {category}'**
  String setupLoanPaidFromUndo(String loan, String category);

  /// Toast and undo label after taking a loan's category off
  ///
  /// In en, this message translates to:
  /// **'{loan} paid from no category'**
  String setupLoanNoCategoryUndo(String loan);

  /// Settings → Appearance card, heading above the color schemes to pick from.
  ///
  /// In en, this message translates to:
  /// **'Colors'**
  String get appearanceColorsTitle;

  /// Undo-menu label after a color scheme is picked. name is the scheme, e.g. "Stormy morning".
  ///
  /// In en, this message translates to:
  /// **'Colors: {name}'**
  String appearanceColorsUndoLabel(String name);

  /// Settings → Appearance, the first color scheme: the app's own colors (the default). The app's name; keep it as is.
  ///
  /// In en, this message translates to:
  /// **'BetterBudget'**
  String get schemeBetterBudget;

  /// Settings → Appearance, heading over a group of color schemes (Figma's "Monochromatic" combinations).
  ///
  /// In en, this message translates to:
  /// **'Monochromatic'**
  String get schemeGroupMonochromatic;

  /// Settings → Appearance, heading over a group of color schemes (Figma's "Romantic" combinations).
  ///
  /// In en, this message translates to:
  /// **'Romantic'**
  String get schemeGroupRomantic;

  /// Settings → Appearance, heading over a group of color schemes (Figma's "Playful" combinations).
  ///
  /// In en, this message translates to:
  /// **'Playful'**
  String get schemeGroupPlayful;

  /// Settings → Appearance, heading over a group of color schemes (Figma's "Vibrant" combinations).
  ///
  /// In en, this message translates to:
  /// **'Vibrant'**
  String get schemeGroupVibrant;

  /// Settings → Appearance, heading over a group of color schemes (Figma's "Neutral" combinations).
  ///
  /// In en, this message translates to:
  /// **'Neutral'**
  String get schemeGroupNeutral;

  /// Settings → Appearance, heading over a group of color schemes (Figma's "Tranquil" combinations).
  ///
  /// In en, this message translates to:
  /// **'Tranquil'**
  String get schemeGroupTranquil;

  /// Settings → Appearance, heading over a group of color schemes (Figma's "Seasonal" combinations).
  ///
  /// In en, this message translates to:
  /// **'Seasonal'**
  String get schemeGroupSeasonal;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 1, "Stormy morning"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Stormy morning'**
  String get schemeStormyMorning;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 2, "Mossy hollow"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Mossy hollow'**
  String get schemeMossyHollow;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 3, "Blue eclipse"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Blue eclipse'**
  String get schemeBlueEclipse;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 4, "Lush forest"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Lush forest'**
  String get schemeLushForest;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 5, "Green juice"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Green juice'**
  String get schemeGreenJuice;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 6, "Chili spice"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Chili spice'**
  String get schemeChiliSpice;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 7, "Chocolate truffle"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Chocolate truffle'**
  String get schemeChocolateTruffle;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 8, "Ink wash"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Ink wash'**
  String get schemeInkWash;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 9, "Golden taupe"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Golden taupe'**
  String get schemeGoldenTaupe;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 10, "Wisteria bloom"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Wisteria bloom'**
  String get schemeWisteriaBloom;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 11, "Burnt sienna"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Burnt sienna'**
  String get schemeBurntSienna;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 12, "Blooming romance"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Blooming romance'**
  String get schemeBloomingRomance;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 13, "Desert dusk"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Desert dusk'**
  String get schemeDesertDusk;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 14, "Lavender fields"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Lavender fields'**
  String get schemeLavenderFields;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 15, "Hydrangea"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Hydrangea'**
  String get schemeHydrangea;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 16, "Cactus flower"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Cactus flower'**
  String get schemeCactusFlower;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 17, "Wildflowers"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Wildflowers'**
  String get schemeWildflowers;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 18, "Country garden"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Country garden'**
  String get schemeCountryGarden;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 19, "Lotus garden"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Lotus garden'**
  String get schemeLotusGarden;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 20, "Iris garden"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Iris garden'**
  String get schemeIrisGarden;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 21, "Fresh peach"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Fresh peach'**
  String get schemeFreshPeach;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 22, "Golden hour"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Golden hour'**
  String get schemeGoldenHour;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 23, "Spiced chai"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Spiced chai'**
  String get schemeSpicedChai;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 24, "Cherry blossom"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Cherry blossom'**
  String get schemeCherryBlossom;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 25, "Evening rose"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Evening rose'**
  String get schemeEveningRose;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 26, "Pastel garden"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Pastel garden'**
  String get schemePastelGarden;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 27, "Tuscan sunset"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Tuscan sunset'**
  String get schemeTuscanSunset;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 28, "Zesty lemon"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Zesty lemon'**
  String get schemeZestyLemon;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 29, "California beaches"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'California beaches'**
  String get schemeCaliforniaBeaches;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 30, "Freshly squeezed"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Freshly squeezed'**
  String get schemeFreshlySqueezed;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 31, "Pistachio dream"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Pistachio dream'**
  String get schemePistachioDream;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 32, "Mango popsicle"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Mango popsicle'**
  String get schemeMangoPopsicle;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 33, "Guava"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Guava'**
  String get schemeGuava;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 34, "Glowing horizon"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Glowing horizon'**
  String get schemeGlowingHorizon;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 35, "Sunny day"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Sunny day'**
  String get schemeSunnyDay;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 36, "Retro sunset"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Retro sunset'**
  String get schemeRetroSunset;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 37, "Bubblegum pop"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Bubblegum pop'**
  String get schemeBubblegumPop;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 38, "Cotton candy skies"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Cotton candy skies'**
  String get schemeCottonCandySkies;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 39, "Electric kiwi"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Electric kiwi'**
  String get schemeElectricKiwi;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 40, "Watermelon splash"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Watermelon splash'**
  String get schemeWatermelonSplash;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 41, "Alchemical reaction"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Alchemical reaction'**
  String get schemeAlchemicalReaction;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 42, "Electropop"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Electropop'**
  String get schemeElectropop;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 43, "Cool revival"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Cool revival'**
  String get schemeCoolRevival;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 44, "Neon jungle"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Neon jungle'**
  String get schemeNeonJungle;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 45, "Sharp edge"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Sharp edge'**
  String get schemeSharpEdge;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 46, "Electric fusion"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Electric fusion'**
  String get schemeElectricFusion;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 47, "Fireworks"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Fireworks'**
  String get schemeFireworks;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 48, "Space berries"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Space berries'**
  String get schemeSpaceBerries;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 49, "Pop art"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Pop art'**
  String get schemePopArt;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 50, "Urban graffiti"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Urban graffiti'**
  String get schemeUrbanGraffiti;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 51, "Neon noir"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Neon noir'**
  String get schemeNeonNoir;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 52, "Tropical punch"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Tropical punch'**
  String get schemeTropicalPunch;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 53, "Cobalt sky"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Cobalt sky'**
  String get schemeCobaltSky;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 54, "Technicolor dream"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Technicolor dream'**
  String get schemeTechnicolorDream;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 55, "Jewel box"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Jewel box'**
  String get schemeJewelBox;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 56, "Salt and pepper"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Salt and pepper'**
  String get schemeSaltAndPepper;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 57, "Quite clear"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Quite clear'**
  String get schemeQuiteClear;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 58, "Gothic noir"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Gothic noir'**
  String get schemeGothicNoir;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 59, "Yacht club"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Yacht club'**
  String get schemeYachtClub;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 60, "Quiet luxury"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Quiet luxury'**
  String get schemeQuietLuxury;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 61, "Night sands"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Night sands'**
  String get schemeNightSands;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 62, "Harbor haze"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Harbor haze'**
  String get schemeHarborHaze;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 63, "Old photograph"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Old photograph'**
  String get schemeOldPhotograph;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 64, "Cappuccino"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Cappuccino'**
  String get schemeCappuccino;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 65, "Breakfast tea"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Breakfast tea'**
  String get schemeBreakfastTea;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 66, "Cozy campfire"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Cozy campfire'**
  String get schemeCozyCampfire;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 67, "Stone path"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Stone path'**
  String get schemeStonePath;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 68, "Desert mirage"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Desert mirage'**
  String get schemeDesertMirage;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 69, "Honeycomb"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Honeycomb'**
  String get schemeHoneycomb;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 70, "Urban loft"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Urban loft'**
  String get schemeUrbanLoft;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 71, "Spiced mocha"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Spiced mocha'**
  String get schemeSpicedMocha;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 72, "Charming seaside"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Charming seaside'**
  String get schemeCharmingSeaside;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 73, "Calm blue"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Calm blue'**
  String get schemeCalmBlue;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 74, "Beachfront views"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Beachfront views'**
  String get schemeBeachfrontViews;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 75, "Under the moonlight"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Under the moonlight'**
  String get schemeUnderTheMoonlight;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 76, "Lavender lullaby"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Lavender lullaby'**
  String get schemeLavenderLullaby;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 77, "Minty fresh"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Minty fresh'**
  String get schemeMintyFresh;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 78, "Retro calm"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Retro calm'**
  String get schemeRetroCalm;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 79, "Siltstone"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Siltstone'**
  String get schemeSiltstone;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 80, "Emerald odyssey"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Emerald odyssey'**
  String get schemeEmeraldOdyssey;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 81, "Ocean tide"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Ocean tide'**
  String get schemeOceanTide;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 82, "Peach skyline"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Peach skyline'**
  String get schemePeachSkyline;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 83, "Mountain mist"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Mountain mist'**
  String get schemeMountainMist;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 84, "Morning dew"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Morning dew'**
  String get schemeMorningDew;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 85, "Frozen lake"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Frozen lake'**
  String get schemeFrozenLake;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 86, "Olive grove"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Olive grove'**
  String get schemeOliveGrove;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 87, "Coastal morning"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Coastal morning'**
  String get schemeCoastalMorning;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 88, "Eucalyptus grove"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Eucalyptus grove'**
  String get schemeEucalyptusGrove;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 89, "Soft spring"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Soft spring'**
  String get schemeSoftSpring;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 90, "Autumn leaves"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Autumn leaves'**
  String get schemeAutumnLeaves;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 91, "Winter chill"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Winter chill'**
  String get schemeWinterChill;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 92, "Spring energy"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Spring energy'**
  String get schemeSpringEnergy;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 93, "Pumpkin spice season"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Pumpkin spice season'**
  String get schemePumpkinSpiceSeason;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 94, "Island oasis"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Island oasis'**
  String get schemeIslandOasis;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 95, "Autumn orchard"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Autumn orchard'**
  String get schemeAutumnOrchard;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 96, "Tropical rainforest"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Tropical rainforest'**
  String get schemeTropicalRainforest;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 97, "Wildflower meadow"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Wildflower meadow'**
  String get schemeWildflowerMeadow;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 98, "Harvest moon"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Harvest moon'**
  String get schemeHarvestMoon;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 99, "Winter berry"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Winter berry'**
  String get schemeWinterBerry;

  /// Settings → Appearance, the name of a color scheme (Figma's combination 100, "Summer breeze"); under its four colors.
  ///
  /// In en, this message translates to:
  /// **'Summer breeze'**
  String get schemeSummerBreeze;

  /// Settings → Appearance, button beside the color scheme showing: unfolds every scheme to pick from. count is how many (101).
  ///
  /// In en, this message translates to:
  /// **'See all {count} colors'**
  String appearanceColorsShowAll(int count);

  /// Settings → Appearance, the same button once the schemes are showing: folds them away.
  ///
  /// In en, this message translates to:
  /// **'Hide the colors'**
  String get appearanceColorsHide;

  /// Budget page, a category's plan (Due on a date): how often the bill comes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Every month} other{Every {count} months}}'**
  String planRepeatMonths(int count);

  /// Budget page, a category's plan (Due on a date): how often the bill comes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Every year} other{Every {count} years}}'**
  String planRepeatYears(int count);

  /// Budget page: note under a category's name when its Assigned differs from its plan; plan is e.g. “₮1,000,000 a month” (#467)
  ///
  /// In en, this message translates to:
  /// **'Planned {plan}'**
  String planPlannedLine(String plan);

  /// Budget page by pay period: under a monthly category's name, the part of a month's plan this pay period asks for, all of that month's rest (#468). month is a month name (monthNames).
  ///
  /// In en, this message translates to:
  /// **'{amount} of {month}’s this pay period'**
  String planMonthShare(String amount, String month);

  /// Budget page by pay period: under a monthly category's name, this pay period's days' share of a month's plan (#468). month is a month name (monthNames); Mongolian puts it in the genitive.
  ///
  /// In en, this message translates to:
  /// **'about {amount} of {month}’s this pay period'**
  String planAboutMonthShare(String amount, String month);

  /// Popup once, at the first launch that keeps a month's Assigned by paycheck (#468): what the app did to amounts already there. month is a month name (monthNames).
  ///
  /// In en, this message translates to:
  /// **'Your Assigned from {month} on is now kept by paycheck, so each paycheck shows its own part. Month totals didn’t change. A copy of your ledger from before is in Backups.'**
  String planSplitOnce(String month);

  /// Budget page by pay period, the tooltip on a monthly category's Left (a line of its own, before the Move money tip) when this paycheck spent past its part and the month still has money (#468); Left is then plain ink, not red. month is a month name (monthNames).
  ///
  /// In en, this message translates to:
  /// **'{amount} past this pay period’s part, which {month}’s money still covers'**
  String planSpentAhead(String amount, String month);

  /// Phone, after Save, budget by pay period: a monthly category spent past this paycheck's part while its month still has money (#468); not coral. month is a month name.
  ///
  /// In en, this message translates to:
  /// **'{category} · {over} past this pay period’s part, which {month}’s money still covers'**
  String phoneSavedAhead(String category, String over, String month);

  /// Phone's amount screen, budget by pay period: the same as phoneSavedAhead, without the name (#468).
  ///
  /// In en, this message translates to:
  /// **'{over} past this pay period’s part, which {month}’s money still covers'**
  String phoneAheadNow(String over, String month);

  /// Settings and setup, Budget by: the month choice (#474).
  ///
  /// In en, this message translates to:
  /// **'By month'**
  String get planByMonth;

  /// Settings and setup, Budget by: with one regular income, its paychecks (#474).
  ///
  /// In en, this message translates to:
  /// **'By paycheck'**
  String get planByPaycheck;

  /// Settings and setup, Budget by: with more than one regular income, one of them by name (#474).
  ///
  /// In en, this message translates to:
  /// **'By {name}’s paychecks'**
  String planByPaychecksOf(String name);

  /// Settings: the card holding Budget by month or by paycheck (#474).
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get settingsBudgetTitle;

  /// Setup's pay step, once a pay is set up (#474).
  ///
  /// In en, this message translates to:
  /// **'Do you budget by month or by paycheck?'**
  String get setupBudgetByQ;

  /// Settings and setup, under Budget by: what choosing a paycheck changes (#474).
  ///
  /// In en, this message translates to:
  /// **'By paycheck, the Budget page shows one paycheck at a time, and each month’s money is shared out over the paychecks it pays for.'**
  String get budgetByHint;

  /// Budget page by month: the period beside the arrows, e.g. "November 2026" (owner, 2026-11-16). month is a month name (monthNames).
  ///
  /// In en, this message translates to:
  /// **'{month} {year}'**
  String planMonthYear(String month, String year);

  /// Budget page: note under a category's name, what its plan puts in each month
  ///
  /// In en, this message translates to:
  /// **'{amount} a month'**
  String planEachMonth(String amount);

  /// Budget page: a category plan's sentence in a month before the plan starts (#804): its amount each month and the day it starts. It asks nothing yet.
  ///
  /// In en, this message translates to:
  /// **'{amount} a month from {date}'**
  String planEachMonthFrom(String amount, String date);

  /// Budget page: a category plan's sentence in a pay period before the plan starts (#804): its amount each pay period and the day it starts. It asks nothing yet.
  ///
  /// In en, this message translates to:
  /// **'{amount} each pay period from {date}'**
  String planEachPayFrom(String amount, String date);

  /// Budget page: note under a category's name, what its plan puts in each pay period
  ///
  /// In en, this message translates to:
  /// **'{amount} each pay period'**
  String planEachPay(String amount);

  /// Budget page: note under a category's name, a dated plan's part in the last month before its date (the rest of it)
  ///
  /// In en, this message translates to:
  /// **'{amount} this month'**
  String planThisMonth(String amount);

  /// Budget page: note under a category's name, a dated plan's part in the last pay period before its date
  ///
  /// In en, this message translates to:
  /// **'{amount} this pay period'**
  String planThisPay(String amount);

  /// Budget page, a category's plan (On a date): gold line in Edit when the Paid from account has been archived
  ///
  /// In en, this message translates to:
  /// **'{account} is archived, so this payment isn’t in any forecast'**
  String planPaidFromArchived(String account);

  /// Budget page: note under a category's name, a set amount per one of several pays' periods, named by the pay
  ///
  /// In en, this message translates to:
  /// **'{amount} each pay period · {name}'**
  String planEachPayOf(String amount, String name);

  /// Budget page: note under a category's name, viewing by month a set amount that is per pay period: its share of this month, by days
  ///
  /// In en, this message translates to:
  /// **'about {amount} this month'**
  String planAboutThisMonth(String amount);

  /// Budget page: note under a category's name, viewing by a pay's periods a set amount that is per month (or per another pay): its share of this period, by days
  ///
  /// In en, this message translates to:
  /// **'about {amount} this pay period'**
  String planAboutThisPay(String amount);

  /// Budget page: note under a category's name, seen by another period than its own, when the period before was never filled and the rest of it is in view: what that period still needs, with its dates (like 10.23–11.24)
  ///
  /// In en, this message translates to:
  /// **'{amount} still to assign for {start}–{end}'**
  String planStillFor(String amount, String start, String end);

  /// Budget page: note under a category's name, after planStillFor: the share, by days, toward the category's next own period
  ///
  /// In en, this message translates to:
  /// **'plus about {amount} toward the next'**
  String planPlusNext(String amount);

  /// Budget page: part of the note under a category's name, after the amount and a dot
  ///
  /// In en, this message translates to:
  /// **'what’s left goes back to Left to assign'**
  String get planNoCarry;

  /// Budget page: part of the note under a category's name; what the period before left unspent, returned to the money not assigned
  ///
  /// In en, this message translates to:
  /// **'{amount} left last month went back to Left to assign'**
  String planWentBack(String amount);

  /// Budget page: note under a category's name, a repeating bill and its next due date
  ///
  /// In en, this message translates to:
  /// **'{amount} due {date}'**
  String planDue(String amount, String date);

  /// Budget page: note under a category's name, a one-time amount whose date has passed
  ///
  /// In en, this message translates to:
  /// **'{amount} was due {date}'**
  String planWasDue(String amount, String date);

  /// Budget page: note under a category's name, a one-time amount and its date
  ///
  /// In en, this message translates to:
  /// **'{amount} by {date}'**
  String planBy(String amount, String date);

  /// Budget page: end of the note under a bill's category name, once this period's bill was paid ('₮80,000 due 11.15 · paid 10.15')
  ///
  /// In en, this message translates to:
  /// **'paid {date}'**
  String planPaidOn(String date);

  /// Budget page: the row under the spending categories that adds up this period's Assigned and Spent
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get planTotal;

  /// Budget page: end of the note under a category's name, when a dated plan has this period's part in
  ///
  /// In en, this message translates to:
  /// **'on track'**
  String get planOnTrack;

  /// Budget page: end of the note under a category's name, in gold: what should already have been assigned by now and wasn't
  ///
  /// In en, this message translates to:
  /// **'{amount} short'**
  String planShort(String amount);

  /// Budget page: a warning after a category's name, a few words that fit in about 120 points and must not be cut: the account it's paid from was archived or deleted. The whole sentence, planPaidFromGone, shows when it's pointed at; a click opens Edit (#483).
  ///
  /// In en, this message translates to:
  /// **'Its account is archived'**
  String get planPaidFromGoneShort;

  /// Budget page: a warning after a category's name, a few words that must not be cut: rows in another currency aren't counted here. {amount} is their sum with its symbol, like $120. The whole sentence, planOtherRows, shows when it's pointed at; a click shows the rows (#483).
  ///
  /// In en, this message translates to:
  /// **'{amount} not counted'**
  String planOtherRowsShort(String amount);

  /// Budget page: tooltip on the note under a category's name; clicking it opens Edit with the cursor in the plan's amount
  ///
  /// In en, this message translates to:
  /// **'Click to change the plan'**
  String get planEditTip;

  /// Budget page, the key card, first row's label when the ledger has bank accounts but no cash account. Matches the sidebar group.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get planKeyBank;

  /// Budget page, the key card, first row's label when the ledger has cash but no bank account. Matches the sidebar group.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get planKeyCash;

  /// Budget page, the key card, first row's label: what is in the cash and bank accounts, one figure per currency. Deliberately the same words as the sidebar group ledgerGroupCashBank, so the figure can be checked against it. Short.
  ///
  /// In en, this message translates to:
  /// **'Cash & bank'**
  String get planKeyCashBank;

  /// Budget page, the top card's sum (#461): Income + From October − Assigned − Saved − Overspent = Not assigned. The name over what the overspent categories are over by, together, with money out that has no category yet.
  ///
  /// In en, this message translates to:
  /// **'Overspent'**
  String get planKeyOverspent;

  /// Budget page, the top card's sum (#461): Income + From October − Assigned − Saved − Overspent = Not assigned. The name over what the month before left to give out. {month} is that month's name, like October.
  ///
  /// In en, this message translates to:
  /// **'From {month}'**
  String planSumFromMonth(String month);

  /// Budget page, the top card's sum, in the period the budget began in: what the person typed in Settings as the money they had then, counted as income that day (owner, 2026-11-17, #461). After it, it is part of From October.
  ///
  /// In en, this message translates to:
  /// **'Had before the budget'**
  String get planSumHadBefore;

  /// Budget page, the top card's sum: money changed into this currency from another (after a +) or out of it into another (after a −) in the period (owner, 2026-11-17, #461).
  ///
  /// In en, this message translates to:
  /// **'Exchanged'**
  String get planSumExchanged;

  /// Settings' Budget card: the label of a box for the money the household already had when the budget began, in cash and the bank (#461). The owner's own words.
  ///
  /// In en, this message translates to:
  /// **'Had before the budget'**
  String get settingsHadBefore;

  /// Settings' Budget card, under Had before the budget, once the budget has begun. {date} is the day it began, like 10.01.
  ///
  /// In en, this message translates to:
  /// **'The budget uses the income that comes in from {date} on, and the money you had that day, typed here.'**
  String settingsHadBeforeHintOn(String date);

  /// Settings' Budget card, under Had before the budget, before any money is assigned.
  ///
  /// In en, this message translates to:
  /// **'The budget uses the income that comes in from the day you first assign money, and the money you had that day, typed here.'**
  String get settingsHadBeforeHintOff;

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that came in was counted twice. Amounts with their currency, like ₮400,000.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget counted {twice} twice. You have {left} left to assign, not {was}.'**
  String budgetFixedIn(String twice, String left, String was);

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that came in was counted twice. Amounts with their currency, like ₮400,000. More is assigned than there is: {over} is by how much, as in planFundOverAssigned.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget counted {twice} twice. Your budget is over-allocated by {over}.'**
  String budgetFixedInOver(String twice, String over);

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that went out was taken off twice. Amounts with their currency, like ₮400,000.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget took off {twice} twice. You have {left} left to assign, not {was}.'**
  String budgetFixedOut(String twice, String left, String was);

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that went out was taken off twice. Amounts with their currency, like ₮400,000. More is assigned than there is: {over} is by how much, as in planFundOverAssigned.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget took off {twice} twice. Your budget is over-allocated by {over}.'**
  String budgetFixedOutOver(String twice, String over);

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that came in was counted twice. Amounts with their currency, like ₮400,000. The ledger has several budgets; {budget} is this one’s name.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget counted {twice} twice in {budget}. You have {left} left to assign there, not {was}.'**
  String budgetFixedInOf(String budget, String twice, String left, String was);

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that came in was counted twice. Amounts with their currency, like ₮400,000. More is assigned than there is: {over} is by how much, as in planFundOverAssigned. The ledger has several budgets; {budget} is this one’s name.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget counted {twice} twice in {budget}. That budget is over-allocated by {over}.'**
  String budgetFixedInOverOf(String budget, String twice, String over);

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that went out was taken off twice. Amounts with their currency, like ₮400,000. The ledger has several budgets; {budget} is this one’s name.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget took off {twice} twice in {budget}. You have {left} left to assign there, not {was}.'**
  String budgetFixedOutOf(String budget, String twice, String left, String was);

  /// Popup once, after the app corrects a budget that counted the same money twice (#881). Money that went out was taken off twice. Amounts with their currency, like ₮400,000. More is assigned than there is: {over} is by how much, as in planFundOverAssigned. The ledger has several budgets; {budget} is this one’s name.
  ///
  /// In en, this message translates to:
  /// **'A mistake in BetterBudget took off {twice} twice in {budget}. That budget is over-allocated by {over}.'**
  String budgetFixedOutOverOf(String budget, String twice, String over);

  /// Toast after the amount had before the budget is typed in Settings. {amount} with its currency, like ₮2,000,000.
  ///
  /// In en, this message translates to:
  /// **'Had before the budget: {amount}'**
  String settingsHadBeforeSet(String amount);

  /// Toast after the amount had before the budget is emptied in Settings: it no longer counts.
  ///
  /// In en, this message translates to:
  /// **'Had before the budget no longer used'**
  String get settingsHadBeforeCleared;

  /// Budget page, the top card's sum (#461): Income + From October − Assigned − Saved − Overspent = Not assigned. As planSumFromMonth, when the Budget page is by pay period.
  ///
  /// In en, this message translates to:
  /// **'From the pay period before'**
  String get planSumFromPay;

  /// Budget page, a line under the top card's sum (owner, 2026-11-26, #668): what went out in the period shown, every category's Spent (Saved's too) and money out with no category yet. Clicking it shows the period's rows. {month} is the month's name, like November; {spent} and {loose} are amounts. {loose} is the part of {spent} still in Not categorized.
  ///
  /// In en, this message translates to:
  /// **'Spent in {month}: {spent}, {loose} of it not yet in a category'**
  String planSpentMonthLoose(String month, String spent, String loose);

  /// Budget page, a line under the top card's sum (owner, 2026-11-26, #668): what went out in the period shown, every category's Spent (Saved's too) and money out with no category yet. Clicking it shows the period's rows. As planSpentMonthLoose, when the Budget page is by pay period and the one shown is today's.
  ///
  /// In en, this message translates to:
  /// **'Spent this pay period: {spent}, {loose} of it not yet in a category'**
  String planSpentThisPayLoose(String spent, String loose);

  /// Budget page, a line under the top card's sum (owner, 2026-11-26, #668): what went out in the period shown, every category's Spent (Saved's too) and money out with no category yet. Clicking it shows the period's rows. As planSpentThisPayLoose, for a pay period that isn't today's.
  ///
  /// In en, this message translates to:
  /// **'Spent in that pay period: {spent}, {loose} of it not yet in a category'**
  String planSpentPayLoose(String spent, String loose);

  /// Budget page, a line under the top card's sum (owner, 2026-11-26, #668): what went out in the period shown, every category's Spent (Saved's too) and money out with no category yet. Clicking it shows the period's rows. As planSpentMonthLoose, with no money out left without a category.
  ///
  /// In en, this message translates to:
  /// **'Spent in {month}: {spent}'**
  String planSpentMonth(String month, String spent);

  /// Budget page, a line under the top card's sum (owner, 2026-11-26, #668): what went out in the period shown, every category's Spent (Saved's too) and money out with no category yet. Clicking it shows the period's rows. As planSpentThisPayLoose, with no money out left without a category.
  ///
  /// In en, this message translates to:
  /// **'Spent this pay period: {spent}'**
  String planSpentThisPay(String spent);

  /// Budget page, a line under the top card's sum (owner, 2026-11-26, #668): what went out in the period shown, every category's Spent (Saved's too) and money out with no category yet. Clicking it shows the period's rows. As planSpentPayLoose, with no money out left without a category.
  ///
  /// In en, this message translates to:
  /// **'Spent in that pay period: {spent}'**
  String planSpentPay(String spent);

  /// Budget page, the top card's sum (#461): Income + From October − Assigned − Saved − Overspent = Not assigned. The name over what the month before was short by: more was given out or spent than came in, and it has to be made up. {month} is that month's name.
  ///
  /// In en, this message translates to:
  /// **'Short from {month}'**
  String planSumShortFromMonth(String month);

  /// Budget page, the top card's sum (#461): Income + From October − Assigned − Saved − Overspent = Not assigned. As planSumShortFromMonth, when the Budget page is by pay period.
  ///
  /// In en, this message translates to:
  /// **'Short from the pay period before'**
  String get planSumShortFromPay;

  /// Phone's Budget, a term of the sum: paid this period on what a credit card or loan with no category already owed when the budget began
  ///
  /// In en, this message translates to:
  /// **'Old card and loan debt paid'**
  String get planSumOldDebt;

  /// Phone's Budget, a term of the sum: this month's money already given to categories in later months
  ///
  /// In en, this message translates to:
  /// **'Assigned to later months'**
  String get planSumLaterMonth;

  /// The same, when the budget runs by pay period
  ///
  /// In en, this message translates to:
  /// **'Assigned to later pay periods'**
  String get planSumLaterPay;

  /// Budget page, the key card, the result row's label under the rule: what's free to assign (You have less Assigned). Short.
  ///
  /// In en, this message translates to:
  /// **'Left to assign'**
  String get planKeyNotAssigned;

  /// Budget page's top card, only while nothing has been assigned yet: why a row reads Assigned ₮0 · Spent ₮276,650 · Left ₮0.
  ///
  /// In en, this message translates to:
  /// **'Spending counts against a category once you assign money to it.'**
  String get planKeyNotBegun;

  /// Clause of the popup (or the whole popup) after an amount is assigned in a period before the budget began: the budget's first day moves back to that period.
  ///
  /// In en, this message translates to:
  /// **'the budget now begins {date}, so spending from then on counts against its categories'**
  String planBeganMovedBack(String date);

  /// Popup after an amount is typed in Assigned, shown only when it also moved the day the budget began.
  ///
  /// In en, this message translates to:
  /// **'Assigned {amount} to {category}'**
  String planAssignedTo(String amount, String category);

  /// Budget page's top card, when the period on screen holds the day the budget began: Spent shows the period's spending, Left only what came after that day.
  ///
  /// In en, this message translates to:
  /// **'Income and spending before {date}, when the budget began, aren’t counted.'**
  String planKeyBeganInside(String date);

  /// Move box's list, when there's nothing to move from: every other category in the currency is at zero or overspent, and Not assigned is zero.
  ///
  /// In en, this message translates to:
  /// **'No other category in this currency has money to move, and none is unassigned.'**
  String get planMoveNothingFrom;

  /// Budget page, the top card's result, coral, in place of Not assigned when the only cause is more given out (Assigned and Saved) than there is (#470). The figure beside it is how much too much, never a minus. Short.
  ///
  /// In en, this message translates to:
  /// **'Assigned too much'**
  String get planKeyOver;

  /// Budget page, the top card's result, coral, in place of Not assigned when the cause is spending, overspent categories or money out with no category or both, past what was left to assign (#470). The words people say for it (owner, 2026-11-16, of "Overspent, not covered": "I don't understand the title of the card"). The figure is the part of that spending with no money behind it, never a minus. Short.
  ///
  /// In en, this message translates to:
  /// **'Over budget'**
  String get planKeyOverSpent;

  /// Budget page, the top card's result, coral, in place of Not assigned, by month, when the only cause is what the month before left short, more than this month's income so far (#470). {month} is a month's name, as in Short from {month}. Short.
  ///
  /// In en, this message translates to:
  /// **'Still short from {month}'**
  String planKeyOverCarriedMonth(String month);

  /// Like planKeyOverCarriedMonth, by paycheck (#470). Short.
  ///
  /// In en, this message translates to:
  /// **'Still short from the pay period before'**
  String get planKeyOverCarriedPay;

  /// Budget page, the top card's result, coral, in place of Not assigned when two or more things made it short (#470). Under the figure, a line gives each part by its box's name, joined with ' · ': planKeyOverCarriedMonthPart or planKeyOverCarriedPayPart, planKeyOverAssignedPart, planKeyOverSpentPart, planKeyOverLoosePart.
  ///
  /// In en, this message translates to:
  /// **'Over-allocated'**
  String get planKeyOverMixed;

  /// Budget page, a part of the small line under the top card's result when it is Short (planKeyOverMixed): what was given out past what there is, like '₮300,000 assigned too much'.
  ///
  /// In en, this message translates to:
  /// **'{amount} assigned too much'**
  String planKeyOverAssignedPart(String amount);

  /// Budget page, a part of the line under Short (planKeyOverMixed): what overspent categories took past what was left to assign, like '₮800,000 overspent'.
  ///
  /// In en, this message translates to:
  /// **'{amount} overspent'**
  String planKeyOverSpentPart(String amount);

  /// Budget page, a part of the line under Short (planKeyOverMixed): money changed into another currency past what was left to give out, like '₮1,000,000 exchanged' (#461). Shown even when it is the only cause.
  ///
  /// In en, this message translates to:
  /// **'{amount} exchanged'**
  String planKeyOverExchangedPart(String amount);

  /// Budget page, a part of the line under Short (planKeyOverMixed): money out with no category, past what was left to assign, like '₮50,000 not categorized'.
  ///
  /// In en, this message translates to:
  /// **'{amount} not categorized'**
  String planKeyOverLoosePart(String amount);

  /// Budget page, a part of the line under Short (planKeyOverMixed), by month: what the month before left short that this month's income doesn't make up, like '₮200,000 short from October'.
  ///
  /// In en, this message translates to:
  /// **'{amount} short from {month}'**
  String planKeyOverCarriedMonthPart(String amount, String month);

  /// Like planKeyOverCarriedMonthPart, by paycheck.
  ///
  /// In en, this message translates to:
  /// **'{amount} short from the pay period before'**
  String planKeyOverCarriedPayPart(String amount);

  /// Budget page: the blue button beside Add category. Gives each category its plan's amount, and stops when the money runs out.
  ///
  /// In en, this message translates to:
  /// **'Fill categories'**
  String get planFill;

  /// Popup after Fill categories, when they are in more than one currency
  ///
  /// In en, this message translates to:
  /// **'Filled {count} categories'**
  String planFilledCount(int count);

  /// Budget page: the button beside Add category while the budget is over-allocated, and the title of the window it opens, where money assigned to categories is taken back
  ///
  /// In en, this message translates to:
  /// **'Fix over-allocation'**
  String get planReduce;

  /// The window's title when two currencies are over-allocated at once; {symbol} like $
  ///
  /// In en, this message translates to:
  /// **'Fix {symbol} over-allocation'**
  String planReduceIn(String symbol);

  /// Fix over-allocation window: the one line under its title
  ///
  /// In en, this message translates to:
  /// **'Choose which categories get less money.'**
  String get planFixHint;

  /// Fix over-allocation window: how short the budget still is with the amounts typed so far
  ///
  /// In en, this message translates to:
  /// **'Still over-allocated by {amount}'**
  String planTakeShort(String amount);

  /// Fix over-allocation window: the amounts typed cover all of it, exactly
  ///
  /// In en, this message translates to:
  /// **'No longer over-allocated'**
  String get planTakeEven;

  /// Fix over-allocation window: the amounts typed are more than it was short, so this much is left to assign
  ///
  /// In en, this message translates to:
  /// **'Left to assign: {amount}'**
  String planTakeSpare(String amount);

  /// Fix over-allocation window: what a category has left. A click fills in how much to take.
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String planTakeLeft(String amount);

  /// Tooltip on a category's amount left in the Fix over-allocation window
  ///
  /// In en, this message translates to:
  /// **'Reduce this category by what’s needed'**
  String get planTakeFill;

  /// Fix over-allocation window, coral, under a category's name: more is typed than it has left
  ///
  /// In en, this message translates to:
  /// **'{amount} more than it has left'**
  String planTakePast(String amount);

  /// Fix over-allocation window: the button that does it
  ///
  /// In en, this message translates to:
  /// **'Reduce by {amount}'**
  String planTakeConfirm(String amount);

  /// Toast and undo history label after Fix over-allocation
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Reduced 1 category by {amount}} other{Reduced {count} categories by {amount}}}'**
  String planTook(int count, String amount);

  /// Sidebar: tooltip on the count beside Ledger; a click lists them
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction has no category} other{{count} transactions have no category}}'**
  String ledgerWaitingTip(int count);

  /// Toast and undo history label after Assign what's planned
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Assigned {amount} to 1 category} other{Assigned {amount} to {count} categories}}'**
  String planFilled(int count, String amount);

  /// Undo history label for saving a category's plan (shown in Undone/Redone toasts)
  ///
  /// In en, this message translates to:
  /// **'Plan for {category}'**
  String planSetUndo(String category);

  /// Toast and undo history label for removing a category's plan
  ///
  /// In en, this message translates to:
  /// **'Remove the plan for {category}'**
  String planRemoveUndo(String category);

  /// Budget page: note under a category's name, for a set amount per pay period; what the period before left unspent, returned to the money not assigned
  ///
  /// In en, this message translates to:
  /// **'{amount} left last pay period went back to Left to assign'**
  String planWentBackPay(String amount);

  /// Budget page: note under a category's name, seen by another period than its own (a per-pay amount by the month, or a monthly one by a pay): what went back at its last period end in the span, on that day
  ///
  /// In en, this message translates to:
  /// **'{amount} went back to Left to assign on {date}'**
  String planWentBackOn(String amount, String date);

  /// Budget page: gold line in a category's plan before saving, and part of the toast after, when changing or removing a plan that didn't carry over brings back what earlier periods returned
  ///
  /// In en, this message translates to:
  /// **'{amount} that went back returns to {category}, so what’s left to assign goes down by that much'**
  String planReturns(String amount, String category);

  /// Budget page, a category's currency and accounts: label over the choice of ₮ or $
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get planMoneyCurrency;

  /// Undo history label for changing which accounts a category uses (shown in Undone/Redone toasts)
  ///
  /// In en, this message translates to:
  /// **'Accounts for {category}'**
  String planMoneyUndo(String category);

  /// Toast and undo history label for changing a category's currency
  ///
  /// In en, this message translates to:
  /// **'{category} is now in {symbol}'**
  String planMoneyCurrencyUndo(String category, String symbol);

  /// Budget page, a category's currency and accounts: gold line before Save, and part of the toast after, when the currency is changed on a category that has amounts and a plan
  ///
  /// In en, this message translates to:
  /// **'Changing the currency sends the {amount} assigned to it back to Left to assign and removes its plan'**
  String planMoneyChange(String amount);

  /// The same line, for a category with amounts and no plan
  ///
  /// In en, this message translates to:
  /// **'Changing the currency sends the {amount} assigned to it back to Left to assign'**
  String planMoneyChangeAmount(String amount);

  /// The same line, for a category with a plan and nothing assigned
  ///
  /// In en, this message translates to:
  /// **'Changing the currency removes its plan'**
  String get planMoneyChangePlan;

  /// Category Edit, under Paid from, for a category that keeps money (a bill, savings, one that carries over) paid from a cash or bank account: what of the account is this category's, and what's left in it once every category paid from it has its share (#183). Shown only when that's above zero.
  ///
  /// In en, this message translates to:
  /// **'{held} of what’s in {account} is for {category}. {rest} there is in no category.'**
  String planMoneyRestOne(
    String held,
    String account,
    String category,
    String rest,
  );

  /// Budget page: gold note under a category's name; rows in the other currency are filed under it. It stays until they're fixed; clicking shows them
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{amount} in 1 row isn’t counted here (this category is in {symbol}); it came out of the {other} left to assign} other{{amount} in {count} rows isn’t counted here (this category is in {symbol}); it came out of the {other} left to assign}}'**
  String planOtherRows(int count, String amount, String symbol, String other);

  /// Budget page, a category's menu (⋯ or right-click): opens everything about the category under its row; a double-click on the row does the same
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get planEdit;

  /// The square before a category's name (Budget page row, Edit, New category): a click opens the emoji list (#486)
  ///
  /// In en, this message translates to:
  /// **'Choose an emoji'**
  String get emojiChoose;

  /// Tooltip on a category's emoji, before its name: a click opens the emoji list to pick another or take it off (#486)
  ///
  /// In en, this message translates to:
  /// **'Change the emoji'**
  String get emojiChange;

  /// The emoji list's first group: 48 emoji for what a household spends on (#486)
  ///
  /// In en, this message translates to:
  /// **'For a budget'**
  String get emojiGroupBudget;

  /// A group in the emoji list, and its button's tooltip (#486)
  ///
  /// In en, this message translates to:
  /// **'Faces and feelings'**
  String get emojiGroupSmileys;

  /// A group in the emoji list, and its button's tooltip (#486)
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get emojiGroupPeople;

  /// A group in the emoji list, and its button's tooltip (#486)
  ///
  /// In en, this message translates to:
  /// **'Animals and nature'**
  String get emojiGroupNature;

  /// A group in the emoji list, and its button's tooltip (#486)
  ///
  /// In en, this message translates to:
  /// **'Food and drink'**
  String get emojiGroupFood;

  /// A group in the emoji list, and its button's tooltip (#486)
  ///
  /// In en, this message translates to:
  /// **'Travel and places'**
  String get emojiGroupTravel;

  /// A group in the emoji list, and its button's tooltip: sports, games, holidays (#486)
  ///
  /// In en, this message translates to:
  /// **'Sports and fun'**
  String get emojiGroupActivities;

  /// A group in the emoji list, and its button's tooltip: clothes, phones, money, tools (#486)
  ///
  /// In en, this message translates to:
  /// **'Things'**
  String get emojiGroupObjects;

  /// A group in the emoji list, and its button's tooltip (#486)
  ///
  /// In en, this message translates to:
  /// **'Signs and symbols'**
  String get emojiGroupSymbols;

  /// A group in the emoji list, and its button's tooltip (#486)
  ///
  /// In en, this message translates to:
  /// **'Flags'**
  String get emojiGroupFlags;

  /// The search box at the top of the emoji list; it finds by English and Mongolian words (#486)
  ///
  /// In en, this message translates to:
  /// **'Find an emoji: meat, car, gift…'**
  String get emojiFind;

  /// In the emoji list, when nothing matches what's typed in its search box (#486)
  ///
  /// In en, this message translates to:
  /// **'No emoji found for “{typed}”.'**
  String emojiNoneFound(String typed);

  /// At the foot of the emoji list: takes the category's emoji off its name (#486)
  ///
  /// In en, this message translates to:
  /// **'No emoji'**
  String get emojiNone;

  /// Savings, step 1, under the safety net's figures: the Budget page has assigned more than there is in cash and bank, so the safety net's money may not all be there. The step keeps its check (owner, 2026-10-26)
  ///
  /// In en, this message translates to:
  /// **'Your budget is over-allocated by {amount}.'**
  String planFundOverAssigned(String amount);

  /// Savings, step 1, under “A month of expenses: ₮2,000,000, as you typed it” when the Budget page now holds more than a tenth more for this month. The typed figure stays
  ///
  /// In en, this message translates to:
  /// **'Your budget now holds {amount} a month.'**
  String planMonthOutgrown(String amount);

  /// Savings, step 1, under the month of expenses field after Save or Enter on something that isn't an amount above zero
  ///
  /// In en, this message translates to:
  /// **'Type an amount, like 2,000,000.'**
  String get planMonthWrong;

  /// Savings, step 2, beside a debt's interest rate field after Save or Enter on something that isn't a rate (digits with one decimal point, up to 1000)
  ///
  /// In en, this message translates to:
  /// **'Type a rate, like 2 or 2.5.'**
  String get planRateWrong;

  /// Savings, step 4, the third answer under Paying off the mortgage, beside I have none and I'm paying extra on it: there is a mortgage, and nothing extra is paid on it yet
  ///
  /// In en, this message translates to:
  /// **'Not paying extra yet'**
  String get planNotPayingExtraYet;

  /// Savings steps 1 and 3, and the band under the Budget page's sum: a button that assigns money not assigned yet to the Safety net category; on step 2 of the band, this month's extra to the category that pays a card or loan (Khan card payment). An action, not something done
  ///
  /// In en, this message translates to:
  /// **'Assign {amount} to {category}'**
  String planFundAssign(String amount, String category);

  /// Budget page, Edit under a category's row: whether Savings counts this category in a month of expenses (the amount step 1's safety net covers). No and Yes beside it
  ///
  /// In en, this message translates to:
  /// **'In a month of expenses?'**
  String get planInMonthQ;

  /// Budget page, Edit: note beside In a month of expenses? while Yes is picked
  ///
  /// In en, this message translates to:
  /// **'Savings counts it in the month your safety net covers.'**
  String get planInMonthYesMeans;

  /// Budget page, Edit: note beside In a month of expenses? while No is picked; one example of a category to leave out
  ///
  /// In en, this message translates to:
  /// **'Left out, like a card\'s payment when what\'s bought on the card is in its own categories.'**
  String get planInMonthNoMeans;

  /// Budget page, Edit under a category's row: the first answer to "Is there a due date?"
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get planNo;

  /// Budget page, Edit under a category's row: the second answer to "Is there a due date?"
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get planYes;

  /// Budget page, Edit under a category's row: grey hint inside the empty monthly amount; empty means no plan
  ///
  /// In en, this message translates to:
  /// **'nothing set'**
  String get planNothingSet;

  /// New category window and a category's Edit, As needed and Recurring payment: note beside the amount while it is empty
  ///
  /// In en, this message translates to:
  /// **'It’s okay if the amount varies. You can update the amount later.'**
  String get planAmountVaries;

  /// New category window and a category's Edit, As needed: Yes or No, whether what a month leaves unspent stays in the category
  ///
  /// In en, this message translates to:
  /// **'Rollover?'**
  String get planRollover;

  /// Tooltip on Rollover?, explaining what it is
  ///
  /// In en, this message translates to:
  /// **'Rollover keeps unspent money in the category. Say Groceries has ₮20,000 left when the month ends. Yes: Groceries keeps the ₮20,000. No: the ₮20,000 goes back to Left to assign.'**
  String get planRolloverTip;

  /// Tooltip on Rollover?, for a category saved with an amount per pay period
  ///
  /// In en, this message translates to:
  /// **'Rollover keeps unspent money in the category. Say Groceries has ₮20,000 left when the pay period ends. Yes: Groceries keeps the ₮20,000. No: the ₮20,000 goes back to Left to assign.'**
  String get planRolloverTipPay;

  /// Budget page, Edit under a category's row: beside Paid from with no account chosen, for a set amount spent each period. Without an account the forecast has nowhere to take the money from, so the category changes no chart at all (#404).
  ///
  /// In en, this message translates to:
  /// **'Choose an account and this spending comes out of its forecast a day at a time.'**
  String get planPaidFromNoneSpend;

  /// Budget page, Edit under a category's row: beside Paid from, what a category saved as built up for later means for that account's forecast
  ///
  /// In en, this message translates to:
  /// **'It sits in {account} until a payment or a row spends it, so the forecast leaves it there.'**
  String planPaidFromSaveHint(String account);

  /// Budget page, Edit under a category's row: label of the optional cap on a category that carries over: what a fund holds at most
  ///
  /// In en, this message translates to:
  /// **'Most it holds'**
  String get planStopAt;

  /// Budget page, Edit under a category's row: grey hint inside the empty cap field
  ///
  /// In en, this message translates to:
  /// **'no limit'**
  String get planNoLimit;

  /// Budget page, Edit under a category's row: note beside the cap
  ///
  /// In en, this message translates to:
  /// **'When it holds this much, nothing more is set aside.'**
  String get planStopAtHint;

  /// New category window and a category's Edit: label of the amount field, the same for all three types; How often is under it
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get planAmount;

  /// Budget page, Edit under a category's row (Yes): label of the date field and the How often dropdown beside it
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get planLabelDueDate;

  /// New category window and a category's Edit, As needed: the amount's label. The other two types say Amount
  ///
  /// In en, this message translates to:
  /// **'Amount per month'**
  String get planAmountPerMonth;

  /// A category's Edit, As needed, only when it was saved with an amount per pay period: label of the dropdown Every month · Every pay period
  ///
  /// In en, this message translates to:
  /// **'How often you set this money aside'**
  String get planSetAsideOften;

  /// New category window and a category's Edit, Recurring payment: label of the dropdown Once · Every month … Every year
  ///
  /// In en, this message translates to:
  /// **'How often this payment is due'**
  String get planDueOften;

  /// New category window and a category's Edit, Savings goal: label of the dropdown Once · Every month … Every year
  ///
  /// In en, this message translates to:
  /// **'How often you need this money'**
  String get planNeedOften;

  /// Regular income form: label of the dropdown of how often it comes
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get planHowOften;

  /// Budget page, Edit under a category's row (Yes): the first choice of how often, the amount is wanted one time
  ///
  /// In en, this message translates to:
  /// **'Once'**
  String get planOnce;

  /// Budget page, Edit under a category's row (Yes): how often, by days
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Every day} other{Every {count} days}}'**
  String planRepeatDays(int count);

  /// Budget page, Edit under a category's row (Yes): how often, by weeks
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Every week} other{Every {count} weeks}}'**
  String planRepeatWeeks(int count);

  /// Budget page, Edit under a category's row (Yes): how often, each payday of the one pay schedule
  ///
  /// In en, this message translates to:
  /// **'Every payday'**
  String get planEveryPayday;

  /// Budget page, Edit under a category's row (Yes): how often, each payday of one of several pays, named by the pay's name (else who pays, else the account)
  ///
  /// In en, this message translates to:
  /// **'Every payday · {name}'**
  String planEveryPaydayOf(String name);

  /// Budget page, Edit under a category's row (No): How often for a set amount, per the one pay's periods instead of per month
  ///
  /// In en, this message translates to:
  /// **'Every pay period'**
  String get planEveryPayPeriod;

  /// Budget page, Edit under a category's row (No): How often for a set amount, per one of several pays' periods, named by the pay
  ///
  /// In en, this message translates to:
  /// **'Every pay period · {name}'**
  String planEveryPayPeriodOf(String name);

  /// Budget page, Edit under a category's row (Yes): how often, the entry that opens the Custom block (Repeat every N unit; weekdays or the nth weekday; Ends), like a calendar app's recurrence
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get planEveryCustom;

  /// Budget page, Edit under a category's row (Yes): what the How often button says while the Custom block is open under it
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get planCustomOn;

  /// Budget page, Edit, the Custom block: label of the row with the number and the unit (days, weeks, months, years)
  ///
  /// In en, this message translates to:
  /// **'Repeat every'**
  String get planRepeatEvery;

  /// Budget page, Edit, the Custom block, every so many weeks: label of the row of weekday chips (Mo … Su)
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get planOnWeekdays;

  /// Budget page, Edit, the Custom block: note beside the weekday chips while none is picked
  ///
  /// In en, this message translates to:
  /// **'Pick the days. With none picked, it’s the due date’s weekday.'**
  String get planWeekdaysHint;

  /// Budget page, Edit, the Custom block, every so many months or years: label of the row choosing the day of the month or a weekday (the second Tuesday)
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get planOnLabel;

  /// Budget page, Edit, the Custom block: the first choice under On, the due date's own day each month
  ///
  /// In en, this message translates to:
  /// **'Day of the month'**
  String get planDayOfMonth;

  /// Budget page, Edit, the Custom block: the second choice under On; picking it shows two dropdowns, which one (first … last) and which weekday
  ///
  /// In en, this message translates to:
  /// **'A weekday'**
  String get planAWeekday;

  /// Budget page, Edit, the Custom block: which weekday of the month, in the dropdown beside A weekday
  ///
  /// In en, this message translates to:
  /// **'first'**
  String get planNthFirst;

  /// Budget page, Edit, the Custom block: which weekday of the month
  ///
  /// In en, this message translates to:
  /// **'second'**
  String get planNthSecond;

  /// Budget page, Edit, the Custom block: which weekday of the month
  ///
  /// In en, this message translates to:
  /// **'third'**
  String get planNthThird;

  /// Budget page, Edit, the Custom block: which weekday of the month
  ///
  /// In en, this message translates to:
  /// **'fourth'**
  String get planNthFourth;

  /// Budget page, Edit, the Custom block: which weekday of the month, the last one
  ///
  /// In en, this message translates to:
  /// **'last'**
  String get planNthLast;

  /// Budget page, Edit, the Custom block: the weekday dropdown beside A weekday, Monday first, separated by |
  ///
  /// In en, this message translates to:
  /// **'Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday'**
  String get planWeekdayNames;

  /// Budget page, Edit, and the phone's New category: label of the date a bill twice a month starts from (#356). Its first bill is the first of its two days on or after this date.
  ///
  /// In en, this message translates to:
  /// **'Starts'**
  String get planStarts;

  /// In an empty Starts field for a bill twice a month (and on the phone, as that row's value): left empty, it starts this month, from the first of its two days.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get planStartsThisMonth;

  /// Beside Starts for a bill twice a month (#356), when its first bills fall before today: how many will show as overdue, from which date to which, and what they come to. A warning, not a block.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The payment on {first} is before today, so it shows as overdue: {total}.} other{{count} payments, {first} to {last}, are before today, so they show as overdue: {total} in all.}}'**
  String planBillsBeforeToday(
    int count,
    String first,
    String last,
    String total,
  );

  /// Beside Starts for a bill twice a month, when the date typed falls between its two days: the bill the plan starts with.
  ///
  /// In en, this message translates to:
  /// **'First payment {date}'**
  String planFirstBill(String date);

  /// Budget page, Edit, the Custom block: label of the row saying when the repeating plan stops
  ///
  /// In en, this message translates to:
  /// **'Ends'**
  String get planEnds;

  /// Budget page, Edit, the Custom block, Ends: it goes on
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get planEndsNever;

  /// Budget page, Edit, the Custom block, Ends: no bill after the date typed beside it
  ///
  /// In en, this message translates to:
  /// **'On a date'**
  String get planEndsOn;

  /// Budget page, Edit, the Custom block, Ends: so many bills, the number typed beside it, then the word times
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get planEndsAfter;

  /// Budget page, Edit, the Custom block, Ends: after the number field (After 12 times)
  ///
  /// In en, this message translates to:
  /// **'times'**
  String get planEndsTimes;

  /// Budget page Edit and the phone's New category, under Ends on a date (#800): the end typed is before the first payment, so the plan will have none. A warning; it still saves. Both dates have their year.
  ///
  /// In en, this message translates to:
  /// **'This ends on {end}, before the first payment on {first}, so no payments will be scheduled.'**
  String planEndsBeforeFirst(String end, String first);

  /// Budget page Edit and the phone's New category, under Ends on a date, for a plan that already had payments: the end typed is before its next payment, so none are left. A warning; it still saves.
  ///
  /// In en, this message translates to:
  /// **'This ends on {end}, before the next payment on {first}, so no more payments will be scheduled.'**
  String planEndsBeforeNext(String end, String first);

  /// Budget page: a repeating bill's note when its end date is before its first payment (#800), so no payment will come. Both dates have their year.
  ///
  /// In en, this message translates to:
  /// **'{amount} · ends {end}, before its first payment on {first}, so it has no payments'**
  String planNoPayments(String amount, String end, String first);

  /// Budget page, the note under a category's name once a repeating plan's last bill (its Ends) is past: the amount and the last bill's date
  ///
  /// In en, this message translates to:
  /// **'{amount} · ended {date}'**
  String planEnded(String amount, String date);

  /// Budget page, Edit under a category's row (Yes): how often, on two days of every month
  ///
  /// In en, this message translates to:
  /// **'Twice a month'**
  String get planTwiceAMonth;

  /// Phone, new category, twice a month: label of the field for the first day of the month
  ///
  /// In en, this message translates to:
  /// **'First due day'**
  String get planFirstDay;

  /// Phone, new category, twice a month: label of the field for the second day of the month
  ///
  /// In en, this message translates to:
  /// **'Second due day'**
  String get planSecondDay;

  /// Budget page, Edit under a category's row (Yes): how often, fixed dates each year that aren't evenly spaced (taxes four times a year)
  ///
  /// In en, this message translates to:
  /// **'On these dates…'**
  String get planOnDates;

  /// Budget page, Edit under a category's row (Yes): unit after "every"
  ///
  /// In en, this message translates to:
  /// **'days'**
  String get planUnitDays;

  /// Budget page, Edit under a category's row (Yes): unit after "every"
  ///
  /// In en, this message translates to:
  /// **'weeks'**
  String get planUnitWeeks;

  /// Budget page, Edit under a category's row (Yes): unit after "every"
  ///
  /// In en, this message translates to:
  /// **'months'**
  String get planUnitMonths;

  /// Budget page, Edit under a category's row (Yes): unit after "every"
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get planUnitYears;

  /// Budget page, Edit under a category's row (Yes): label of the field that takes the list of dates
  ///
  /// In en, this message translates to:
  /// **'Dates'**
  String get planDatesLabel;

  /// Budget page, Edit under a category's row (Yes): what the How often button says once dates are typed
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{On these dates} =1{1 date a year} other{{count} dates a year}}'**
  String planDatesAYear(int count);

  /// Budget page, Edit under a category's row (Yes): after the number, for a plan that follows paydays
  ///
  /// In en, this message translates to:
  /// **'days after payday'**
  String get planDaysAfterPay;

  /// Budget page, Edit under a category's row (Yes): note beside the days-after field while it is 0
  ///
  /// In en, this message translates to:
  /// **'on payday'**
  String get planOnPayday;

  /// Budget page, Edit under a category's row (Yes): weekend rule, the default: a date on a weekend stays
  ///
  /// In en, this message translates to:
  /// **'On the day'**
  String get planWeekendKeep;

  /// Budget page, Edit under a category's row (Yes): weekend rule: a Saturday or Sunday date moves to the Friday
  ///
  /// In en, this message translates to:
  /// **'Before a weekend'**
  String get planWeekendBefore;

  /// Budget page, Edit under a category's row (Yes): weekend rule: a Saturday or Sunday date moves to the Monday
  ///
  /// In en, this message translates to:
  /// **'After a weekend'**
  String get planWeekendAfter;

  /// Budget page, Edit under a category's row (Yes): note beside Paid from once an account is chosen
  ///
  /// In en, this message translates to:
  /// **'The payment shows in {account}’s forecast on {date}. When it’s paid, you confirm it there.'**
  String planPaidFromHint(String account, String date);

  /// Budget page, Edit under a category's row (Yes): note beside Paid from while more than one account, or none, is checked (the bill is scheduled only in a single account)
  ///
  /// In en, this message translates to:
  /// **'Enter the date and the payment shows in {account}’s forecast.'**
  String planPaidFromHintNone(String account);

  /// Budget page, Edit under a category's row: small caption over the category's row drawn as it will look after Save
  ///
  /// In en, this message translates to:
  /// **'The row will read'**
  String get planRowWillRead;

  /// Category Edit and New category, Paid from: the button before an account is chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose an account'**
  String get planPaidFromChoose;

  /// Category Edit and New category, beside Paid from in coral, when Save was clicked before an account was chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose the account it’s paid from. Any account in its currency can still pay it.'**
  String get planPaidFromWanted;

  /// Category Edit, beside Paid from, for a set amount that goes back when the period ends (spent down, like groceries): the forecast takes what's left out of that account day by day. {account} is like “TDB Checking”.
  ///
  /// In en, this message translates to:
  /// **'What’s left of it comes out of {account}’s forecast a day at a time.'**
  String planPaidFromSpendHint(String account);

  /// Forecast, after the bills it counts: what the budget expects spent from this account before the forecast's end, taken out a day at a time (groceries, transport and the rest). Follows ' · '. Lowercase start in English.
  ///
  /// In en, this message translates to:
  /// **'{amount} of spending from the budget'**
  String planSpendingFromBudget(String amount);

  /// Budget page, under a category's name: the account it's paid from was archived or deleted, so its bills and spending are in no forecast. Clicking it opens Edit. {account} is like “Golomt Visa”.
  ///
  /// In en, this message translates to:
  /// **'Paid from {account}, which is archived: pick another to see it in a forecast'**
  String planPaidFromGone(String account);

  /// Forecast headline for a cash account the budget's spending would take below zero: how much to take out of the bank, and by when. Not a warning: the account pay goes into counts it. {amount} like ₮350,000, {date} like 10.24.
  ///
  /// In en, this message translates to:
  /// **'You’ll need to take out about {amount} by {date}'**
  String planTakeOut(String amount, String date);

  /// New category window and a category's Edit, all three types: label of the dropdown of accounts, above Amount, since the account says the currency
  ///
  /// In en, this message translates to:
  /// **'Account paid from:'**
  String get planAccountPaidFrom;

  /// Phone, the entry screen: label of the row with the account a transaction is paid from
  ///
  /// In en, this message translates to:
  /// **'Paid from'**
  String get planLabelPaidFrom;

  /// Budget page: part of the note under a category's name, after the amount and a dot; the plan's cap
  ///
  /// In en, this message translates to:
  /// **'up to {amount}'**
  String planUpTo(String amount);

  /// Budget page: note under a category's name, in place of the amount, when a capped plan holds its cap
  ///
  /// In en, this message translates to:
  /// **'{amount} set aside'**
  String planSetAsideAmount(String amount);

  /// Toast and undo history label after Edit saved more than one change to a category at once (say its name and its plan)
  ///
  /// In en, this message translates to:
  /// **'Changes to {category}'**
  String planEditedUndo(String category);

  /// Add account, the Currency dropdown: hint in the search field at the top of the list of every currency
  ///
  /// In en, this message translates to:
  /// **'Search currencies'**
  String get setupCurrencySearch;

  /// Add account, the Currency dropdown: shown in the list when the search matches nothing
  ///
  /// In en, this message translates to:
  /// **'No currency by that name'**
  String get setupCurrencyNoMatch;

  /// The app's one income category, which money coming in (not a refund) is filed under: the category menu, the entry row and register rows.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get ledgerIncome;

  /// A pay that was stopped, named where a category is still per its periods: the plan note, How often. name is the pay's title.
  ///
  /// In en, this message translates to:
  /// **'{name} (stopped, past paydays kept)'**
  String payStopped(String name);

  /// Budget page, Income tab, under the period's income: money that came in this period and is still in Not categorized (imported pay waits there), which the income above doesn't count. Clicking it shows those rows. {amount} is one amount per currency, like “₮2,500,000”.
  ///
  /// In en, this message translates to:
  /// **'{amount} more came in and is still in Not categorized: file it under Income to count it here.'**
  String planIncomeUncategorized(String amount);

  /// Budget page, under the not-assigned lines: this period's income, each currency on its own, like "Income: ₮3,200,000.00 · $120.00". A click shows the rows.
  ///
  /// In en, this message translates to:
  /// **'Income: {amounts}'**
  String planIncomeLine(String amounts);

  /// Entry row, gold line under the row when the typed category doesn't exist and the amount has a +: the new category will be a spending one, so the money is a refund, not income. {category} is the name typed, like “Nomin”.
  ///
  /// In en, this message translates to:
  /// **'Money in counts as a refund to {category}. If it’s income, pick Income.'**
  String rowsNewCategoryRefundNote(String category);

  /// Toast after a pay schedule is saved, joined after "Pay saved · next payday …": the user's own scheduled rows for the same pay were taken over.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{replaced the income you scheduled by hand} other{replaced {count} incomes you scheduled by hand}}'**
  String ledgerPayReplaced(int count);

  /// Part of a toast, after " · ": income typed for a later day is the pay the app already expects on date, so it isn't counted twice.
  ///
  /// In en, this message translates to:
  /// **'counted once, as your {date} income'**
  String ledgerPayCountedOnce(String date);

  /// Part of a toast, after " · ": income typed for a later day may be the pay the app already expects; amount and date are that pay's. The button ledgerPayItsTheSame follows.
  ///
  /// In en, this message translates to:
  /// **'{amount} is already expected {date}'**
  String ledgerPayAlreadyExpected(String amount, String date);

  /// Button on the toast with ledgerPayCountedOnce: the money typed is besides the pay, so count both.
  ///
  /// In en, this message translates to:
  /// **'It’s extra'**
  String get ledgerPayItsExtra;

  /// Button on the toast with ledgerPayAlreadyExpected: count the two once.
  ///
  /// In en, this message translates to:
  /// **'It’s the same income'**
  String get ledgerPayItsTheSame;

  /// Toast after ledgerPayItsTheSame.
  ///
  /// In en, this message translates to:
  /// **'Counted once, as your {date} income'**
  String ledgerPayCountedAs(String date);

  /// Toast after ledgerPayItsExtra.
  ///
  /// In en, this message translates to:
  /// **'Counted on top of your {date} income'**
  String ledgerPayCountedBesides(String date);

  /// Setup, first screen: the page heading.
  ///
  /// In en, this message translates to:
  /// **'Your accounts'**
  String get setupYourAccounts;

  /// Setup, under the heading. Not every account: only the ones they want to follow.
  ///
  /// In en, this message translates to:
  /// **'Add the accounts you want to track.'**
  String get setupAddTracked;

  /// Setup, under the heading: said once, before any balance is typed.
  ///
  /// In en, this message translates to:
  /// **'BetterBudget never connects to your bank. You type in what your bank app shows.'**
  String get setupNeverConnects;

  /// Setup: label beside the one date every balance typed there is as of.
  ///
  /// In en, this message translates to:
  /// **'Balances as of'**
  String get setupBalancesAsOf;

  /// Undo label after setup's one balance date is changed.
  ///
  /// In en, this message translates to:
  /// **'Balances date changed'**
  String get setupDateChanged;

  /// Setup, under the amount owed on a credit card or loan being added.
  ///
  /// In en, this message translates to:
  /// **'A charge from today that the bank hasn’t shown yet isn’t in this figure.'**
  String get setupOwedTodayHint;

  /// Setup, under the accounts: a question with three answers. Also its undo label.
  ///
  /// In en, this message translates to:
  /// **'How do you pay for everyday things?'**
  String get setupEverydayQ;

  /// Setup: first answer to how everyday things are paid for.
  ///
  /// In en, this message translates to:
  /// **'From the bank (card, QR or transfer)'**
  String get setupEverydayBank;

  /// Setup: third answer to how everyday things are paid for, after From the bank and Cash.
  ///
  /// In en, this message translates to:
  /// **'Both'**
  String get setupEverydayBoth;

  /// Setup: shown when they pay with cash and have added no Cash account. A warning, never a block.
  ///
  /// In en, this message translates to:
  /// **'You have no Cash account. Money you take out of an ATM will read as spent the day you take it out, and the cash in your wallet won’t be counted.'**
  String get setupNoCashWarning;

  /// Setup: button beside the no-Cash-account warning.
  ///
  /// In en, this message translates to:
  /// **'Add a Cash account'**
  String get setupAddCashAccount;

  /// Setup: the button that leaves setup for the ledger.
  ///
  /// In en, this message translates to:
  /// **'Finish setup'**
  String get setupOpenLedger;

  /// Setup: tooltip on the × beside an account in the list.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String setupRemoveAccount(String name);

  /// Setup: second answer to how everyday things are paid for. In Mongolian it answers “with what”, so it isn’t the account Type’s word.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get setupEverydayCash;

  /// Setup, under the Balance of a Cash account being added. zero is ₮0 in the account’s currency.
  ///
  /// In en, this message translates to:
  /// **'Count what’s in your wallet now · empty starts at {zero}'**
  String setupStartCashHint(String zero);

  /// Undo label after setup is left with Open my ledger.
  ///
  /// In en, this message translates to:
  /// **'Setup finished'**
  String get setupFinished;

  /// Setup: the first step’s name in the row of step names across the top.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get setupStepAccounts;

  /// Setup: the second step’s name in the row of step names across the top. Pay as in a paycheck.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get setupStepPay;

  /// Setup: the button that goes on to the next step.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get setupContinue;

  /// Setup: the button that goes to the step before. Nothing is undone by it.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get setupBack;

  /// Pay form, under the amount.
  ///
  /// In en, this message translates to:
  /// **'Type what is actually deposited into the account, after tax.'**
  String get setupAmountDeposited;

  /// Beside Name on the pay form.
  ///
  /// In en, this message translates to:
  /// **'What you’ll call this income, like “Jenny’s job” or “Child support”. It’s the name shown on Budget and in the forecast.'**
  String get payTipName;

  /// Beside Paid into on the pay form.
  ///
  /// In en, this message translates to:
  /// **'The account this money arrives in. Pick the one your bank credits. Money you receive in cash is its own income, paid into your cash account.'**
  String get payTipPaidInto;

  /// Beside From on the pay form.
  ///
  /// In en, this message translates to:
  /// **'Who pays you. The app uses it to find your earlier paychecks from them and show them under the amount.'**
  String get payTipFrom;

  /// Beside The amount is on the pay form.
  ///
  /// In en, this message translates to:
  /// **'Choose “About the same each time” if each payday brings about the same amount. Choose “It varies” if it changes, like hourly work, cash jobs or sales.'**
  String get payTipAmountIs;

  /// Beside Each payday on the pay form.
  ///
  /// In en, this message translates to:
  /// **'Type what arrives in the account after tax, in that account’s currency. If the bank converts it, type the converted amount it credits.'**
  String get payTipAmountSame;

  /// Beside Expect at least on the pay form.
  ///
  /// In en, this message translates to:
  /// **'Type the least you can count on arriving in the account, after tax, in that account’s currency. The forecast treats it as certain, and finding more on payday is better than finding less. Leave out extras: a bonus on a fixed date can be its own regular income.'**
  String get payTipAmountVaries;

  /// Beside How often on the pay form.
  ///
  /// In en, this message translates to:
  /// **'How often this money arrives. Use “Twice a month” for pay on two set days, like an advance and the rest.'**
  String get payTipHowOften;

  /// Beside How often on a new income: also names No set day.
  ///
  /// In en, this message translates to:
  /// **'How often this money arrives. Use “Twice a month” for pay on two set days, like an advance and the rest. Choose “No set day” if it comes on no regular date.'**
  String get payTipHowOftenOrNone;

  /// Beside First payday on the pay form.
  ///
  /// In en, this message translates to:
  /// **'A payday you know, ideally the next one. The forecast counts every payday from this one.'**
  String get payTipFirstPayday;

  /// Beside Ends on the pay form.
  ///
  /// In en, this message translates to:
  /// **'Leave this on Never unless the income stops, like a contract ending.'**
  String get payTipEnds;

  /// Beside the weekend rule on the pay form.
  ///
  /// In en, this message translates to:
  /// **'When a payday falls on a weekend, this says whether the forecast moves it to before the weekend, after it, or leaves it on that day.'**
  String get payTipWeekend;

  /// Beside No set day on the pay form.
  ///
  /// In en, this message translates to:
  /// **'Choose this if the money comes on no regular date. The forecast won’t expect it. When it arrives, mark it as Income.'**
  String get payTipNoSetDay;

  /// Custom… on the income form, where the first date is the first payday.
  ///
  /// In en, this message translates to:
  /// **'Pick the days. With none picked, it’s the first payday’s weekday.'**
  String get planWeekdaysHintPay;

  /// Pay setup card, heading of the forecast's part.
  ///
  /// In en, this message translates to:
  /// **'Forecast'**
  String get setupCardForecast;

  /// Pay setup card, heading of the budget's part.
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get setupCardBudget;

  /// Pay setup card. date is a full date in a sentence.
  ///
  /// In en, this message translates to:
  /// **'Shows {amount} coming in on {date}, and on every payday after.'**
  String setupCardForecastLine(String amount, String date);

  /// Pay setup card, for an amount that varies.
  ///
  /// In en, this message translates to:
  /// **'Shows at least {amount} coming in on {date}, and on every payday after.'**
  String setupCardForecastLineMin(String amount, String date);

  /// Pay setup card.
  ///
  /// In en, this message translates to:
  /// **'Counts {amount} a month as your income.'**
  String setupCardBudgetLine(String amount);

  /// Pay setup card, for an amount that varies.
  ///
  /// In en, this message translates to:
  /// **'Counts at least {amount} a month as your income.'**
  String setupCardBudgetLineMin(String amount);

  /// Setup, Pay step, when the only accounts are credit cards or loans. “Accounts” is the first step’s name, “Cash” the account Type.
  ///
  /// In en, this message translates to:
  /// **'Income goes into a bank account or Cash. Add one on Accounts to set up your regular income.'**
  String get setupPayNeedsAccount;

  /// Pay setup card, for pay that differs between its two days. amounts is e.g. '₮500,000 on the 10th and ₮1,600,000 on the 25th'; date is a full date.
  ///
  /// In en, this message translates to:
  /// **'Shows {amounts}, starting {date}.'**
  String setupCardForecastSplit(String amounts, String date);

  /// Pay setup card, for pay every few weeks, where a month holds two, three or more paydays.
  ///
  /// In en, this message translates to:
  /// **'Counts {amount} for each payday that falls in the month.'**
  String setupCardBudgetEachPayday(String amount);

  /// Pay setup card, the same for an amount that varies.
  ///
  /// In en, this message translates to:
  /// **'Counts at least {amount} for each payday that falls in the month.'**
  String setupCardBudgetEachPaydayMin(String amount);

  /// Setup, Pay step: the one line shown after “I don’t have regular pay” was chosen, with an “Add your pay” button beside it.
  ///
  /// In en, this message translates to:
  /// **'No regular income'**
  String get setupNoRegularPayLine;

  /// Pay setup card, for an income that ends.
  ///
  /// In en, this message translates to:
  /// **'Shows {amount} coming in on {date}, and on each payday until it ends.'**
  String setupCardForecastEnds(String amount, String date);

  /// Pay setup card, for an income that ends and varies.
  ///
  /// In en, this message translates to:
  /// **'Shows at least {amount} coming in on {date}, and on each payday until it ends.'**
  String setupCardForecastEndsMin(String amount, String date);

  /// Phone app, under the heading and under the Ledger page's balance card: the phone hasn't been able to take in the other phones' and computers' changes for more than a day (#765). {date} reads 11.28.
  ///
  /// In en, this message translates to:
  /// **'This phone hasn’t been able to bring in changes from your other phones and computers since {date}. Its amounts may leave some out.'**
  String phoneBehindSince(String date);

  /// Phone app, under the heading: when the figures were last copied from the Mac, if that was today. {time} reads 08:10.
  ///
  /// In en, this message translates to:
  /// **'From your computer today {time}'**
  String phoneFromMacToday(String time);

  /// Phone app, under the heading: when the figures were last copied from the Mac, on an earlier day. {date} reads 2026.10.06, {time} 21:40.
  ///
  /// In en, this message translates to:
  /// **'From your computer {date} {time}'**
  String phoneFromMacOn(String date, String time);

  /// Phone app, a line under the categories: entries typed on this phone that the computer hasn’t taken in yet. Tapping it lists them. Not “ledger”: the phone’s Ledger tab already shows them (owner, 2026-10-30).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry isn’t on your computer yet} other{{count} entries aren’t on your computer yet}}'**
  String phoneWaiting(int count);

  /// Phone app, under the amount pad: Save was pressed on an entry already in this phone’s ledger and the old one couldn’t be taken out first, so nothing was changed.
  ///
  /// In en, this message translates to:
  /// **'That entry couldn’t be changed. Try again.'**
  String get phoneCouldntChange;

  /// Phone app: heading of the list of this phone’s entries the Mac hasn’t taken in yet.
  ///
  /// In en, this message translates to:
  /// **'Not on your computer yet'**
  String get phoneWaitingTitle;

  /// Phone app, Accounts list: a credit card’s or loan’s balance.
  ///
  /// In en, this message translates to:
  /// **'Owed {amount}'**
  String phoneOwed(String amount);

  /// Phone app, under the amount being typed for a category, before any digit is typed: what is left in that category.
  ///
  /// In en, this message translates to:
  /// **'{left} left now'**
  String phoneLeftNow(String left);

  /// Phone app, under the amount being typed for a category: what is left in it now, and what will be left once this entry is saved.
  ///
  /// In en, this message translates to:
  /// **'{left} left now · {after} after this'**
  String phoneLeftAfter(String left, String after);

  /// Phone app: shown above Save when Save was tapped with no amount typed.
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get phoneEnterAmount;

  /// Phone app: shown above Save when Save was tapped with no payee chosen or typed.
  ///
  /// In en, this message translates to:
  /// **'Enter a payee'**
  String get phoneEnterPayee;

  /// Phone app: what a screen reader says for the amount pad’s delete key.
  ///
  /// In en, this message translates to:
  /// **'Delete the last digit'**
  String get phoneDeleteDigit;

  /// Phone app: what a screen reader says for the amount pad’s + key, which adds the next number to a sum (#547).
  ///
  /// In en, this message translates to:
  /// **'Plus'**
  String get phonePadPlus;

  /// Phone app: what a screen reader says for the amount pad’s − key, which takes the next number away in a sum (#547).
  ///
  /// In en, this message translates to:
  /// **'Minus'**
  String get phonePadMinus;

  /// Phone app: what a screen reader says for the amount pad’s × key (#547).
  ///
  /// In en, this message translates to:
  /// **'Times'**
  String get phonePadTimes;

  /// Phone app: what a screen reader says for the amount pad’s ÷ key (#547).
  ///
  /// In en, this message translates to:
  /// **'Divided by'**
  String get phonePadDivide;

  /// Phone app: under the sum typed on the amount pad, when it divides by 0 (#547).
  ///
  /// In en, this message translates to:
  /// **'A number can’t be divided by 0.'**
  String get phonePadByZero;

  /// Phone app: under the sum typed on the amount pad, when its answer is past the biggest amount the app takes (#547).
  ///
  /// In en, this message translates to:
  /// **'This sum is too big to be an amount.'**
  String get phonePadTooBig;

  /// Phone app: under the sum typed on the amount pad, when its answer is below zero. Money in or out is the sign button beside the amount, not the sum (#547).
  ///
  /// In en, this message translates to:
  /// **'This sum comes to less than zero.'**
  String get phonePadBelowZero;

  /// Settings, Backups: label of the line that says where the ledger is stored now: on this computer, or in the folder it was moved to (a Google Drive, OneDrive, Box or Dropbox folder).
  ///
  /// In en, this message translates to:
  /// **'Stored in'**
  String get ledgerFolderLabel;

  /// Settings, Backups: the button that opens a folder picker. The ledger is then stored in that folder, saved there again after every change. The owner’s word is “move”, not “keep”.
  ///
  /// In en, this message translates to:
  /// **'Move my ledger to a folder…'**
  String get ledgerFolderChoose;

  /// The confirm button of the system folder picker opened by “Move my ledger to a folder…”.
  ///
  /// In en, this message translates to:
  /// **'Move It Here'**
  String get ledgerFolderPickButton;

  /// Settings, Backups: under the buttons, only while the ledger is stored on this computer. Says what “Move my ledger to a folder…” does.
  ///
  /// In en, this message translates to:
  /// **'Move it to a folder that Google Drive, OneDrive, Box or Dropbox keeps on this computer, and your ledger is stored there, encrypted, and saved again after each change.'**
  String get ledgerFolderNote;

  /// Settings, Backups, the “Stored in” line: the folder and when the copy there was last written, as the Daily copy line above it does. {when} reads “Today 14:32”.
  ///
  /// In en, this message translates to:
  /// **'{folder} · {when}'**
  String ledgerFolderCopied(String folder, String when);

  /// Settings, Backups, the “Stored in” line, in red: the last try at writing the copy failed (the folder is gone, full or offline).
  ///
  /// In en, this message translates to:
  /// **'{folder} · couldn’t copy · the last one is from {when}'**
  String ledgerFolderFailing(String folder, String when);

  /// Settings, Backups, the “Stored in” line, in red: writing the copy failed and none was ever written.
  ///
  /// In en, this message translates to:
  /// **'{folder} · couldn’t copy'**
  String ledgerFolderFailingNone(String folder);

  /// Settings, Backups: picks another folder to store the ledger in.
  ///
  /// In en, this message translates to:
  /// **'Move to another folder…'**
  String get ledgerFolderChange;

  /// Settings, Backups: stops storing the ledger in the folder. The file already there is not deleted.
  ///
  /// In en, this message translates to:
  /// **'Move it back to this computer'**
  String get ledgerFolderStop;

  /// Toast after a folder was chosen and the ledger written there.
  ///
  /// In en, this message translates to:
  /// **'Your ledger was moved to {folder}'**
  String ledgerFolderKept(String folder);

  /// Toast after “Move it back to this computer”.
  ///
  /// In en, this message translates to:
  /// **'Your ledger is back on this computer · the file in {folder} stays there'**
  String ledgerFolderStopped(String folder);

  /// Toast when the ledger couldn’t be written into a newly chosen folder; it stays where it was.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t move it to that folder'**
  String get ledgerFolderCouldnt;

  /// Settings, Backups, the “Stored in” line while the ledger has not been moved to a folder.
  ///
  /// In en, this message translates to:
  /// **'This computer'**
  String get ledgerFolderHere;

  /// Phone app, first launch: heading above the box for the recovery key.
  ///
  /// In en, this message translates to:
  /// **'Enter your recovery key'**
  String get phoneKeyTitle;

  /// Phone app, first launch: under the heading, says what the recovery key is and why the phone asks.
  ///
  /// In en, this message translates to:
  /// **'The 25 characters you were shown when your ledger was set up on your computer. This phone needs them once, to read your ledger.'**
  String get phoneKeyBody;

  /// Phone app, first launch: heading of the step that picks the cloud folder the ledger was moved to.
  ///
  /// In en, this message translates to:
  /// **'Where is your ledger?'**
  String get phoneFolderTitle;

  /// Phone app, first launch: under “Where is your ledger?”. “Stored in” is ledgerFolderLabel on the computer.
  ///
  /// In en, this message translates to:
  /// **'Choose the folder your ledger was moved to on your computer. In Settings there, the line “Stored in” names it.'**
  String get phoneFolderBody;

  /// Phone app: button that opens the phone’s folder picker.
  ///
  /// In en, this message translates to:
  /// **'Choose the folder'**
  String get phoneFolderChoose;

  /// Phone app: heading when the picked folder has no ledger file.
  ///
  /// In en, this message translates to:
  /// **'There is no ledger in that folder'**
  String get phoneNoLedger;

  /// Phone app: under “There is no ledger in that folder”. {file} is Ledger.betterbudget.
  ///
  /// In en, this message translates to:
  /// **'The folder should hold a file named {file}. It can take a minute to arrive after your computer saves it.'**
  String phoneNoLedgerBody(String file);

  /// Phone app: heading when the typed recovery key is a valid key but not this ledger’s.
  ///
  /// In en, this message translates to:
  /// **'That recovery key doesn’t open the ledger in this folder'**
  String get phoneKeyDoesntOpen;

  /// Phone app: button under “That recovery key doesn’t open the ledger in this folder”.
  ///
  /// In en, this message translates to:
  /// **'Enter the key again'**
  String get phoneEnterKeyAgain;

  /// Phone app: heading when the ledger file was found and the key fits, but it can’t be read (saved by a newer version of the app, or damaged).
  ///
  /// In en, this message translates to:
  /// **'The ledger in this folder couldn’t be read'**
  String get phoneCantRead;

  /// Phone app: under “The ledger in this folder couldn’t be read”.
  ///
  /// In en, this message translates to:
  /// **'It may have been saved by a newer BetterBudget than the one on this phone.'**
  String get phoneCantReadBody;

  /// Phone app: reads the folder again.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get phoneTryAgain;

  /// Phone app: opens the folder picker again.
  ///
  /// In en, this message translates to:
  /// **'Choose another folder'**
  String get phoneChooseAnother;

  /// Tooltip on the Settings gear’s red dot when the folder the ledger was moved to can’t be written.
  ///
  /// In en, this message translates to:
  /// **'Your ledger couldn’t be saved to its folder'**
  String get ledgerFolderAlert;

  /// Phone app, under a category’s name when it is saving for a bill: the day the bill is due, like 10.20.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String phoneDue(String date);

  /// Phone app, under the amount pad before a digit is typed, for a category that is already overspent.
  ///
  /// In en, this message translates to:
  /// **'Overspent by {over}'**
  String phoneOverNow(String over);

  /// Phone app, under the amount being typed: the category has money now, and this entry would overspend it.
  ///
  /// In en, this message translates to:
  /// **'{left} left now · overspent by {over} after this'**
  String phoneOverAfter(String left, String over);

  /// Phone app, under the amount being typed, for a category already overspent: by how much now, and after this entry.
  ///
  /// In en, this message translates to:
  /// **'Overspent by {over} · by {after} after this'**
  String phoneOverBoth(String over, String after);

  /// Phone app: shown above Save when no account is chosen under Paid from.
  ///
  /// In en, this message translates to:
  /// **'Choose an account'**
  String get phoneChooseAccount;

  /// Phone, Category list: heading over the user's other accounts at the foot of the list. Picking one makes the entry a transfer to it (cash from an ATM, a credit card paid) instead of spending.
  ///
  /// In en, this message translates to:
  /// **'Move to an account'**
  String get phoneMoveToAccount;

  /// Phone: an account as the destination of a transfer, in the Category list and in the Category row once picked, as the computer writes it: '→ Cash wallet'.
  ///
  /// In en, this message translates to:
  /// **'→ {account}'**
  String phoneTransferTo(String account);

  /// Phone, Ledger: label of the account row when the entry is a transfer: the account the money leaves. Takes the place of 'Paid from'.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get phoneFrom;

  /// Phone, Ledger, line under the amount of a transfer: what the account the money leaves will hold once it has gone, e.g. 'TDB Checking · ₮3,812,450.00 after this'.
  ///
  /// In en, this message translates to:
  /// **'{account} · {amount} after this'**
  String phoneTransferAfter(String account, String amount);

  /// As phoneTransferAfter, when the money leaves a credit card or loan: what will be owed on it.
  ///
  /// In en, this message translates to:
  /// **'{account} · {amount} owed after this'**
  String phoneTransferOwedAfter(String account, String amount);

  /// Phone toast after a transfer is saved, e.g. 'Saved · TDB Checking → Cash wallet ₮100,000.00'.
  ///
  /// In en, this message translates to:
  /// **'Saved · {from} → {to} {amount}'**
  String phoneSavedTransfer(String from, String to, String amount);

  /// Phone toast, second line after a transfer: what the account the money went to holds now, e.g. 'Cash wallet · ₮186,500.00 now'.
  ///
  /// In en, this message translates to:
  /// **'{account} · {amount} now'**
  String phoneTransferNow(String account, String amount);

  /// As phoneTransferNow, when the money went to a credit card or loan: what is still owed on it.
  ///
  /// In en, this message translates to:
  /// **'{account} · {amount} owed now'**
  String phoneTransferOwedNow(String account, String amount);

  /// Phone, waiting list: the name of a transfer, the two accounts, e.g. 'TDB Checking → Cash wallet'.
  ///
  /// In en, this message translates to:
  /// **'{from} → {to}'**
  String phoneTransferTitle(String from, String to);

  /// Phone app, Accounts list: a card or loan that has been paid more than was owed.
  ///
  /// In en, this message translates to:
  /// **'{amount} in credit'**
  String phoneInCredit(String amount);

  /// Phone app, the first screen: heading over the categories whose money is waiting for a bill (rent, with “Due 10.20” under its name), listed after the categories with money to spend.
  ///
  /// In en, this message translates to:
  /// **'Recurring payments'**
  String get phoneBills;

  /// Phone app: the row that makes a new category, in the category list with nothing typed and at the end of the Budget screen’s list. Same words as the computer’s entry row.
  ///
  /// In en, this message translates to:
  /// **'+ New category'**
  String get phoneNewCategory;

  /// Phone app: heading of the box that asks for a new category’s name.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get phoneNewCategoryTitle;

  /// Phone app: shown above Save when Save was tapped with no category chosen.
  ///
  /// In en, this message translates to:
  /// **'Choose a category'**
  String get phoneChooseCategory;

  /// Phone app: under the amount being typed, and under the category’s name on the Budget screen, for a category just made on the phone. Money is assigned to it on the computer; “Assigned” is the Budget page’s word.
  ///
  /// In en, this message translates to:
  /// **'Nothing assigned yet'**
  String get phoneNothingAssigned;

  /// Phone app: the line shown after an entry is saved, with Undo beside it. {amount} reads −₮12,500.00.
  ///
  /// In en, this message translates to:
  /// **'Saved · {payee} {amount}'**
  String phoneSaved(String payee, String amount);

  /// Phone app, the line that opens the waiting list, when only categories made on this phone are waiting, with no entries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new category isn’t on your computer yet} other{{count} new categories aren’t on your computer yet}}'**
  String phoneWaitingCategories(int count);

  /// Phone app, the line that opens the waiting list, when both entries and categories made on this phone are waiting.
  ///
  /// In en, this message translates to:
  /// **'{entries, plural, =1{1 entry} other{{entries} entries}} and {categories, plural, =1{1 new category} other{{categories} new categories}} aren’t on your computer yet'**
  String phoneWaitingBoth(int entries, int categories);

  /// Phone app, waiting list: asked before a category made on this phone is deleted while entries are filed in it. {amount} is their total, like ₮18,000.00.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete {name} and the 1 entry in it ({amount})?} other{Delete {name} and the {count} entries in it ({amount})?}}'**
  String phoneDeleteCategory(int count, String name, String amount);

  /// Phone app, top right of the entry screen once anything is typed or chosen: empties the entry being typed.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get phoneClear;

  /// Phone app, second line of the card shown after an entry is saved: what the entry left in its category. Reads “Groceries · ₮135,500.00 left”.
  ///
  /// In en, this message translates to:
  /// **'{category} · {left} left'**
  String phoneSavedLeft(String category, String left);

  /// Phone app, second line of the card shown after an entry is saved, when its category is now overspent. Reads “Eating out · overspent by ₮30,900.00”.
  ///
  /// In en, this message translates to:
  /// **'{category} · overspent by {over}'**
  String phoneSavedOver(String category, String over);

  /// Phone app, second line of the card shown after an entry is saved in a category made on this phone, which has no money assigned until that is done on the computer.
  ///
  /// In en, this message translates to:
  /// **'{category} · nothing assigned yet'**
  String phoneSavedNothingAssigned(String category);

  /// Popup on the computer when entries typed on a phone have been added to the ledger as uncleared rows; Undo takes them all out again.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction from your phone} other{{count} transactions from your phone}}'**
  String ledgerFromPhone(int count);

  /// Popup on the computer when a category made on a phone has been added, with no entries in it yet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new category from your phone} other{{count} new categories from your phone}}'**
  String ledgerCategoryFromPhone(int count);

  /// Button on the popup that says a phone made a new category: opens that category’s Edit on the Budget page, where money is assigned to it. {name} is the category, like Coffee.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String ledgerEditCategory(String name);

  /// Phone app, under the amount being typed when the entry is money in (a refund) to a category that is overspent: by how much now, and what the refund will leave in it.
  ///
  /// In en, this message translates to:
  /// **'Overspent by {over} · {after} left after this'**
  String phoneOverThenLeft(String over, String after);

  /// Popup when the ledger in the folder was newer than this computer's and was taken in, because another computer saved changes there and nothing was changed here. {computer} is what that computer is called, like “Tom’s MacBook Air”. Its second line is ledgerFolderCopied (the folder and when). It has no Undo: what was here is saved in Backups.
  ///
  /// In en, this message translates to:
  /// **'Opened the ledger saved on {computer}'**
  String ledgerFolderOpenedFrom(String computer);

  /// As ledgerFolderOpenedFrom, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'Opened the ledger saved on another computer'**
  String get ledgerFolderOpened;

  /// Popup when this computer and another both changed the ledger, and what the other changed was brought into this one without a question. {count} is how many transactions were added, changed or deleted here; {computer} is what the other computer is called, like “Tom’s MacBook Air”. Worded as ledgerFromPhone is. Its second line is ledgerFolderCopied (the folder and when), or ledgerCombinedAlike and ledgerCombinedOverAssigned when there is one of those to say. It has no Undo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction from {computer}} other{{count} transactions from {computer}}}'**
  String ledgerCombinedFrom(int count, String computer);

  /// As ledgerCombinedFrom, when the other computer also changed something that isn’t a transaction: an account, a category, an amount assigned, a setting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction and other changes from {computer}} other{{count} transactions and other changes from {computer}}}'**
  String ledgerCombinedMoreFrom(int count, String computer);

  /// As ledgerCombinedFrom, when the other computer changed no transaction, only something else: an account, a category, an amount assigned, a setting.
  ///
  /// In en, this message translates to:
  /// **'Changes from {computer}'**
  String ledgerCombinedOtherFrom(String computer);

  /// As ledgerCombinedFrom, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction from another computer} other{{count} transactions from another computer}}'**
  String ledgerCombined(int count);

  /// As ledgerCombinedMoreFrom, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction and other changes from another computer} other{{count} transactions and other changes from another computer}}'**
  String ledgerCombinedMore(int count);

  /// As ledgerCombinedOtherFrom, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'Changes from another computer'**
  String get ledgerCombinedOther;

  /// Popup title when another computer that shares this ledger chose Erase everything, and this computer has now erased it too. {computer} is what the other computer is called, like “Tom’s MacBook Air”. Its second line is ledgerOthersBeforeKept. It has no Undo: it isn’t what the person at this computer did.
  ///
  /// In en, this message translates to:
  /// **'{computer} erased everything'**
  String ledgerOthersErased(String computer);

  /// As ledgerOthersErased, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'Another computer erased everything'**
  String get ledgerOthersErasedUnnamed;

  /// Popup title when another computer that shares this ledger restored one of its backups, and this ledger now matches that backup too. {date} is the day the copy was made, said as in ledgerRestoredFrom. Its second line is ledgerOthersBeforeKept. No Undo.
  ///
  /// In en, this message translates to:
  /// **'{computer} restored the copy from {date}'**
  String ledgerOthersRestored(String computer, String date);

  /// As ledgerOthersRestored, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'Another computer restored the copy from {date}'**
  String ledgerOthersRestoredUnnamed(String date);

  /// Popup title when another computer undid its Erase everything, so what it had erased came back here too.
  ///
  /// In en, this message translates to:
  /// **'{computer} undid Erase everything'**
  String ledgerOthersUndidErase(String computer);

  /// As ledgerOthersUndidErase, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'Another computer undid Erase everything'**
  String get ledgerOthersUndidEraseUnnamed;

  /// Popup title when another computer undid its restore of a backup, so this ledger is back as it was before that restore.
  ///
  /// In en, this message translates to:
  /// **'{computer} undid restoring the copy from {date}'**
  String ledgerOthersUndidRestore(String computer, String date);

  /// As ledgerOthersUndidRestore, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'Another computer undid restoring the copy from {date}'**
  String ledgerOthersUndidRestoreUnnamed(String date);

  /// Second line of ledgerOthersErased and ledgerOthersRestored: a copy of this computer’s ledger from just before was kept, and Restore from… opens it.
  ///
  /// In en, this message translates to:
  /// **'This computer’s ledger from before is saved in Backups'**
  String get ledgerOthersBeforeKept;

  /// Line under ledgerOthersErased or ledgerOthersRestored, when an account or category that the other computer’s erase or restore took out stays on this computer, because transactions were added to it here before the erase or restore arrived. {account} is its name.
  ///
  /// In en, this message translates to:
  /// **'{account} stays, holding only what was added to it here before this came in.'**
  String ledgerStayed(String account);

  /// As ledgerStayed, when two or more stay. {count} is how many.
  ///
  /// In en, this message translates to:
  /// **'{count} accounts and categories stay, holding only what was added to them here before this came in.'**
  String ledgerStayedMany(int count);

  /// Line in the popup that says changes came from another computer, when an account or category deleted on this computer (by Erase everything, a restore or Delete) came back because a person on the other computer added transactions to it. {account} is its name.
  ///
  /// In en, this message translates to:
  /// **'{account} is back: {computer} added to it, though it had been deleted here.'**
  String ledgerCameBack(String account, String computer);

  /// As ledgerCameBack, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'{account} is back: another computer added to it, though it had been deleted here.'**
  String ledgerCameBackUnnamed(String account);

  /// As ledgerCameBack, when two or more came back. {count} is how many.
  ///
  /// In en, this message translates to:
  /// **'{count} accounts and categories are back: {computer} added to them, though they had been deleted here.'**
  String ledgerCameBackMany(int count, String computer);

  /// As ledgerCameBackMany, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'{count} accounts and categories are back: another computer added to them, though they had been deleted here.'**
  String ledgerCameBackManyUnnamed(int count);

  /// Second line of the popup that says transactions came from another computer (ledgerCombinedFrom), when some of them have the same account and amount, within a few days, as a transaction entered on this computer: a purchase one person typed and the other imported from the bank. Both are in the ledger; the popup’s Show button opens the row. {count} is how many.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 looks the same as one already here} other{{count} look the same as ones already here}}'**
  String ledgerCombinedAlike(int count);

  /// A line of the popup that says changes came from another computer, when the Budget page's result went below zero, or further below, because more is assigned than there is (#470). {amount} is the figure the Budget page shows as Assigned too much, with its currency, like “₮3,000,000”.
  ///
  /// In en, this message translates to:
  /// **'{amount} is assigned too much now'**
  String ledgerCombinedOverAssigned(String amount);

  /// Like ledgerCombinedOverAssigned, when the only cause is overspent categories, past what was left to assign (#470). {amount} is the figure the Budget page shows as Over budget.
  ///
  /// In en, this message translates to:
  /// **'The budget is {amount} over now'**
  String ledgerCombinedOverSpent(String amount);

  /// Like ledgerCombinedOverAssigned, when the cause is money out with no category, past what was left to assign (#470). {amount} is the figure the Budget page shows as Over budget.
  ///
  /// In en, this message translates to:
  /// **'The budget is {amount} over now, from money spent with no category'**
  String ledgerCombinedOverLoose(String amount);

  /// Like ledgerCombinedOverAssigned, when two or more things made it short, or only what the period before left short (#470). {amount} is the figure the Budget page shows as Short.
  ///
  /// In en, this message translates to:
  /// **'The budget is over-allocated by {amount} now'**
  String ledgerCombinedOverMixed(String amount);

  /// Popup when the newer ledger in the folder couldn’t be taken in (damaged, or it has no accounts).
  ///
  /// In en, this message translates to:
  /// **'Couldn’t open the ledger in {folder} · nothing was changed'**
  String ledgerFolderCouldntOpen(String folder);

  /// Settings, Backups, the “Stored in” line: the folder holds a ledger file this computer can’t read, usually because the sync app is still bringing it. Nothing is written over it.
  ///
  /// In en, this message translates to:
  /// **'{folder} · the ledger there can’t be read yet'**
  String ledgerFolderArriving(String folder);

  /// Settings, Backups, the “Stored in” line, in red: another computer with a newer version of the app saved the ledger in the folder, so this computer can’t read it and won’t write over it until its app is updated.
  ///
  /// In en, this message translates to:
  /// **'{folder} · saved by a newer version of BetterBudget · update BetterBudget on this computer'**
  String ledgerFolderNewerAppLine(String folder);

  /// Settings, Backups, the “Stored in” line, in red: the ledger in the folder and the one on this computer were both changed, so neither is written over the other until the person chooses (the button ledgerFolderChooseWhich).
  ///
  /// In en, this message translates to:
  /// **'{folder} · changed on another computer too · this computer’s changes aren’t in the folder'**
  String ledgerFolderApart(String folder);

  /// Settings, Backups: a button shown only while the ledger in the folder and this computer’s were both changed. Opens the question ledgerTwoTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose which to keep…'**
  String get ledgerFolderChooseWhich;

  /// Tooltip on the Settings gear’s red dot while the ledger in the folder and this computer’s were both changed.
  ///
  /// In en, this message translates to:
  /// **'Your ledger was changed on two computers'**
  String get ledgerFolderApartAlert;

  /// Heading of the question shown when the ledger in the folder has changes this computer doesn’t, and this computer has changes the folder doesn’t.
  ///
  /// In en, this message translates to:
  /// **'Your ledger was changed on two computers'**
  String get ledgerTwoTitle;

  /// Heading of the same question when it comes up right after “Move my ledger to a folder…” picked a folder that already holds a different ledger.
  ///
  /// In en, this message translates to:
  /// **'This folder already has a ledger'**
  String get ledgerTwoTitleFolder;

  /// Under ledgerTwoTitle. {folder} is the folder’s last two parts, like “My Drive/BetterBudget”. “Restore from…” is the button ledgerRestoreFrom.
  ///
  /// In en, this message translates to:
  /// **'The ledger in {folder} has changes that aren’t on this computer, and this computer has changes that aren’t in the folder. BetterBudget can’t put these two together, so choose which one to keep. The other is saved first, and Restore from… in Settings brings it back. Until you choose, this computer’s changes and your phone’s entries stay out of the folder.'**
  String ledgerTwoBody(String folder);

  /// The question ledgerTwoTitle: label of the line that says what the folder’s ledger holds.
  ///
  /// In en, this message translates to:
  /// **'In the folder'**
  String get ledgerTwoInFolder;

  /// The question ledgerTwoTitle: label of the line that says what this computer’s ledger holds.
  ///
  /// In en, this message translates to:
  /// **'On this computer'**
  String get ledgerTwoHere;

  /// The question ledgerTwoTitle, under the folder’s line: which computer saved the folder’s ledger and when. {when} reads “Yesterday 21:40”.
  ///
  /// In en, this message translates to:
  /// **'Saved on {computer} · {when}'**
  String ledgerTwoSavedOn(String computer, String when);

  /// As ledgerTwoSavedOn, when the other computer’s name isn’t known.
  ///
  /// In en, this message translates to:
  /// **'Saved on another computer · {when}'**
  String ledgerTwoSavedWhen(String when);

  /// The question ledgerTwoTitle: closes it with nothing changed. Until one is chosen this computer’s changes aren’t written to the folder.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get ledgerTwoNotNow;

  /// The question ledgerTwoTitle: this computer’s ledger is written to the folder; the one that was there is saved as a backup first.
  ///
  /// In en, this message translates to:
  /// **'Keep this computer’s ledger'**
  String get ledgerTwoUseMine;

  /// The question ledgerTwoTitle: the folder’s ledger is opened on this computer; what this computer had is saved as a backup first.
  ///
  /// In en, this message translates to:
  /// **'Keep the folder’s ledger'**
  String get ledgerTwoUseFolder;

  /// Popup after “Use this computer’s”, with Undo.
  ///
  /// In en, this message translates to:
  /// **'This computer’s ledger is now in {folder} · the one that was there is saved in Backups'**
  String ledgerFolderKeptMine(String folder);

  /// Heading of the warning when “Move my ledger to a folder…” picked a folder holding a ledger file this computer’s recovery key doesn’t open.
  ///
  /// In en, this message translates to:
  /// **'The ledger in this folder can’t be opened'**
  String get ledgerFolderUnreadableTitle;

  /// Under ledgerFolderUnreadableTitle.
  ///
  /// In en, this message translates to:
  /// **'{folder} holds a ledger that this computer can’t open. It may be another ledger, or one that is still arriving.'**
  String ledgerFolderUnreadableBody(String folder);

  /// Second paragraph under ledgerFolderUnreadableTitle. “Restore from…” is the button ledgerRestoreFrom.
  ///
  /// In en, this message translates to:
  /// **'If you replace it, it is saved on this computer first, and Restore from… opens it with its own recovery key.'**
  String get ledgerFolderUnreadableKept;

  /// The red button of the warning ledgerFolderUnreadableTitle: writes this computer’s ledger over the one in the folder.
  ///
  /// In en, this message translates to:
  /// **'Replace it'**
  String get ledgerFolderReplace;

  /// Popup when “Move my ledger to a folder…” picked a folder whose ledger was saved by a newer version of the app. Nothing was changed.
  ///
  /// In en, this message translates to:
  /// **'The ledger in that folder was saved by a newer version of BetterBudget · update BetterBudget on this computer first'**
  String get ledgerFolderNewerApp;

  /// A ticked checkbox in the “Restore this backup?” dialog, shown when the file picked is the ledger another computer keeps in a synced folder. Ticked, this computer shares that ledger from now on. folder is the folder’s last two parts, such as “My Drive/BetterBudget”.
  ///
  /// In en, this message translates to:
  /// **'Share the ledger in {folder}'**
  String ledgerRestoreKeepOnFolder(String folder);

  /// Under the checkbox ledgerRestoreKeepOnFolder. folder is the folder’s last two parts, such as “My Drive/BetterBudget”.
  ///
  /// In en, this message translates to:
  /// **'What you change here goes to {folder}, and what is changed on another computer comes here.'**
  String ledgerRestoreKeepOnFolderNote(String folder);

  /// The confirm button of the Mac’s folder dialog, which opens on the folder the restored ledger is in so the app is given that folder.
  ///
  /// In en, this message translates to:
  /// **'Use This Folder'**
  String get ledgerUseThisFolder;

  /// Popup, and the undo list’s name, after Restore from… with “Share the ledger in …” ticked.
  ///
  /// In en, this message translates to:
  /// **'This computer is now on the ledger in {folder}'**
  String ledgerRestoredOnFolder(String folder);

  /// Popup when the restore worked but the folder couldn’t be kept: the ledger is stored on this computer only.
  ///
  /// In en, this message translates to:
  /// **'Your ledger is here, but this computer isn’t on {folder} · in Settings, use Move my ledger to a folder…'**
  String ledgerRestoredNotOnFolder(String folder);

  /// Under the checkbox ledgerRestoreKeepOnFolder while it is unticked: says what that means.
  ///
  /// In en, this message translates to:
  /// **'This computer gets its own copy. What you change here won’t reach {folder}.'**
  String ledgerRestoreNotKeptNote(String folder);

  /// Under the ticked checkbox ledgerRestoreKeepOnFolder, on a Mac only. “Use This Folder” is the button ledgerUseThisFolder.
  ///
  /// In en, this message translates to:
  /// **'Your Mac asks for the folder next: press Use This Folder.'**
  String get ledgerRestoreMacAsks;

  /// Title of the restore dialog when the file picked is the ledger kept in a synced folder, not a backup.
  ///
  /// In en, this message translates to:
  /// **'Bring this ledger here?'**
  String get ledgerBringLedgerTitle;

  /// Label in that dialog, in place of “Backup from”: when the folder’s ledger was last saved.
  ///
  /// In en, this message translates to:
  /// **'Last changed'**
  String get ledgerLastChanged;

  /// Body of that dialog, in place of ledgerRestoreNote.
  ///
  /// In en, this message translates to:
  /// **'Everything here is replaced by this ledger. What you have now is saved first, and Undo brings it back.'**
  String get ledgerBringLedgerNote;

  /// Asked after Yes, and in a dialog at a later launch while the ledger is still empty.
  ///
  /// In en, this message translates to:
  /// **'Where is your ledger?'**
  String get startWhereTitle;

  /// An answer to startWhereTitle.
  ///
  /// In en, this message translates to:
  /// **'In a folder, such as Google Drive'**
  String get startWhereFolder;

  /// Under startWhereFolder.
  ///
  /// In en, this message translates to:
  /// **'This computer shares the ledger that is there.'**
  String get startWhereFolderNote;

  /// An answer to startWhereTitle.
  ///
  /// In en, this message translates to:
  /// **'In a backup'**
  String get startWhereBackup;

  /// Under startWhereBackup. “Back up to…” is the Settings button.
  ///
  /// In en, this message translates to:
  /// **'A copy you saved with Back up to… in Settings.'**
  String get startWhereBackupNote;

  /// Popup after a folder was picked whose ledger was made under another recovery key.
  ///
  /// In en, this message translates to:
  /// **'Your recovery key doesn’t open the ledger in {folder}'**
  String ledgerFolderWrongKey(String folder);

  /// Popup after a folder was picked that holds no Ledger.betterbudget.
  ///
  /// In en, this message translates to:
  /// **'There’s no ledger in {folder} · choose the folder that holds Ledger.betterbudget. If it is still copying to this computer, try again in a minute.'**
  String ledgerFolderNoLedger(String folder);

  /// The first screen on a computer with no ledger: heading over three choices.
  ///
  /// In en, this message translates to:
  /// **'How do you want to start?'**
  String get startHowTitle;

  /// First choice: a new, empty ledger.
  ///
  /// In en, this message translates to:
  /// **'Start fresh'**
  String get startFresh;

  /// Under startFresh.
  ///
  /// In en, this message translates to:
  /// **'My household is new to BetterBudget.'**
  String get startFreshNote;

  /// Second choice.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get startRestore;

  /// Under startRestore. “Back up to…” is the Settings button.
  ///
  /// In en, this message translates to:
  /// **'I have a backup file, saved with Back up to… in Settings. This computer gets its own copy.'**
  String get startRestoreNote;

  /// Third choice: the ledger stored in a synced folder.
  ///
  /// In en, this message translates to:
  /// **'Open ledger'**
  String get startOpen;

  /// Under startOpen.
  ///
  /// In en, this message translates to:
  /// **'My household already uses BetterBudget on another computer, and the ledger is in a folder, such as Google Drive. This computer shares it.'**
  String get startOpenNote;

  /// Label over the key field inside an opened choice.
  ///
  /// In en, this message translates to:
  /// **'Recovery key'**
  String get startKeyLabel;

  /// Button under the key in Open ledger: stores the key, then opens the folder dialog.
  ///
  /// In en, this message translates to:
  /// **'Choose the folder…'**
  String get startChooseFolder;

  /// Button under the key in Restore from backup: stores the key, then opens the file dialog.
  ///
  /// In en, this message translates to:
  /// **'Choose the backup…'**
  String get startChooseBackup;

  /// Under the key field in an opened choice on the first screen: which key, and where it may be. The file name is startKeyFileName.
  ///
  /// In en, this message translates to:
  /// **'It was shown when BetterBudget was first set up, and is in “BetterBudget recovery key.txt” if it was saved.'**
  String get startKeyHint;

  /// Under the key field on the first screen, after a folder was picked whose ledger the typed key doesn’t open. Nothing was stored.
  ///
  /// In en, this message translates to:
  /// **'That key doesn’t open the ledger in {folder}. If the folder is still copying to this computer, try again in a minute.'**
  String startKeyWrongFolder(String folder);

  /// Sidebar section, under Savings, and its page's heading: the payees the app remembers a category for.
  ///
  /// In en, this message translates to:
  /// **'Payees'**
  String get ledgerSectionPayees;

  /// Payees page, column heading over each payee's sentence (payeesStartsWith or payeesHasAnywhere).
  ///
  /// In en, this message translates to:
  /// **'Payee'**
  String get payeesColumnPayee;

  /// Payees page: column heading, and the label of the Edit's line of accounts (a dropdown of checkboxes, as Paid from is). Shown only with more than one account.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get payeesColumnAccounts;

  /// Payees page, button at the end of a line and in the Edit (owner, 2026-10-12: "Just put delete"): the app stops putting that payee in the category by itself.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get payeesDelete;

  /// Popup card after Delete on the Payees page; the payee is on the line under it. Rows already filed stay. category may be Income, or Income and a pay's name.
  ///
  /// In en, this message translates to:
  /// **'Deleted · {category} no longer remembered for next time'**
  String payeesDeletedMessage(String category);

  /// Payees page, the green button at the top right: opens an empty Edit at the top of the list.
  ///
  /// In en, this message translates to:
  /// **'Add a payee'**
  String get payeesAdd;

  /// Payees page, a closed line: the payee's words, which a payee's name has to begin with. The «» stay: the words between them are drawn in ink.
  ///
  /// In en, this message translates to:
  /// **'starts with «{name}»'**
  String payeesStartsWith(String name);

  /// Payees page, a closed line of a payee with no name: a spelling looked for anywhere in the payee or the memo (the bank's description). Several are joined with a dot. The «» stay.
  ///
  /// In en, this message translates to:
  /// **'contains «{name}»'**
  String payeesHasAnywhere(String name);

  /// Payees page, Edit, after payeesFitsTotal: how many of those rows have no category yet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 still in Not categorized} other{{count} still in Not categorized}}'**
  String payeesWaiting(int count);

  /// Payees page, Edit: how many of those rows are in a category other than the one chosen. Said so a word that is too short shows itself; they are never moved.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 in another category} other{{count} in another category}}'**
  String payeesElsewhere(int count);

  /// Payees page, a payee's card: a button under the count that opens the Ledger on the rows written this way that are in another category.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show the 1 in another category} other{Show the {count} in another category}}'**
  String payeesShowElsewhere(int count);

  /// A payee's Edit, in the red line of what is missing when Save is pressed with no name (a payee has to have one).
  ///
  /// In en, this message translates to:
  /// **'Type a name'**
  String get payeesNeedsName;

  /// Payees page, Edit: in place of the count while the words field is empty, and in red after Save with it empty.
  ///
  /// In en, this message translates to:
  /// **'Type how the bank writes it'**
  String get payeesNeedsWords;

  /// Payees page, Edit: in red after Save with no category chosen.
  ///
  /// In en, this message translates to:
  /// **'Pick a category'**
  String get payeesNeedsCategory;

  /// Payees page, Edit: in red after Save with no account ticked.
  ///
  /// In en, this message translates to:
  /// **'Pick an account'**
  String get payeesNeedsAccount;

  /// Payees page with nothing on it. The quoted words are the popup's button (ledgerAlwaysFile with count 0); "add a payee" is the button payeesAdd.
  ///
  /// In en, this message translates to:
  /// **'Nothing remembered yet. When you pick a row\'s category in the Ledger, tick “Remember this category for this payee” under it, or add a payee here.'**
  String get payeesEmpty;

  /// Payees page, column heading over each payee's category.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get payeesColumnFiled;

  /// Popup card after Delete on the Payees page; the payee is on the line under it. Also what Undo names.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get payeesDeleted;

  /// Popup card after payeesFileWaiting is clicked; the payee's beginning is on the line under it. Also what Undo names.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row filed under {category}} other{{count} rows filed under {category}}}'**
  String payeesFiled(int count, String category);

  /// Popup card after a payee is saved whose rows are money moved to or from another of the person's accounts (Payees page, Category list: "→ Khan Savings"). The payee is on the line under it. Also what Undo names.
  ///
  /// In en, this message translates to:
  /// **'Transfers with {account} remembered for next time'**
  String payeesTransferRemembered(String account);

  /// Button on a cash account's header, where Reconcile is on a bank account: opens the count (#119).
  ///
  /// In en, this message translates to:
  /// **'Count the cash…'**
  String get countButton;

  /// Heading of the count panel in a cash account's header.
  ///
  /// In en, this message translates to:
  /// **'Count the cash'**
  String get countTitle;

  /// Count panel: the label before the day the cash was counted.
  ///
  /// In en, this message translates to:
  /// **'Counted on'**
  String get countDate;

  /// Count panel: the label before the amount the person counted in the account (a wallet, a jar).
  ///
  /// In en, this message translates to:
  /// **'Cash counted'**
  String get countInWallet;

  /// Count panel: the label before the category the difference between the count and the rows goes to.
  ///
  /// In en, this message translates to:
  /// **'The difference'**
  String get countTheDifference;

  /// Count panel: what was counted is what the rows say.
  ///
  /// In en, this message translates to:
  /// **'Matches the rows'**
  String get countMatches;

  /// Count panel's button when there is no difference (or nothing typed yet).
  ///
  /// In en, this message translates to:
  /// **'Save the count'**
  String get countSave;

  /// Popup when Save is pressed in the count panel with no amount typed.
  ///
  /// In en, this message translates to:
  /// **'Type how much cash you counted'**
  String get countNeedsAmount;

  /// Register: the payee of the row a count made (its amount is the difference).
  ///
  /// In en, this message translates to:
  /// **'Cash count'**
  String get countRowPayee;

  /// Count panel: what the account's rows hold through the day, and what was counted.
  ///
  /// In en, this message translates to:
  /// **'The rows say {held}. You counted {counted}.'**
  String countRowsSay(String held, String counted);

  /// Count panel, before an amount is typed.
  ///
  /// In en, this message translates to:
  /// **'The rows say {held}.'**
  String countRowsSayOnly(String held);

  /// Count panel: the wallet holds less than the rows say (spending nobody typed).
  ///
  /// In en, this message translates to:
  /// **'{amount} less than the rows'**
  String countLess(String amount);

  /// Count panel: the wallet holds more than the rows say (a receipt typed twice, money in not typed).
  ///
  /// In en, this message translates to:
  /// **'{amount} more than the rows'**
  String countMore(String amount);

  /// Count panel's button: the difference, signed, goes to that category (Not categorized unless one was picked).
  ///
  /// In en, this message translates to:
  /// **'Put {amount} in {category} and save the count'**
  String countSaveWith(String amount, String category);

  /// Cash account header: the day of the last count; its amount is beside it. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'Counted on {date}'**
  String countHeaderCounted(String date);

  /// Register: under or after a count's row, what was counted that day.
  ///
  /// In en, this message translates to:
  /// **'counted {amount}'**
  String countRowCounted(String amount);

  /// Popup after a count is saved with a difference; also what Undo names.
  ///
  /// In en, this message translates to:
  /// **'{account} counted · {amount} to {category}'**
  String countSaved(String account, String amount, String category);

  /// Popup after a count is saved that matches; also what Undo names.
  ///
  /// In en, this message translates to:
  /// **'{account} counted · it matches the rows'**
  String countSavedMatch(String account);

  /// Count panel, on a cash account with no opening balance, when more was counted than the rows say: the extra becomes the account's opening balance, not a category's.
  ///
  /// In en, this message translates to:
  /// **'{amount} more than the rows: with no opening balance yet, this becomes it'**
  String countBecomesOpening(String amount);

  /// Count panel's button in that case.
  ///
  /// In en, this message translates to:
  /// **'Make {amount} the opening balance and save the count'**
  String countSaveOpening(String amount);

  /// Popup after such a count is saved; also what Undo names.
  ///
  /// In en, this message translates to:
  /// **'{account} counted · {amount} is its opening balance'**
  String countSavedOpening(String account, String amount);

  /// On the phone's count page, under how old the phone's copy is, when it is from an earlier day.
  ///
  /// In en, this message translates to:
  /// **'Your computer works the difference out again from its own rows when it takes the count in.'**
  String get phoneCountRechecked;

  /// Under a waiting count whose account was deleted, archived or made not cash on the computer.
  ///
  /// In en, this message translates to:
  /// **'This account isn’t a cash account on your computer now, so this count can’t go in.'**
  String get phoneCountCantGoIn;

  /// A count of cash made on the phone, in the list of what isn’t on the computer yet.
  ///
  /// In en, this message translates to:
  /// **'{account} counted'**
  String phoneCountedTitle(String account);

  /// Clause of the popup after a transfer was edited to a category (or to another account), after " · ": the transfer's other side was that account's row from its bank file, so it stays in that account as a row of its own, filed under Not categorized (#659).
  ///
  /// In en, this message translates to:
  /// **'{account}’s row from its bank file stays there, in Not categorized'**
  String ledgerKeptBankRow(String account);

  /// Clause of the popup after a row was made a transfer in its editor, after " · ": the other account's own bank file had brought the same money in, still in Not categorized, and that row became this transfer's other side instead of a second copy (#655).
  ///
  /// In en, this message translates to:
  /// **'It’s the other side of the row {account} already had'**
  String ledgerJoinedSide(String account);

  /// Clause of the popup after a bank file is brought in, after " · ": rows a payee says are money moved to another account, which became the other side of a row that account's own file had already brought in (instead of a second copy).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 is the other side of a row {account} already had} other{{count} are the other side of rows {account} already had}}'**
  String importJoined(int count, String account);

  /// Clause of the popup after a bank file is brought in: a transfer to another account was made, and that account already has a row of the same amount near the date filed under a category, which the app doesn't move. The popup's Show button opens that row. date is month.day.
  ///
  /// In en, this message translates to:
  /// **'{account} already has {amount} on {date} under {category}: it may be the same money'**
  String importTransferDoubt(
    String account,
    String amount,
    String date,
    String category,
  );

  /// The same as importTransferDoubt, when more than one such row was found. Show opens the first.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row in {account} may be the same money as a transfer} other{{count} rows in {account} may be the same money as transfers}}'**
  String importTransferDoubts(int count, String account);

  /// Popup card after payeesFileWaiting is clicked for a payee whose rows are money moved to or from another account: the rows that were in Not categorized are now transfers with it. Also what Undo names.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row is now a transfer with {account}} other{{count} rows are now transfers with {account}}}'**
  String payeesFiledTransfer(int count, String account);

  /// Popup card after Delete on the Payees page, for a payee whose rows were money moved to or from another account. Rows already in stay.
  ///
  /// In en, this message translates to:
  /// **'Deleted · transfers with {account} no longer remembered for next time'**
  String payeesDeletedTransfer(String account);

  /// Button on the popup after a payee is saved on the Payees page, or a row is saved with its Remember box ticked: files this period's rows of the payee still in Not categorized under its category.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{File the 1 still in Not categorized} other{File the {count} still in Not categorized}}'**
  String payeesFileWaiting(int count);

  /// Popup card when Save on the Payees page finds the words are another line's on one of the same accounts: that line's words and category. The Edit stays open.
  ///
  /// In en, this message translates to:
  /// **'«{payee}» is already in the list, with {category}'**
  String payeesAlreadyListed(String payee, String category);

  /// Payees page, Edit, after the count: how many of the rows that fit are in the chosen category already.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 already in {category}} other{{count} already in {category}}}'**
  String payeesAlreadyIn(int count, String category);

  /// Payees page, a line's category when that category is archived: imported rows of the payee aren't filed there and wait in Not categorized
  ///
  /// In en, this message translates to:
  /// **'{category} (archived: rows wait in Not categorized)'**
  String payeesCategoryArchived(String category);

  /// Payees page, a saved line's Accounts column when every account it held on was deleted
  ///
  /// In en, this message translates to:
  /// **'No account'**
  String get payeesNoAccount;

  /// Payees page, Edit's count line: rows of this payee in Not categorized that Save's offer won't file, because they're from an earlier period (owner, 2026-10-26: only this period's) or another line would file them
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more in Not categorized stays there} other{{count} more in Not categorized stay there}}'**
  String payeesWaitingStay(int count);

  /// Payees page, one line above the list: what a remembered payee does and when
  ///
  /// In en, this message translates to:
  /// **'A payee here fills its category when a row is typed with it, and files rows of it brought in from a bank file. Rows already in the ledger stay where they are.'**
  String get payeesWhatLinesDo;

  /// Payees page, in place of a category's name once the category was deleted.
  ///
  /// In en, this message translates to:
  /// **'A deleted category'**
  String get payeesCategoryGone;

  /// Payees page, Edit: the small label over the big field at the top, the name the ledger shows for this payee ("Nomin Supermarket" for the bank's "NOMIN HOS 0123").
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get payeesNameLabel;

  /// Payees page, Edit: shown in the name field while it is empty. A payee without a name keeps the bank's words on its rows.
  ///
  /// In en, this message translates to:
  /// **'Give it a name'**
  String get payeesNameHint;

  /// Payees page, Edit: label over the lines of spellings, one way of writing the payee per line.
  ///
  /// In en, this message translates to:
  /// **'How it\'s written'**
  String get payeesSpellingsLabel;

  /// Payees page, Edit: shown in the first spelling's field while a new payee has none yet.
  ///
  /// In en, this message translates to:
  /// **'What the bank writes, or a word in it'**
  String get payeesSpellingFirstHint;

  /// Payees page, Edit: shown in the empty line after the last spelling, where the next one is typed.
  ///
  /// In en, this message translates to:
  /// **'Or how you type it'**
  String get payeesSpellingHint;

  /// Payees page, Edit: the choice before a spelling's field. The row's payee or memo has the spelling anywhere in it. The owner's word.
  ///
  /// In en, this message translates to:
  /// **'contains'**
  String get payeesHowContains;

  /// Payees page, Edit: the choice before a spelling's field. The row's payee begins with the spelling.
  ///
  /// In en, this message translates to:
  /// **'starts with'**
  String get payeesHowStarts;

  /// Payees page, Edit: the choice before a spelling's field. The row's payee is the spelling and nothing more.
  ///
  /// In en, this message translates to:
  /// **'is exactly'**
  String get payeesHowExactly;

  /// Payees page, Edit: in the list of ways a spelling is looked for, the quiet line under 'contains', saying what it does (#488).
  ///
  /// In en, this message translates to:
  /// **'anywhere in the payee or memo'**
  String get payeesHowContainsSays;

  /// Payees page, Edit: the quiet line under 'starts with' in that list.
  ///
  /// In en, this message translates to:
  /// **'the payee begins with it, not the memo'**
  String get payeesHowStartsSays;

  /// Payees page, Edit: the quiet line under 'is exactly' in that list.
  ///
  /// In en, this message translates to:
  /// **'the payee is this, nothing more'**
  String get payeesHowExactlySays;

  /// Payees page, Edit: under a spelling whose rows are written more than one way, so a short word that also takes in another shop shows it (#488). {ways} is each way in «», joined by ' · '.
  ///
  /// In en, this message translates to:
  /// **'Its rows are written {count} ways: {ways}'**
  String payeesSpellingWays(int count, String ways);

  /// Payees page, Edit: as payeesSpellingWays, when there are more ways than are listed; {more} is how many are left out.
  ///
  /// In en, this message translates to:
  /// **'Its rows are written {count} ways: {ways} and {more} more'**
  String payeesSpellingWaysMore(int count, String ways, int more);

  /// Payees page, Edit: under a spelling looked for with 'starts with' or 'is exactly' that finds no row, when rows have the words later in their payee or in the memo (a TDB card row: 'POS 12345678: НОМИН') (#488).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{No row is written this way, but 1 has «{words}» further in. Contains would take it.} other{No row is written this way, but {count} have «{words}» further in. Contains would take them.}}'**
  String payeesSpellingFurther(int count, String words);

  /// Payees page, Edit: under a spelling looked for with 'starts with' or 'is exactly' that finds some rows, when contains would find {count} more (a TDB card row has the shop in its memo) (#488).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more has «{words}» further in. Contains would take it.} other{{count} more have «{words}» further in. Contains would take them.}}'**
  String payeesSpellingFurtherMore(int count, String words);

  /// Payees page, Edit: under a spelling looked for with 'is exactly' that finds no row, when 'starts with' would find {count} (#488).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{No row is just «{words}», but 1 starts with it. Starts with would take it.} other{No row is just «{words}», but {count} start with it. Starts with would take them.}}'**
  String payeesSpellingStartsAll(int count, String words);

  /// Payees page, Edit: under a spelling looked for with 'is exactly' that finds some rows, when 'starts with' would find {count} more (#488).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more starts with «{words}». Starts with would take it.} other{{count} more start with «{words}». Starts with would take them.}}'**
  String payeesSpellingStartsMore(int count, String words);

  /// Payees page, Edit: after a spelling's field, how many rows of the chosen accounts it finds, as it is typed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no row yet} =1{1 row} other{{count} rows}}'**
  String payeesSpellingRows(int count);

  /// Payees page, Edit: after a spelling's field, in red, when another payee on one of these accounts already goes by the same words. {category} is that payee's category.
  ///
  /// In en, this message translates to:
  /// **'already in the list, with {category}'**
  String payeesSpellingTaken(String category);

  /// Payees page, Edit: tooltip of the x at the end of a spelling's line.
  ///
  /// In en, this message translates to:
  /// **'Remove this spelling'**
  String get payeesRemoveSpelling;

  /// Payees page, Edit: label over the two drawn rows, payeesAsBankSends and payeesAsLedgerShows. "Next" because rows already in are not changed by Save.
  ///
  /// In en, this message translates to:
  /// **'The next one from the bank'**
  String get payeesNextFromBank;

  /// Payees page, Edit: small label in the first drawn row, the bank's own words.
  ///
  /// In en, this message translates to:
  /// **'As the bank sends it'**
  String get payeesAsBankSends;

  /// Payees page, Edit: small label in the second drawn row: the payee's name, the bank's words under it as the memo, and the category.
  ///
  /// In en, this message translates to:
  /// **'As your ledger shows it'**
  String get payeesAsLedgerShows;

  /// Payees page, Edit: how many rows of the chosen accounts any of the spellings finds. May be followed by payeesWaiting, payeesAlreadyIn and payeesElsewhere after a dot.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No row is written this way yet} =1{1 row so far is written this way} other{{count} rows so far are written this way}}'**
  String payeesFitsTotal(int count);

  /// Payees page, a closed line of a payee with no name: a spelling the row's payee has to be, nothing more. The «» stay.
  ///
  /// In en, this message translates to:
  /// **'is exactly «{name}»'**
  String payeesIsExactly(String name);

  /// The button in the popup after a payee with a name is saved, and in that payee's Edit while there are such rows: its rows already in the ledger that came from a bank file take the name too, each keeping the bank's words in its memo. One undo. {name} is the payee's name.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show «{name}» on the 1 row already in} other{Show «{name}» on the {count} rows already in}}'**
  String payeesShowName(int count, String name);

  /// The popup after payeesShowName was clicked.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row now shows «{name}»} other{{count} rows now show «{name}»}}'**
  String payeesNameShown(int count, String name);

  /// Heading over this computer’s version of a thing both computers changed.
  ///
  /// In en, this message translates to:
  /// **'This computer'**
  String get ledgerRowsThisComputer;

  /// The other computer’s name, when it isn’t known.
  ///
  /// In en, this message translates to:
  /// **'The other computer'**
  String get ledgerRowsOtherComputer;

  /// The other computer’s name, when it isn’t known, inside a sentence or on a button (Keep the other computer’s).
  ///
  /// In en, this message translates to:
  /// **'the other computer'**
  String get ledgerRowsOtherComputerInSentence;

  /// Button under one thing both computers changed: keep the version made on this computer.
  ///
  /// In en, this message translates to:
  /// **'Keep this computer’s'**
  String get ledgerRowsKeepHere;

  /// Button under one thing both computers changed: keep the version made on the other computer. {computer} is its name.
  ///
  /// In en, this message translates to:
  /// **'Keep {computer}’s'**
  String ledgerRowsKeepTheirs(String computer);

  /// Button in the question ledgerRowsTitle when the other computer deleted the transaction and this one changed it: delete it. {computer} is the other computer’s name.
  ///
  /// In en, this message translates to:
  /// **'Keep it deleted ({computer}’s)'**
  String ledgerRowsKeepDeletedTheirs(String computer);

  /// Button under one thing both computers changed: put it back as it was before either changed it.
  ///
  /// In en, this message translates to:
  /// **'Neither: as it was'**
  String get ledgerRowsKeepNeither;

  /// Heading over a category’s assigned amount both computers changed for one budget period. {date} is the period’s first day.
  ///
  /// In en, this message translates to:
  /// **'{category} · Assigned, period starting {date}'**
  String ledgerRowsAssigned(String category, String date);

  /// One version of a transaction in the question ledgerRowsTitle: it was deleted there.
  ///
  /// In en, this message translates to:
  /// **'Deleted'**
  String get ledgerRowsDeleted;

  /// Heading over a transaction in the question ledgerRowsTitle that has no payee.
  ///
  /// In en, this message translates to:
  /// **'No payee'**
  String get ledgerRowsNoPayee;

  /// Line under a thing both computers changed: what it said before either changed it. {what} is its amount and category.
  ///
  /// In en, this message translates to:
  /// **'As it was: {what}'**
  String ledgerRowsAsItWas(String what);

  /// Button on a transaction this computer deleted and the other changed, which stays in the ledger with the change: deletes it after all, on both computers.
  ///
  /// In en, this message translates to:
  /// **'Delete it anyway'**
  String get ledgerBothDeleteAnyway;

  /// Title of the question asked, with three or more computers on one ledger, about what two of them changed in a way that can’t both stand. {count} is how many.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One thing was changed on both computers} other{{count} things were changed on both computers}}'**
  String ledgerRowsTitle(int count);

  /// Under ledgerRowsTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose which to keep for each. Everything else comes in with your choices. The one you don’t keep is saved in Backups. Until you choose, this computer’s changes and your phone’s entries stay out of the folder.'**
  String get ledgerRowsBody;

  /// Button of the question ledgerRowsTitle: makes the choices and brings in everything else.
  ///
  /// In en, this message translates to:
  /// **'Save my choices'**
  String get ledgerRowsSave;

  /// Popup title when one transaction came from another computer and nothing else did. {payee} is its payee.
  ///
  /// In en, this message translates to:
  /// **'{payee} from {computer}'**
  String ledgerCombinedPayeeFrom(String payee, String computer);

  /// Popup title when one transaction and other changes came from another computer.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{payee} and 1 change from {computer}} other{{payee} and {count} changes from {computer}}}'**
  String ledgerCombinedPayeeMoreFrom(String payee, int count, String computer);

  /// Popup: one transaction came in from another computer that has no name yet.
  ///
  /// In en, this message translates to:
  /// **'{payee} from the other computer'**
  String ledgerCombinedPayee(String payee);

  /// Popup: one transaction and other changes came in from another computer that has no name yet.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{payee} and 1 change from the other computer} other{{payee} and {count} changes from the other computer}}'**
  String ledgerCombinedPayeeMore(String payee, int count);

  /// Register column header, shown only when the person turns it on in Settings
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get rowsColumnSource;

  /// Where a transaction came from: typed in the register on a computer, named
  ///
  /// In en, this message translates to:
  /// **'Entered on {computer}'**
  String sourceTypedOn(String computer);

  /// Where a transaction came from: typed, the computer not known
  ///
  /// In en, this message translates to:
  /// **'Entered'**
  String get sourceTyped;

  /// Where a transaction came from: a bank file, imported on a computer, named
  ///
  /// In en, this message translates to:
  /// **'Imported on {computer}'**
  String sourceImportedOn(String computer);

  /// Where a transaction came from: a bank file, the computer not known
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get sourceImported;

  /// Where a transaction came from: saved on a phone, named by the person
  ///
  /// In en, this message translates to:
  /// **'From {phone}'**
  String sourcePhone(String phone);

  /// Where a transaction came from: the only phone that has sent one
  ///
  /// In en, this message translates to:
  /// **'From your phone'**
  String get sourceYourPhone;

  /// Where a transaction came from: one of several phones, not yet named; id is the first four characters of its id
  ///
  /// In en, this message translates to:
  /// **'From phone {id}'**
  String sourcePhoneId(String id);

  /// Where a transaction came from: a payday or bill the app scheduled
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get sourceScheduled;

  /// Settings section title for the register’s own choices
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get settingsRegisterTitle;

  /// Settings switch: adds the Source column to the register
  ///
  /// In en, this message translates to:
  /// **'Show where each transaction came from'**
  String get settingsSourceColumn;

  /// Settings: the phones that have saved entries, to name each
  ///
  /// In en, this message translates to:
  /// **'Your phones'**
  String get settingsPhonesTitle;

  /// Settings: the label of the box where a phone is named; id is the first four characters of its id
  ///
  /// In en, this message translates to:
  /// **'Name for phone {id}'**
  String settingsPhoneName(String id);

  /// Settings: example in the box where a phone is named
  ///
  /// In en, this message translates to:
  /// **'For example, Pixel'**
  String get settingsPhoneNameHint;

  /// Where a transaction came from: typed on this computer
  ///
  /// In en, this message translates to:
  /// **'Entered locally'**
  String get sourceTypedHere;

  /// Where a transaction came from: a bank file imported on this computer
  ///
  /// In en, this message translates to:
  /// **'Imported locally'**
  String get sourceImportedHere;

  /// Where a transaction came from: typed on a computer that has no name yet
  ///
  /// In en, this message translates to:
  /// **'Entered on another computer'**
  String get sourceTypedElsewhere;

  /// Where a transaction came from: imported on a computer that has no name yet
  ///
  /// In en, this message translates to:
  /// **'Imported on another computer'**
  String get sourceImportedElsewhere;

  /// Settings: the computers that made transactions, to name each
  ///
  /// In en, this message translates to:
  /// **'Your computers'**
  String get settingsComputersTitle;

  /// Settings: the label of the box where this computer is named
  ///
  /// In en, this message translates to:
  /// **'Name for this computer'**
  String get settingsComputerThis;

  /// Settings: the label of the box where another computer is named; id is the first four characters of its id
  ///
  /// In en, this message translates to:
  /// **'Name for computer {id}'**
  String settingsComputerName(String id);

  /// On a scheduled bill, a row already in that may have paid it, asked: date like 10.13, payee, amount like −₮40,000.00. Yes and No follow.
  ///
  /// In en, this message translates to:
  /// **'Paid on {date}? {payee}, {amount}'**
  String rowsPaidOnAsk(String date, String payee, String amount);

  /// As rowsPaidOnAsk, when the row is in another account than the bill: account like Golomt.
  ///
  /// In en, this message translates to:
  /// **'Paid on {date}? {payee}, {amount}, from {account}'**
  String rowsPaidOnAskFrom(
    String date,
    String payee,
    String amount,
    String account,
  );

  /// Answer to rowsPaidOnAsk: that row paid this bill.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get rowsPaidYes;

  /// Answer to rowsPaidOnAsk: that row is something else; the bill stays.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get rowsPaidNo;

  /// Category column of a transfer that came in from another budget's account (the business pays the household, say): in this budget it counts as Income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get rowsBetweenBudgetsIncome;

  /// Category chip of a transfer into another budget's account, seen from the account it left, before a category is picked: it is spent in this budget with no category yet. A click picks one.
  ///
  /// In en, this message translates to:
  /// **'Not categorized'**
  String get rowsBetweenBudgetsNotCategorized;

  /// In the Category list of money exchanged into another currency, on the side it left, once a category is picked (#497): picking this counts the money as Exchanged on Budget again, not as spent from a category.
  ///
  /// In en, this message translates to:
  /// **'Not from a category'**
  String get rowsExchangeNoCategory;

  /// Toast after 'Not from a category' is picked on an exchange row (#497): Budget counts the money as Exchanged again. 'Exchanged' is the Budget sum's own word (planSumExchanged).
  ///
  /// In en, this message translates to:
  /// **'Counted as Exchanged'**
  String get ledgerExchangedNoCategory;

  /// On a row that was taken as a bill paid: it wasn't; the bill comes back as still to pay.
  ///
  /// In en, this message translates to:
  /// **'Not this payment'**
  String get rowsNotThisBill;

  /// On a split row taken to have paid a recurring payment in this category: it hadn't. One button for each.
  ///
  /// In en, this message translates to:
  /// **'Not the {name} payment'**
  String rowsNotThePayment(String name);

  /// On a scheduled bill from the Budget page, in place of Delete: this one won't come, and its money stays for the next.
  ///
  /// In en, this message translates to:
  /// **'No payment this time'**
  String get rowsNoBillThisTime;

  /// Window title when a row in a bill's category might be that bill: name like Mobicom.
  ///
  /// In en, this message translates to:
  /// **'Was this the {name} payment?'**
  String billAskTitle(String name);

  /// In the window: the row, like Mobicom ₮40,000 from Golomt on 10.13.
  ///
  /// In en, this message translates to:
  /// **'You paid {payee} {amount} from {account} on {date}.'**
  String billAskPaidFrom(
    String payee,
    String amount,
    String account,
    String date,
  );

  /// As billAskPaidFrom, when the row is in the bill's own account.
  ///
  /// In en, this message translates to:
  /// **'You paid {payee} {amount} on {date}.'**
  String billAskPaid(String payee, String amount, String date);

  /// In the window: the bill, like ₮41,500 due 10.15.
  ///
  /// In en, this message translates to:
  /// **'The payment is {amount}, due {date}.'**
  String billAskBill(String amount, String date);

  /// In the window, when the row is for much more than the bill.
  ///
  /// In en, this message translates to:
  /// **'That\'s {more} more than the payment. All of it comes out of {category}.'**
  String billAskMore(String more, String category);

  /// Window button: the row paid the bill.
  ///
  /// In en, this message translates to:
  /// **'Yes, it\'s paid'**
  String get billAskYes;

  /// Window button: the row is something else; the bill stays.
  ///
  /// In en, this message translates to:
  /// **'No, something else'**
  String get billAskNo;

  /// Window title when the row is for part of the bill: rest like ₮21,500.
  ///
  /// In en, this message translates to:
  /// **'Is {rest} still to pay?'**
  String billRestTitle(String rest);

  /// In the part-paid window: amount like ₮20,000, bill like ₮41,500, name like Mobicom.
  ///
  /// In en, this message translates to:
  /// **'You paid {amount} of the {bill} {name} payment.'**
  String billRestPaid(String amount, String bill, String name);

  /// Part-paid window: the rest stays scheduled on the bill's date.
  ///
  /// In en, this message translates to:
  /// **'Yes, pay the rest by {date}'**
  String billRestYes(String date);

  /// Part-paid window: it came in lower; nothing more is owed.
  ///
  /// In en, this message translates to:
  /// **'No, it\'s all paid'**
  String get billRestNo;

  /// Window title when one row is two or three bills' worth.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{Did this cover {count} {name} payments?}}'**
  String billSeveralTitle(int count, String name);

  /// In the several-bills window: the row.
  ///
  /// In en, this message translates to:
  /// **'You paid {amount} on {date}.'**
  String billSeveralPaid(String amount, String date);

  /// In the several-bills window, for two bills.
  ///
  /// In en, this message translates to:
  /// **'The payments due {first} and {second} are {each} each.'**
  String billSeveralBills2(String first, String second, String each);

  /// In the several-bills window, for three bills.
  ///
  /// In en, this message translates to:
  /// **'The payments due {first}, {second} and {third} are {each} each.'**
  String billSeveralBills3(
    String first,
    String second,
    String third,
    String each,
  );

  /// Several-bills window: the row paid them all.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =2{Yes, both payments} other{Yes, all {count} payments}}'**
  String billSeveralYes(int count);

  /// Several-bills window: it paid only this bill.
  ///
  /// In en, this message translates to:
  /// **'Only one payment'**
  String get billSeveralOne;

  /// Toast: a bill was paid by a row already in; date of the next one.
  ///
  /// In en, this message translates to:
  /// **'{name} paid. Next due {date}.'**
  String ledgerBillPaidNext(String name, String date);

  /// Toast: a bill was paid by a row already in, with nothing after it.
  ///
  /// In en, this message translates to:
  /// **'{name} paid.'**
  String ledgerBillPaidOnly(String name);

  /// Toast: one row paid two or three bills.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{{count} {name} payments made. Next due {date}.}}'**
  String ledgerBillsPaidNext(int count, String name, String date);

  /// Toast: one split row, or one save, paid two recurring payments, named.
  ///
  /// In en, this message translates to:
  /// **'{first} and {second} payments made.'**
  String ledgerTwoBillsPaid(String first, String second);

  /// Toast: part of a bill was paid; the rest stays scheduled.
  ///
  /// In en, this message translates to:
  /// **'{name}: {rest} still to pay, due {date}.'**
  String ledgerBillRest(String name, String rest, String date);

  /// Toast after No or Not this bill: the bill stays to pay.
  ///
  /// In en, this message translates to:
  /// **'Not the {name} payment. It\'s still due {date}.'**
  String ledgerNotTheBill(String name, String date);

  /// Toast after Not this payment when nothing is to pay again: the rest of that payment was already confirmed on its own row, or won't come, or the plan has no such payment any more.
  ///
  /// In en, this message translates to:
  /// **'Not the {name} payment.'**
  String ledgerNotTheBillOnly(String name);

  /// Toast after No bill this time.
  ///
  /// In en, this message translates to:
  /// **'No {name} payment on {date}. Its {amount} stays for the one due {next}.'**
  String ledgerNoBill(String name, String date, String amount, String next);

  /// As ledgerNoBill, when no bill comes after it.
  ///
  /// In en, this message translates to:
  /// **'No {name} payment on {date}.'**
  String ledgerNoBillLast(String name, String date);

  /// Toast after a bill is skipped when no money was set aside for it.
  ///
  /// In en, this message translates to:
  /// **'No {name} payment on {date}. The next one is due {next}.'**
  String ledgerNoBillNext(String name, String date, String next);

  /// Toast after Bring it back on a skipped bill.
  ///
  /// In en, this message translates to:
  /// **'The {name} payment on {date} is back.'**
  String ledgerBillBack(String name, String date);

  /// On a bill's Budget line: a skipped bill in this period.
  ///
  /// In en, this message translates to:
  /// **'No payment on {date}'**
  String planNoBillOn(String date);

  /// On a card's or loan's Budget line: a skipped payment in this period. The balance stays owing.
  ///
  /// In en, this message translates to:
  /// **'No payment on {date}. The balance is still owed'**
  String planNoPaymentOn(String date);

  /// Toast after a card's or loan's payment is skipped.
  ///
  /// In en, this message translates to:
  /// **'No {name} payment on {date}. The balance is still owed. The next one is due {next}.'**
  String ledgerNoPaymentNext(String name, String date, String next);

  /// As ledgerNoPaymentNext, when no payment comes after it.
  ///
  /// In en, this message translates to:
  /// **'No {name} payment on {date}. The balance is still owed.'**
  String ledgerNoPaymentLast(String name, String date);

  /// The one spot on a bill's Budget row (#365): this period's bill is past its date and not paid.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get planBillLate;

  /// The one spot on a bill's Budget row (#365): this period's bill won't come.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get planBillSkipped;

  /// In a bill's Edit (#365): the label of a switch for each of this period's bills.
  ///
  /// In en, this message translates to:
  /// **'Payments in this period'**
  String get planBillsHere;

  /// In a loan's or card's Edit (#365): the label of a switch for each of this period's payments.
  ///
  /// In en, this message translates to:
  /// **'Payments in this period'**
  String get planPaymentsHere;

  /// In a bill's Edit: a switch, on while that bill is expected, off to skip it.
  ///
  /// In en, this message translates to:
  /// **'Payment on {date}'**
  String planBillComes(String date);

  /// In a loan's or card's Edit: a switch, on while that payment is expected, off to skip it.
  ///
  /// In en, this message translates to:
  /// **'Payment on {date}'**
  String planPaymentComes(String date);

  /// Added to a toast after rows were filed under another category at once: the recurring payments they had paid (three or more) are to pay again. One or two are named with ledgerNotTheBill instead.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment is still due.} other{{count} payments are still due.}}'**
  String ledgerBillsStillDue(int count);

  /// Added to a toast after several rows of one recurring payment were filed under another category at once, after 'Not the Internet payment. It's still due 12.05.': only that latest payment is to pay again, and the ones before it are left as paid.
  ///
  /// In en, this message translates to:
  /// **'Earlier payments stay paid.'**
  String get ledgerEarlierStayPaid;

  /// Popup after the phone's rows or a bank file: that many bills they paid.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment made.} other{{count} payments made.}}'**
  String ledgerBillsPaidCount(int count);

  /// Popup after the phone's rows or a bank file: rows that may pay a bill but need an answer. Show opens the first.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment to check.} other{{count} payments to check.}}'**
  String ledgerBillsToCheck(int count);

  /// Under the forecast: bills a row may have paid, still counted. Show opens the first.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{A payment may already be made. It\'s counted until you say yes.} other{{count} payments may already be made. They\'re counted until you say yes.}}'**
  String forecastMaybePaid(int count);

  /// Budget page, the box that moves money between categories: label of the side the money comes from
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get planMoveFrom;

  /// Budget page, move box: label of the side the money goes to
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get planMoveTo;

  /// Budget page, move box: label of the amount field
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get planMoveAmount;

  /// Budget page, move box: what a category in the list has left
  ///
  /// In en, this message translates to:
  /// **'{amount} left'**
  String planMoveLeft(String amount);

  /// Budget page, move box: a category in the list that is below zero, by how much
  ///
  /// In en, this message translates to:
  /// **'{amount} overspent'**
  String planMoveOverspent(String amount);

  /// Budget page, move box: the button that moves the money
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get planMoveButton;

  /// Budget page, move box: Move was clicked with no amount
  ///
  /// In en, this message translates to:
  /// **'Enter an amount'**
  String get planMoveEnterAmount;

  /// Budget page, move box: the amount is more than the category it comes from has left (it still moves)
  ///
  /// In en, this message translates to:
  /// **'{category} has {left} left. After this, it will be {short} overspent.'**
  String planMoveWarn(String category, String left, String short);

  /// Budget page, move box: the category the money comes from is already below zero (it still moves)
  ///
  /// In en, this message translates to:
  /// **'{category} is {over} overspent. After this, it will be {short} overspent.'**
  String planMoveWarnOver(String category, String over, String short);

  /// Budget page, move box: more is taken from Not assigned than it holds (it still moves)
  ///
  /// In en, this message translates to:
  /// **'Only {amount} is left to assign. After this, you will have assigned {over} too much.'**
  String planMoveWarnNotAssigned(String amount, String over);

  /// Toast after moving money from one category to another
  ///
  /// In en, this message translates to:
  /// **'Moved {amount} from {from} to {to}'**
  String planMoved(String amount, String from, String to);

  /// Undo history label for moving money between two categories
  ///
  /// In en, this message translates to:
  /// **'Move {amount} from {from} to {to}'**
  String planMoveUndo(String amount, String from, String to);

  /// Toast after moving money from Not assigned into a category
  ///
  /// In en, this message translates to:
  /// **'Assigned {amount} more to {category}'**
  String planMovedMore(String amount, String category);

  /// Toast after moving money from a category to Not assigned
  ///
  /// In en, this message translates to:
  /// **'Moved {amount} from {category} back to Left to assign'**
  String planMovedBack(String amount, String category);

  /// Undo history label for moving money from a category to Not assigned
  ///
  /// In en, this message translates to:
  /// **'Move {amount} from {category} back to Left to assign'**
  String planMoveBackUndo(String amount, String category);

  /// Budget page: tooltip on a category's Left when it holds money
  ///
  /// In en, this message translates to:
  /// **'Click to move this money to another category'**
  String get planMoveOutTip;

  /// Budget page: tooltip on a category's Left at zero or below
  ///
  /// In en, this message translates to:
  /// **'Click to move money in from another category'**
  String get planMoveInTip;

  /// Budget page, the list under a row that moves money (#764): one of two choices after the heading Move money. Chosen, the list below is where the money comes from. {category} is the row's category, like Rent.
  ///
  /// In en, this message translates to:
  /// **'Into {category}'**
  String planMoveInto(String category);

  /// Budget page, the list under a row that moves money (#764): the other of two choices after the heading Move money. Chosen, the list below is where the money goes. {category} is the row's category, like Fun money.
  ///
  /// In en, this message translates to:
  /// **'Out of {category}'**
  String planMoveOutOf(String category);

  /// Budget page, the list under a row that moves money (#764): at the end of a category's line, what that category will have left once this line is clicked. Lower case: it follows the category's name and what it has now.
  ///
  /// In en, this message translates to:
  /// **'then {amount} left'**
  String planMoveThenLeft(String amount);

  /// Budget page, the list under a row that moves money (#764): at the end of a category's line, when clicking it would take more than the category has, or leave it still short. The move still goes ahead.
  ///
  /// In en, this message translates to:
  /// **'then {amount} overspent'**
  String planMoveThenOverspent(String amount);

  /// Budget page, the list under a row that moves money (#764): at the end of the Not assigned line, what will be not assigned once this line is clicked.
  ///
  /// In en, this message translates to:
  /// **'then {amount} left to assign'**
  String planMoveThenNotAssigned(String amount);

  /// Budget page, the list under a row that moves money (#764): at the end of the Not assigned line, when clicking it would assign more than there is. The move still goes ahead. The words match the page's Assigned too much row.
  ///
  /// In en, this message translates to:
  /// **'then {amount} assigned too much'**
  String planMoveThenTooMuch(String amount);

  /// Budget page, the list under a row that moves money out (#764): after the name of a category whose plan's part for this period isn't assigned yet. Clicking the line moves that much to it.
  ///
  /// In en, this message translates to:
  /// **'needs {amount}'**
  String planMoveNeeds(String amount);

  /// Budget page, the list under a row that moves money out (#764): like planMoveNeeds, when no amount is typed and the row has less than the category needs, so a click moves only {amount}. A click that moves money says how much first.
  ///
  /// In en, this message translates to:
  /// **'needs {need}, a click moves {amount}'**
  String planMoveNeedsGets(String need, String amount);

  /// Budget page, the list under a row that moves money in (#764): on the line of a payment being saved for, what taking this money leaves ready of the whole payment, e.g. 'then ₮1,492,000 of ₮1,500,000 set aside'. Lower case: it follows the line's amount.
  ///
  /// In en, this message translates to:
  /// **'then {ready} of {amount} set aside'**
  String planMoveThenReady(String ready, String amount);

  /// Budget page, the list under a row that moves money out (#764): under the amount, when the row is a payment being saved for and the move leaves less than the whole payment ready. The move still goes through.
  ///
  /// In en, this message translates to:
  /// **'After this, {category} will have {ready} of {amount} set aside.'**
  String planMoveWarnReady(String category, String ready, String amount);

  /// Budget page, on a recurring payment's row (#764): the payment's date has gone by and no row for it is in the ledger. Lower case: it follows the payment's amount on the row, as 'paid 12.05' does.
  ///
  /// In en, this message translates to:
  /// **'not paid yet'**
  String get planNotPaidYet;

  /// Budget page, the list under an overspent row that moves money in (#764), on the Not assigned line: what was overspent was already taken off Not assigned when it was spent, so covering it leaves Not assigned at {amount}. {covered} is the amount being moved. Lower case: it follows the line's amount.
  ///
  /// In en, this message translates to:
  /// **'stays {amount}: this {covered} came off when it was spent'**
  String planMoveStaysNotAssigned(String amount, String covered);

  /// Like planMoveStaysNotAssigned, when more is moved than the row is overspent: only the rest comes off Not assigned, which will read {amount}. {covered} is what the row was overspent.
  ///
  /// In en, this message translates to:
  /// **'then {amount} left to assign: {covered} of it came off when it was spent'**
  String planMoveThenNotAssignedPart(String amount, String covered);

  /// Budget page, the list under a row that moves money out (#764): the small heading over the categories that are overspent or whose plan's part isn't in, listed first.
  ///
  /// In en, this message translates to:
  /// **'Needs money'**
  String get planMoveNeedsHeading;

  /// Budget page: at the end of the words on the row the pointer is on, and the heading of the list it opens under the row (#764), which moves money into or out of the category
  ///
  /// In en, this message translates to:
  /// **'Move money'**
  String get planMoveMoney;

  /// Budget page, move box: turns it around, so From and To change places
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get planMoveSwap;

  /// Category Edit, under Set aside each month: label of the field for one month's own amount. month is a month's name.
  ///
  /// In en, this message translates to:
  /// **'Just for {month}'**
  String planOnceMonth(String month);

  /// Category Edit: label of the field for one pay period's own amount. date is the day that pay period starts.
  ///
  /// In en, this message translates to:
  /// **'Just for the pay period from {date}'**
  String planOncePay(String date);

  /// Category Edit, beside Just for {month}: button; the plan asks for nothing that month.
  ///
  /// In en, this message translates to:
  /// **'Skip {month}'**
  String planSkipMonth(String month);

  /// Category Edit, beside Just for the pay period: button; the plan asks for nothing that pay period.
  ///
  /// In en, this message translates to:
  /// **'Skip this pay period'**
  String get planSkipPay;

  /// Category Edit, beside Just for {month}: what the plan asks for again the month after. next is that month's name.
  ///
  /// In en, this message translates to:
  /// **'Back to {amount} in {next}.'**
  String planOnceBackMonth(String amount, String next);

  /// Category Edit, beside Just for {month} when it's skipped.
  ///
  /// In en, this message translates to:
  /// **'Nothing set aside in {month}. Back to {amount} in {next}.'**
  String planOnceSkippedMonth(String month, String amount, String next);

  /// Category Edit, beside Just for the pay period: what the plan asks for again from the next pay period. date is when it starts.
  ///
  /// In en, this message translates to:
  /// **'Back to {amount} from {date}.'**
  String planOnceBackPay(String amount, String date);

  /// Category Edit, beside Just for the pay period when it's skipped.
  ///
  /// In en, this message translates to:
  /// **'Nothing set aside that pay period. Back to {amount} from {date}.'**
  String planOnceSkippedPay(String amount, String date);

  /// Budget page, the line under a category's name: this month has its own amount.
  ///
  /// In en, this message translates to:
  /// **'{amount} in {month} only, then {usual} a month'**
  String planOnceMonthLine(String amount, String month, String usual);

  /// Budget page, the line under a category's name: this pay period has its own amount.
  ///
  /// In en, this message translates to:
  /// **'{amount} this pay period only, then {usual} each pay period'**
  String planOncePayLine(String amount, String usual);

  /// Budget page, the line under a category's name: this month is skipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped in {month}, then {usual} a month'**
  String planSkippedMonth(String month, String usual);

  /// Budget page, the line under a category's name: this pay period is skipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped this pay period, then {usual} each pay period'**
  String planSkippedPay(String usual);

  /// Category Edit: label of the dropdown for the heading the category sits under on the Budget page.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get planGroup;

  /// Category Edit, Group dropdown: first item; a field to type the new group's name.
  ///
  /// In en, this message translates to:
  /// **'New group…'**
  String get planNewGroup;

  /// Category Edit, Group dropdown: the category sits under no heading.
  ///
  /// In en, this message translates to:
  /// **'No group'**
  String get planNoGroup;

  /// Category Edit: hint in the field for a new group's name.
  ///
  /// In en, this message translates to:
  /// **'Group name'**
  String get planGroupName;

  /// Category Edit: label of the field for what the person wants to remember about the category; shown under its name on Budget.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get planNote;

  /// Budget page, the Total row under the categories, beside the Assigned total (#762): a link; takes every amount assigned this month back to Not assigned, after a window that says what it does.
  ///
  /// In en, this message translates to:
  /// **'Clear {month}’s Assigned…'**
  String planClearMonth(String month);

  /// Budget page, the Total row: the same link by pay period.
  ///
  /// In en, this message translates to:
  /// **'Clear this pay period’s Assigned…'**
  String get planClearPay;

  /// Window title before clearing a month's Assigned.
  ///
  /// In en, this message translates to:
  /// **'Clear {month}’s Assigned?'**
  String planClearMonthTitle(String month);

  /// Window title before clearing a pay period's Assigned.
  ///
  /// In en, this message translates to:
  /// **'Clear this pay period’s Assigned?'**
  String get planClearPayTitle;

  /// Window before clearing: how much goes back, from how many categories.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{amount} comes out of 1 category.} other{{amount} comes out of {count} categories.}}'**
  String planClearBody(String amount, int count);

  /// Window before clearing a month: over the list of categories that would go below zero, each with its shortfall.
  ///
  /// In en, this message translates to:
  /// **'What’s spent stays spent, so these end {month} short:'**
  String planClearShortMonth(String month);

  /// Window before clearing a pay period: over the list of categories that would go below zero.
  ///
  /// In en, this message translates to:
  /// **'What’s spent stays spent, so these end this pay period short:'**
  String get planClearShortPay;

  /// Window before clearing: after the first six short categories.
  ///
  /// In en, this message translates to:
  /// **'and {count} more'**
  String planClearMore(int count);

  /// Window before clearing: the button that does it.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get planClear;

  /// Popup and undo label after clearing a month's Assigned.
  ///
  /// In en, this message translates to:
  /// **'Cleared {month}’s Assigned · {amount}'**
  String planClearedMonth(String month, String amount);

  /// Popup and undo label after clearing a pay period's Assigned.
  ///
  /// In en, this message translates to:
  /// **'Cleared this pay period’s Assigned · {amount}'**
  String planClearedPay(String amount);

  /// Category Edit, after the line beside Just for {month}: the cap cuts that month's amount.
  ///
  /// In en, this message translates to:
  /// **'Up to {cap} holds {month} to {amount}.'**
  String planOnceCappedMonth(String cap, String month, String amount);

  /// Category Edit: the cap cuts that pay period's amount.
  ///
  /// In en, this message translates to:
  /// **'Up to {cap} holds that pay period to {amount}.'**
  String planOnceCappedPay(String cap, String amount);

  /// Category Edit, beside Just for {month}: button; empties it, so the plan's own amount is asked for.
  ///
  /// In en, this message translates to:
  /// **'Use {amount}'**
  String planOnceUsual(String amount);

  /// Window before clearing: none of it was covering spending.
  ///
  /// In en, this message translates to:
  /// **'It all goes back to Left to assign.'**
  String get planClearBack;

  /// Window before clearing: only part comes back to Not assigned, because overspent categories' Assigned was covering their spending.
  ///
  /// In en, this message translates to:
  /// **'Left to assign goes up {freed}; {covering} was covering what was already spent.'**
  String planClearPart(String freed, String covering);

  /// Window before clearing an earlier month: today's month loses what carried into it. month is today's month.
  ///
  /// In en, this message translates to:
  /// **'What carried into {month} goes too: its categories end {month} with {amount} less.'**
  String planClearLaterMonth(String month, String amount);

  /// Window before clearing an earlier pay period.
  ///
  /// In en, this message translates to:
  /// **'What carried into this pay period goes too: its categories end it with {amount} less.'**
  String planClearLaterPay(String amount);

  /// Window before clearing: a category already short, from what it is now to what it would be.
  ///
  /// In en, this message translates to:
  /// **'{before} → {after}'**
  String planClearFromTo(String before, String after);

  /// Window before clearing: over the bills due this period, not paid yet, whose money goes.
  ///
  /// In en, this message translates to:
  /// **'These recurring payments lose what was set aside for them:'**
  String get planClearBills;

  /// Window before clearing: the Safety net's Assigned this period isn't cleared.
  ///
  /// In en, this message translates to:
  /// **'The Safety net keeps its {amount}.'**
  String planClearSafetyNet(String amount);

  /// Phone, across the top after the demo key: the figures are invented and nothing typed is kept.
  ///
  /// In en, this message translates to:
  /// **'Made-up figures for a look around. Nothing here is saved.'**
  String get phoneDemoNote;

  /// Savings page, step 2: how many cards and loans are paid off, and what is still owed
  ///
  /// In en, this message translates to:
  /// **'{paid} of {all} debts paid off · {left} to go'**
  String planDebtsPaidOff(int paid, int all, String left);

  /// Savings page: under the debt being paid extra on (and the house loan), what is paid off of the most it owed
  ///
  /// In en, this message translates to:
  /// **'{paid} of {most} paid off'**
  String planPaidOffOf(String paid, String most);

  /// Savings page, step 2: link under a debt with no monthly payment; opens a field
  ///
  /// In en, this message translates to:
  /// **'Add what you pay a month'**
  String get planPayAdd;

  /// Savings page, step 2: under a debt, the monthly payment the person typed
  ///
  /// In en, this message translates to:
  /// **'Pays {amount} a month'**
  String planPays(String amount);

  /// Savings page, step 2: under a debt, the monthly payment planned on Budget for the category its payments come out of
  ///
  /// In en, this message translates to:
  /// **'Pays {amount} a month, from {category}'**
  String planPaysFrom(String amount, String category);

  /// Savings page, step 2: beside the monthly payment field, the average paid in over the last three months
  ///
  /// In en, this message translates to:
  /// **'Lately about {amount} a month went into it.'**
  String planPayLately(String amount);

  /// Savings page, step 2: button that saves the recent average as the monthly payment
  ///
  /// In en, this message translates to:
  /// **'Use {amount}'**
  String planPayUse(String amount);

  /// Savings page: beside an amount field that holds a saved amount
  ///
  /// In en, this message translates to:
  /// **'Leave it empty to remove it.'**
  String get planPayEmptyToRemove;

  /// Savings page: under an amount field when what is typed is not an amount above zero
  ///
  /// In en, this message translates to:
  /// **'Type an amount, like 150,000.'**
  String get planPayWrong;

  /// Popup and undo label after a debt's monthly payment is saved
  ///
  /// In en, this message translates to:
  /// **'{name} pays {amount} a month'**
  String planPaySet(String name, String amount);

  /// Undo label after a debt's typed monthly payment is removed
  ///
  /// In en, this message translates to:
  /// **'Monthly payment taken off {name}'**
  String planPayRemoved(String name);

  /// Savings page, step 2: a debt first in the list (or the only one) whose monthly payment equals its interest
  ///
  /// In en, this message translates to:
  /// **'{amount} a month only covers its interest.'**
  String planPayOnlyInterest(String amount);

  /// Savings page, step 2: label before the extra amount that goes to debts each month
  ///
  /// In en, this message translates to:
  /// **'Extra each month, on top of the payments'**
  String get planExtraLabel;

  /// Savings page, step 2: the extra amount button when there is none; opens a field
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get planExtraNone;

  /// Savings page, step 2: beside the extra field when it holds an amount
  ///
  /// In en, this message translates to:
  /// **'Leave it empty for none.'**
  String get planExtraEmptyToRemove;

  /// Popup and undo label after the extra each month is saved
  ///
  /// In en, this message translates to:
  /// **'Extra each month: {amount}'**
  String planExtraSet(String amount);

  /// Popup and undo label after the extra each month is removed
  ///
  /// In en, this message translates to:
  /// **'No extra each month'**
  String get planExtraRemoved;

  /// Savings page, step 2: while a debt has no monthly payment; names is a list
  ///
  /// In en, this message translates to:
  /// **'To see when it’s all paid off, add what you pay a month on {names}.'**
  String planPlanNeedsPay(String names);

  /// Savings page, step 2: the snowball, paying the smallest balance off first
  ///
  /// In en, this message translates to:
  /// **'Smallest first'**
  String get planMethodSmallest;

  /// Savings page, step 2: the avalanche, paying the highest interest rate off first
  ///
  /// In en, this message translates to:
  /// **'Highest rate first'**
  String get planMethodRate;

  /// Undo label after smallest first is picked
  ///
  /// In en, this message translates to:
  /// **'Paying off smallest first'**
  String get planMethodSmallestUndo;

  /// Undo label after highest rate first is picked
  ///
  /// In en, this message translates to:
  /// **'Paying off highest rate first'**
  String get planMethodRateUndo;

  /// Savings page, step 2: on a method's card, when every debt is paid off; month is e.g. June 2028
  ///
  /// In en, this message translates to:
  /// **'Everything paid off in {month}'**
  String planPlanDone(String month);

  /// Savings page, step 2: on a method's card, the interest paid on the way
  ///
  /// In en, this message translates to:
  /// **'About {amount} in interest'**
  String planPlanInterest(String amount);

  /// Savings page, step 2: on a method's card, the debt paid off first and when
  ///
  /// In en, this message translates to:
  /// **'First paid off: {name}, {month}'**
  String planPlanFirst(String name, String month);

  /// Savings page, step 2: when the payments never get ahead of the interest
  ///
  /// In en, this message translates to:
  /// **'Not paid off within 30 years at these payments'**
  String get planPlanNever;

  /// Savings page, step 2: when both ways come out the same
  ///
  /// In en, this message translates to:
  /// **'Everything paid off in {month}, with about {amount} in interest.'**
  String planPlanOne(String month, String amount);

  /// Savings page, step 2: when both ways come out the same and no debt has a rate
  ///
  /// In en, this message translates to:
  /// **'Everything paid off in {month}.'**
  String planPlanOneNoInterest(String month);

  /// Savings page, step 2: fewer than two debts have a rate, so there is nothing to compare
  ///
  /// In en, this message translates to:
  /// **'Add each debt’s rate to compare paying the highest rate first.'**
  String get planPlanNeedRates;

  /// Savings page, step 2: under the two ways, when a debt was picked by hand with Pay extra on this one
  ///
  /// In en, this message translates to:
  /// **'You picked {name} to pay extra on first, so neither way is marked. Click one to follow it instead.'**
  String planPlanPicked(String name);

  /// Phone's Savings tab, step 2: under Extra each month, the button that opens smallest first and highest rate first side by side on a page
  ///
  /// In en, this message translates to:
  /// **'Compare the two ways'**
  String get phoneCompareWays;

  /// Phone's Savings tab, step 2's two ways: when a debt was picked by hand with Pay extra on this one (the computer's says Click)
  ///
  /// In en, this message translates to:
  /// **'You picked {name} to pay extra on first, so neither way is marked. Tap one to follow it instead.'**
  String phonePlanPicked(String name);

  /// Savings page, step 2: some debts have no rate and are counted as costing nothing
  ///
  /// In en, this message translates to:
  /// **'No rate on {names}, so the dates may come too early.'**
  String planPlanNoRate(String names);

  /// Savings page, step 2: under the payoff, what it assumes
  ///
  /// In en, this message translates to:
  /// **'If you keep paying these amounts and add nothing new to the cards.'**
  String get planPlanAssume;

  /// Savings page, step 2: the difference between the two ways
  ///
  /// In en, this message translates to:
  /// **'Highest rate first saves about {amount} in interest.'**
  String planRateSaves(String amount);

  /// Savings page, step 2: the difference between the two ways
  ///
  /// In en, this message translates to:
  /// **'Smallest first saves about {amount} in interest.'**
  String planSmallestSaves(String amount);

  /// Savings page, step 2: the difference between the two ways
  ///
  /// In en, this message translates to:
  /// **'Both end the same month.'**
  String get planBothEndSame;

  /// Savings page, step 2: the difference between the two ways
  ///
  /// In en, this message translates to:
  /// **'Highest rate first ends {months, plural, =1{a month} other{{months} months}} sooner.'**
  String planRateEndsSooner(int months);

  /// Savings page, step 2: the difference between the two ways
  ///
  /// In en, this message translates to:
  /// **'Smallest first ends {months, plural, =1{a month} other{{months} months}} sooner.'**
  String planSmallestEndsSooner(int months);

  /// Savings page, step 2: the difference between the two ways
  ///
  /// In en, this message translates to:
  /// **'Smallest first clears your first debt {months, plural, =1{a month} other{{months} months}} sooner.'**
  String planSmallestFirstSooner(int months);

  /// Savings page, step 2: the difference between the two ways
  ///
  /// In en, this message translates to:
  /// **'Highest rate first clears your first debt {months, plural, =1{a month} other{{months} months}} sooner.'**
  String planRateFirstSooner(int months);

  /// Savings page, step 2: a debt behind another in the list whose monthly payment equals its interest
  ///
  /// In en, this message translates to:
  /// **'{amount} a month only covers its interest. It goes down once another debt’s payment moves to it.'**
  String planPayOnlyInterestNext(String amount);

  /// Savings page, step 2: a debt whose monthly payment is less than its interest
  ///
  /// In en, this message translates to:
  /// **'{amount} a month is less than its interest, so what it owes grows.'**
  String planPayBelowInterest(String amount);

  /// Savings page, step 2: a debt behind another in the list whose monthly payment is less than its interest
  ///
  /// In en, this message translates to:
  /// **'{amount} a month is less than its interest, so what it owes grows until another debt’s payment moves to it.'**
  String planPayBelowInterestNext(String amount);

  /// Savings page, step 2: the difference, when only one way finishes
  ///
  /// In en, this message translates to:
  /// **'Only highest rate first pays it all off within 30 years.'**
  String get planOnlyRateEnds;

  /// Savings page, step 2: the difference, when only one way finishes
  ///
  /// In en, this message translates to:
  /// **'Only smallest first pays it all off within 30 years.'**
  String get planOnlySmallestEnds;

  /// Savings page, step 2: a card spent on lately; the payoff dates assume nothing new
  ///
  /// In en, this message translates to:
  /// **'{amount} went on {name} in the last three months. These dates count none of it.'**
  String planPlanCharged(String amount, String name);

  /// Savings page, step 2: extra is set while step 1, the safety net, isn't full
  ///
  /// In en, this message translates to:
  /// **'Your safety net comes first. Until it’s full, the extra waits, so these dates come later than shown.'**
  String get planPlanNetFirst;

  /// Savings page, step 2: on a method's card, when the first debt paid off isn't the one getting the extra
  ///
  /// In en, this message translates to:
  /// **'The extra goes to {name} first.'**
  String planPlanExtraTo(String name);

  /// Phone, Savings page: the last of five small stops across the top, where goalsTitle doesn't fit (about 65 pixels)
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get goalsShort;

  /// Heading over the savings goals: on the Savings page under the four steps, and on the Budget page (the plural of planTypeGoal)
  ///
  /// In en, this message translates to:
  /// **'Savings goals'**
  String get goalsTitle;

  /// Savings page: beside the Goals heading; examples of what a goal is
  ///
  /// In en, this message translates to:
  /// **'Things with a date: a wedding, school, a car, a home.'**
  String get goalsSubtitle;

  /// Savings page, Goals: under the heading while step 2 has debts; a warning, nothing is stopped
  ///
  /// In en, this message translates to:
  /// **'You still owe {amount} on cards and loans. Money saved here now means those take longer to pay off.'**
  String goalsDebtNote(String amount);

  /// Savings page, Goals: under the heading while step 1 isn't done (and there are no debts)
  ///
  /// In en, this message translates to:
  /// **'Your safety net isn\'t full yet. Money put here could go there first.'**
  String get goalsNetNote;

  /// Savings page, a goal's card: beside its name, the date it's wanted by
  ///
  /// In en, this message translates to:
  /// **'by {date}'**
  String goalBy(String date);

  /// Savings page, a goal's card: after '₮12,000,000 of ₮30,000,000 ·'
  ///
  /// In en, this message translates to:
  /// **'on track'**
  String get goalOnTrack;

  /// Savings page, a goal's card: after '₮13,000,000 of ₮25,000,000 ·', how far short of what should be in by now
  ///
  /// In en, this message translates to:
  /// **'{amount} behind'**
  String goalBehind(String amount);

  /// Savings page, a goal's card: what its Budget line asks each month
  ///
  /// In en, this message translates to:
  /// **'{amount} a month on Budget'**
  String goalAsks(String amount);

  /// Savings page, a goal's card: its date is this month, so this is the rest
  ///
  /// In en, this message translates to:
  /// **'{amount} this month on Budget'**
  String goalAsksThisMonth(String amount);

  /// Savings page, a goal that's behind: what it now takes a month
  ///
  /// In en, this message translates to:
  /// **'To be ready by {date}, put in {amount} a month from now.'**
  String goalCatchUp(String date, String amount);

  /// Savings page, a goal that's behind or late: when it's ready at its usual part; month is like 'April 2027'
  ///
  /// In en, this message translates to:
  /// **'At {amount} a month it\'s ready in {month}.'**
  String goalAtUsual(String amount, String month);

  /// Savings page, a goal behind or late: button that moves its date; month is like 'April 2027'
  ///
  /// In en, this message translates to:
  /// **'Move the date to {month}'**
  String goalMoveDate(String month);

  /// Undo/redo label and toast: a goal's date was moved from Savings
  ///
  /// In en, this message translates to:
  /// **'{name}\'s date moved to {month}'**
  String goalMovedUndo(String name, String month);

  /// Savings page, a goal whose date passed short
  ///
  /// In en, this message translates to:
  /// **'{date} has passed with {amount} still to go.'**
  String goalLate(String date, String amount);

  /// Savings page, a late goal: one of two choices; Budget asks for all that's still to go at once
  ///
  /// In en, this message translates to:
  /// **'Ask for the rest this month'**
  String get goalAskRest;

  /// Savings page, a late goal: the other choice (the default); Budget keeps asking its usual part
  ///
  /// In en, this message translates to:
  /// **'Keep {amount} a month'**
  String goalKeepUsual(String amount);

  /// Undo/redo label: a late goal's choice
  ///
  /// In en, this message translates to:
  /// **'{name}: ask for the rest this month'**
  String goalAskRestUndo(String name);

  /// Undo/redo label: a late goal's choice
  ///
  /// In en, this message translates to:
  /// **'{name}: keep the usual amount a month'**
  String goalKeepUsualUndo(String name);

  /// Savings page, a goal's card once everything is put in
  ///
  /// In en, this message translates to:
  /// **'Ready: {amount}'**
  String goalReady(String amount);

  /// Savings page: button under the goals that opens the New goal panel
  ///
  /// In en, this message translates to:
  /// **'Add a goal'**
  String get goalAdd;

  /// Savings page: heading of the panel that adds a goal
  ///
  /// In en, this message translates to:
  /// **'New goal'**
  String get goalNew;

  /// New goal panel: label above the example buttons and the name field
  ///
  /// In en, this message translates to:
  /// **'What is it for?'**
  String get goalWhatFor;

  /// New goal panel: an example button; fills the name only
  ///
  /// In en, this message translates to:
  /// **'Wedding'**
  String get goalExWedding;

  /// New goal panel: an example button (a church mission); fills the name only
  ///
  /// In en, this message translates to:
  /// **'Mission'**
  String get goalExMission;

  /// New goal panel: an example button; fills the name only
  ///
  /// In en, this message translates to:
  /// **'University'**
  String get goalExUniversity;

  /// New goal panel: an example button; fills the name only
  ///
  /// In en, this message translates to:
  /// **'Down payment on a home'**
  String get goalExHome;

  /// New goal panel: an example button; fills the name only
  ///
  /// In en, this message translates to:
  /// **'Car'**
  String get goalExCar;

  /// New goal panel: label of the amount field
  ///
  /// In en, this message translates to:
  /// **'How much?'**
  String get goalHowMuch;

  /// New goal panel: label of the date field
  ///
  /// In en, this message translates to:
  /// **'By when?'**
  String get goalByWhen;

  /// New goal panel: what Budget will ask, said before Add
  ///
  /// In en, this message translates to:
  /// **'That\'s {amount} a month until {date}.'**
  String goalWillAsk(String amount, String date);

  /// New goal panel: the date is this month, so all of it is asked now
  ///
  /// In en, this message translates to:
  /// **'That\'s {amount} this month.'**
  String goalWillAskNow(String amount);

  /// New goal panel: under the amount it will ask
  ///
  /// In en, this message translates to:
  /// **'It goes on Budget as a line called {name}, and isn\'t counted in a month of expenses.'**
  String goalGoesOnBudget(String name);

  /// New goal panel: the button that makes it
  ///
  /// In en, this message translates to:
  /// **'Add goal'**
  String get goalAddButton;

  /// Savings page, step 2: under the payoff while a goal asks money each month
  ///
  /// In en, this message translates to:
  /// **'{amount} a month now goes to {name}. If it comes out of the extra, these dates come later.'**
  String goalsFromExtraOne(String amount, String name);

  /// Savings page, step 2: same, with two or more goals asking money
  ///
  /// In en, this message translates to:
  /// **'{amount} a month now goes to your goals. If it comes out of the extra, these dates come later.'**
  String goalsFromExtraMany(String amount);

  /// New category window and a category's Edit: label of the row whose button opens the emoji list
  ///
  /// In en, this message translates to:
  /// **'Category Icon'**
  String get planEmoji;

  /// New category window and a category's Edit: beside the empty emoji button; gone once one is picked
  ///
  /// In en, this message translates to:
  /// **'A small icon to show before the name (optional).'**
  String get planEmojiHint;

  /// New category window and a category's Edit: heading over the three type cards (#429)
  ///
  /// In en, this message translates to:
  /// **'Choose a budget category type:'**
  String get planTypeQ;

  /// Type card, and the heading of its section on Budget: a category with no date, spent each month (groceries, gas) or built up for something later (car repairs)
  ///
  /// In en, this message translates to:
  /// **'As needed'**
  String get planTypeDay;

  /// Budget page, on the row of an As needed category saved as built up for later (car repairs): what it holds is kept for later, not this month's to spend. Lowercase, after the name.
  ///
  /// In en, this message translates to:
  /// **'building up'**
  String get planBuildingUp;

  /// As needed card, under its name: examples of both, then what it means
  ///
  /// In en, this message translates to:
  /// **'For things like groceries, gas and car repairs. Spent as you need it.'**
  String get planTypeDayMeans;

  /// Type card: an amount paid to someone else, all at once, on a set date (rent)
  ///
  /// In en, this message translates to:
  /// **'Recurring payment'**
  String get planTypeBill;

  /// Bill card, under its name
  ///
  /// In en, this message translates to:
  /// **'You pay it to someone all at once, on a set date.'**
  String get planTypeBillMeans;

  /// Bill card: examples
  ///
  /// In en, this message translates to:
  /// **'Rent, insurance, school fees'**
  String get planTypeBillFor;

  /// Type card: the household's own money, wanted ready by a date and then spent by the household; once or every year
  ///
  /// In en, this message translates to:
  /// **'Savings goal'**
  String get planTypeGoal;

  /// Goal card, under its name
  ///
  /// In en, this message translates to:
  /// **'You save it up by a date, then spend it yourself.'**
  String get planTypeGoalMeans;

  /// Goal card: examples
  ///
  /// In en, this message translates to:
  /// **'A laptop, Christmas every year'**
  String get planTypeGoalFor;

  /// A goal's form: label of its date (a bill's is Due)
  ///
  /// In en, this message translates to:
  /// **'Ready by'**
  String get planReadyBy;

  /// New category window: the button that makes the category
  ///
  /// In en, this message translates to:
  /// **'Add to the budget'**
  String get planAddToBudget;

  /// New category window: makes the category and empties the window for the next one
  ///
  /// In en, this message translates to:
  /// **'Add, then start another'**
  String get planAddThenAnother;

  /// New goal panel: under By when? when Add is pressed with no date that reads
  ///
  /// In en, this message translates to:
  /// **'Enter the date it\'s wanted by'**
  String get goalEnterDate;

  /// Savings page, a goal whose date passed short: the third choice; it happened and the rest was covered, so Budget stops asking
  ///
  /// In en, this message translates to:
  /// **'It\'s done'**
  String get goalDone;

  /// Undo/redo label: a late goal marked done
  ///
  /// In en, this message translates to:
  /// **'{name}: done'**
  String goalDoneUndo(String name);

  /// Savings page, a goal's card after It's done: in place of '₮X of ₮Y'
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get goalDoneStatus;

  /// Savings page, a done goal whose category still holds money
  ///
  /// In en, this message translates to:
  /// **'{amount} is still in {name} on Budget.'**
  String goalDoneLeft(String amount, String name);

  /// Savings page, a done goal that holds nothing
  ///
  /// In en, this message translates to:
  /// **'Budget asks nothing more for it.'**
  String get goalDoneNote;

  /// Savings page: under the Goals heading, with two or more goals asking money; one line per currency
  ///
  /// In en, this message translates to:
  /// **'{amount} this month to your goals'**
  String goalsTotal(String amount);

  /// Budget page, the card under the key card that sets the period's plans against its income (#234): a term of the sum: the Safety net and savings goals, the word they sit under on this page (planSaved).
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get planFitAside;

  /// Budget page, the card under the key card that sets the period's plans against its income (#234): the sum's first term: the period's income.
  ///
  /// In en, this message translates to:
  /// **'Income'**
  String get planFitIncome;

  /// Budget page, the card under the key card that sets the period's plans against its income (#234): beside Income: pay the schedules still expect in the period.
  ///
  /// In en, this message translates to:
  /// **'{amount} still to come'**
  String planFitToCome(String amount);

  /// Phone app, a box after Save on a category made on the phone and still waiting (#243), when the computer took that category in while the page was open. {name} is the category as it was, like Mobicom.
  ///
  /// In en, this message translates to:
  /// **'The computer took in {name} while this was open, so these changes weren’t kept. Change it on the computer’s Budget page.'**
  String phoneCategoryTakenMeanwhile(String name);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). The bill that came with it and the day it is next due. {name} like Mobicom, {amount} like ₮45,000, {date} MM.DD, like 10.15.
  ///
  /// In en, this message translates to:
  /// **'{name} · {amount} due {date}'**
  String ledgerPhoneBill(String name, String amount, String date);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). As ledgerPhoneBill, for a once-only bill whose day passed before the computer took it in.
  ///
  /// In en, this message translates to:
  /// **'{name} · {amount} due {date}, already passed'**
  String ledgerPhoneBillPassed(String name, String amount, String date);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). As ledgerPhoneBill, when an entry from the phone taken in at the same time paid that bill.
  ///
  /// In en, this message translates to:
  /// **'{name} · {amount} paid'**
  String ledgerPhoneBillPaid(String name, String amount);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). The bill was on a payday deleted on the computer meanwhile, so the category came with no bill. {name} like Mobicom, {amount} like ₮45,000.
  ///
  /// In en, this message translates to:
  /// **'{name} came in without its {amount} payment: the payday it was set on was deleted on this computer'**
  String ledgerPhoneBillPayGone(String name, String amount);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). As ledgerPhoneBillPayGone, for an amount set each pay period rather than a bill.
  ///
  /// In en, this message translates to:
  /// **'{name} came in without its amount of {amount}: the payday it was set on was deleted on this computer'**
  String ledgerPhoneAmountPayGone(String name, String amount);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). The computer already had a category of that name (with its own plan, or in another currency), so the phone's bill was left out. {name} like Mobicom, {amount} like ₮45,000.
  ///
  /// In en, this message translates to:
  /// **'{name} was here already, so the phone’s {amount} payment for it wasn’t used'**
  String ledgerPhoneBillKept(String name, String amount);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). As ledgerPhoneBillKept, for an amount with no due date.
  ///
  /// In en, this message translates to:
  /// **'{name} was here already, so the phone’s amount of {amount} for it wasn’t used'**
  String ledgerPhoneAmountKept(String name, String amount);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). The category was changed on the phone after this computer had taken it in; the change is not applied here, only said. {name} like Mobicom, {amount} like ₮45,000, {date} MM.DD, like 10.15.
  ///
  /// In en, this message translates to:
  /// **'{name} was changed on the phone after it came in, to {amount} due {date}; this computer’s stays as it was'**
  String ledgerPhoneChangedBill(String name, String amount, String date);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). As ledgerPhoneChangedBill, for an amount with no due date.
  ///
  /// In en, this message translates to:
  /// **'{name} was changed on the phone after it came in, to {amount}; this computer’s stays as it was'**
  String ledgerPhoneChangedAmount(String name, String amount);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). As ledgerPhoneChangedBill, when the phone's version has no bill or amount (its name or accounts changed, or its bill was taken off).
  ///
  /// In en, this message translates to:
  /// **'{name} was changed on the phone after it came in; this computer’s stays as it was'**
  String ledgerPhoneChanged(String name);

  /// Line under the computer's popup when it takes in a category made on a phone (#244). After the first of more than two such lines: how many more.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more: see the Budget page} other{{count} more: see the Budget page}}'**
  String ledgerPhoneNotesMore(int count);

  /// Phone app, Waiting list: under the name of a category made on the phone and not yet taken in by the computer, when it has a bill (#243): its amount and due date (MM.DD). Lowercase start, as rowsNewCategoryNote.
  ///
  /// In en, this message translates to:
  /// **'new category · {amount} due {date}'**
  String phoneWaitingCategoryBill(String amount, String date);

  /// As phoneWaitingCategoryBill, for an amount with no due date.
  ///
  /// In en, this message translates to:
  /// **'new category · {amount}'**
  String phoneWaitingCategoryAmount(String amount);

  /// Budget page, the band under the sum that shows which of the four Savings steps the person is on: read out for the four numbered marks (a screen reader's label, not drawn)
  ///
  /// In en, this message translates to:
  /// **'Step {n} of 4'**
  String planBandStepOf(int n);

  /// Budget page, the band under the sum, under the step's name Build a safety net, while a month of expenses isn't known yet so there is no amount to show: what the safety net is
  ///
  /// In en, this message translates to:
  /// **'It\'s a month of your expenses, kept apart.'**
  String get planBandNoMonth;

  /// Restore dialog, a line under its note when this ledger is shared in a synced folder. folder is the folder’s last two parts, such as “My Drive/BetterBudget”.
  ///
  /// In en, this message translates to:
  /// **'The other computers and phones that share {folder} get this backup too. What they changed since it was made, and this computer has already brought in, goes back to how the backup has it.'**
  String ledgerRestoreShared(String folder);

  /// Erase-everything dialog, a line under “You start with no accounts…” when this ledger is shared in a synced folder. folder is the folder’s last two parts, such as “My Drive/BetterBudget”.
  ///
  /// In en, this message translates to:
  /// **'The other computers and phones that share {folder} are erased too. What they changed and haven’t sent yet comes in afterwards.'**
  String ledgerEraseShared(String folder);

  /// Restore dialog: heading over what a restore of this ledger's own backup takes back (#451).
  ///
  /// In en, this message translates to:
  /// **'Since this backup was made'**
  String get ledgerSinceBackup;

  /// Restore dialog, under ledgerSinceBackup: transactions added since the backup on another computer or a phone, by the name it was given, such as “Pixel”.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction added on {device} goes away.} other{{count} transactions added on {device} go away.}}'**
  String ledgerSinceAddedOn(int count, String device);

  /// As ledgerSinceAddedOn, for this computer.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction added on this computer goes away.} other{{count} transactions added on this computer go away.}}'**
  String ledgerSinceAddedHere(int count);

  /// As ledgerSinceAddedOn, on the phone, for this phone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction added on this phone goes away.} other{{count} transactions added on this phone go away.}}'**
  String ledgerSinceAddedThisPhone(int count);

  /// As ledgerSinceAddedOn, for phones not given a name.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction added on a phone goes away.} other{{count} transactions added on a phone go away.}}'**
  String ledgerSinceAddedYourPhone(int count);

  /// As ledgerSinceAddedOn, for a computer whose name isn't known.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction added on another computer goes away.} other{{count} transactions added on another computer go away.}}'**
  String ledgerSinceAddedElsewhere(int count);

  /// As ledgerSinceAddedOn, when where they were added isn't known.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction added since goes away.} other{{count} transactions added since go away.}}'**
  String ledgerSinceAdded(int count);

  /// Restore dialog, under ledgerSinceBackup: transactions changed since the backup.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction changed since goes back to how it was.} other{{count} transactions changed since go back to how they were.}}'**
  String ledgerSinceChanged(int count);

  /// Restore dialog, under ledgerSinceBackup: transactions deleted since the backup, which the restore puts back.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction deleted since comes back.} other{{count} transactions deleted since come back.}}'**
  String ledgerSinceDeleted(int count);

  /// Restore dialog, under ledgerSinceBackup: one account or category made since the backup.
  ///
  /// In en, this message translates to:
  /// **'{account}, added since, goes away.'**
  String ledgerSinceAccount(String account);

  /// As ledgerSinceAccount, for two or more accounts (categories are ledgerSinceCategories).
  ///
  /// In en, this message translates to:
  /// **'{count} accounts added since go away.'**
  String ledgerSinceAccounts(int count);

  /// Restore dialog, beside a lock: a reconcile made since the backup. date is the statement's day, as in “Reconciled on {date}”.
  ///
  /// In en, this message translates to:
  /// **'{account} was reconciled on {date}. The restore undoes that reconciliation.'**
  String ledgerSinceReconcile(String account, String date);

  /// As ledgerSinceReconcile, when the ledger is shared with other computers and phones.
  ///
  /// In en, this message translates to:
  /// **'{account} was reconciled on {date}. The restore undoes that reconciliation on every device.'**
  String ledgerSinceReconcileShared(String account, String date);

  /// Restore dialog, after ledgerSinceReconcile: transactions that reconcile locked which stay after the restore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The transaction it locked can be changed again.} other{The {count} transactions it locked can be changed again.}}'**
  String ledgerSinceUnlocks(int count);

  /// As ledgerSinceAccounts, for two or more categories added since the backup.
  ///
  /// In en, this message translates to:
  /// **'{count} categories added since go away.'**
  String ledgerSinceCategories(int count);

  /// As ledgerSinceAccountsBack, for two or more categories deleted since the backup.
  ///
  /// In en, this message translates to:
  /// **'{count} categories deleted since come back.'**
  String ledgerSinceCategoriesBack(int count);

  /// Restore dialog, under ledgerSinceBackup: transactions brought in from a bank's file since the backup, on any device.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction imported from a bank file since goes away.} other{{count} transactions imported from bank files since go away.}}'**
  String ledgerSinceImported(int count);

  /// Restore dialog, under ledgerSinceBackup: counts of a cash account (Count the cash) made since the backup.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 cash count since goes away.} other{{count} cash counts since go away.}}'**
  String ledgerSinceCounts(int count);

  /// Restore dialog, under ledgerSinceBackup: transactions the backup holds as deleted that were brought back since (by Undo, or by an import).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction deleted before this backup and brought back since is deleted again.} other{{count} transactions deleted before this backup and brought back since are deleted again.}}'**
  String ledgerSinceBroughtBack(int count);

  /// Restore dialog, under ledgerSinceBackup: rows given a payee's name since the backup (the payee's card, Show the name on rows already in). payee is that name, such as “Nomin”.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction shown as {payee} since goes back to its old payee.} other{{count} transactions shown as {payee} since go back to their old payees.}}'**
  String ledgerSinceRenamed(int count, String payee);

  /// As ledgerSinceRenamed, when three or more payees' names were given to rows.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction given a payee’s name since goes back to its old payee.} other{{count} transactions given a payee’s name since go back to their old payees.}}'**
  String ledgerSinceRenamedMany(int count);

  /// Restore dialog, in place of the lines under ledgerSinceBackup when nothing changed.
  ///
  /// In en, this message translates to:
  /// **'Nothing has changed since this backup was made.'**
  String get ledgerSinceNothing;

  /// Restore dialog, when this ledger is shared: the one other computer or phone that shares it, by name. folder as in ledgerRestoreShared.
  ///
  /// In en, this message translates to:
  /// **'{device} gets this backup too, through {folder}.'**
  String ledgerRestoreSharedOne(String device, String folder);

  /// As ledgerRestoreSharedOne, for two.
  ///
  /// In en, this message translates to:
  /// **'{first} and {second} get this backup too, through {folder}.'**
  String ledgerRestoreSharedTwo(String first, String second, String folder);

  /// As ledgerRestoreSharedOne, for three or more: two named, count is how many more.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{first}, {second} and 1 more get this backup too, through {folder}.} other{{first}, {second} and {count} more get this backup too, through {folder}.}}'**
  String ledgerRestoreSharedMany(
    int count,
    String first,
    String second,
    String folder,
  );

  /// Restore dialog, under ledgerSinceBackup: paydays and bills the app scheduled that were confirmed since the backup.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payday or bill confirmed since is no longer confirmed.} other{{count} paydays and bills confirmed since are no longer confirmed.}}'**
  String ledgerSinceConfirmed(int count);

  /// Restore dialog, under ledgerSinceBackup: transactions whose only change since is being marked cleared or not.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction’s cleared mark goes back to how it was.} other{The cleared marks of {count} transactions go back to how they were.}}'**
  String ledgerSinceCleared(int count);

  /// Restore dialog, under ledgerSinceBackup: categories whose Assigned (money put in on the Budget page) changed since.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Assigned in 1 category goes back to how it was.} other{Assigned in {count} categories goes back to how it was.}}'**
  String ledgerSinceAssigned(int count);

  /// Restore dialog, under ledgerSinceBackup: one account or category deleted since the backup.
  ///
  /// In en, this message translates to:
  /// **'{account}, deleted since, comes back.'**
  String ledgerSinceAccountBack(String account);

  /// As ledgerSinceAccountBack, for two or more accounts (categories are ledgerSinceCategoriesBack).
  ///
  /// In en, this message translates to:
  /// **'{count} accounts deleted since come back.'**
  String ledgerSinceAccountsBack(int count);

  /// Restore dialog, the last line under ledgerSinceBackup: plans, pay, payees’ settings, budgets or settings changed since.
  ///
  /// In en, this message translates to:
  /// **'Other settings changed since go back too.'**
  String get ledgerSinceSettings;

  /// As ledgerSinceSettings, when it is the only line.
  ///
  /// In en, this message translates to:
  /// **'Settings changed since go back to how they were.'**
  String get ledgerSinceSettingsOnly;

  /// Restore dialog, after ledgerSinceReconcile: the difference that reconcile saved. amount is money, such as “₮2,500”.
  ///
  /// In en, this message translates to:
  /// **'Its difference of {amount} goes too.'**
  String ledgerSinceDifference(String amount);

  /// Restore dialog, after ledgerRestoreSharedOne/Two/Many: what the other devices haven’t sent yet is kept.
  ///
  /// In en, this message translates to:
  /// **'What they’ve entered and haven’t sent yet comes in afterwards.'**
  String get ledgerRestoreSharedUnsent;

  /// Phone app, title of the page that asks about things changed on this phone and on another computer both.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing was changed here and on a computer} other{{count} things were changed here and on a computer}}'**
  String phoneAskTitle(int count);

  /// Phone app, under phoneAskTitle: nothing is lost, and the default is the phone’s version.
  ///
  /// In en, this message translates to:
  /// **'For these, this phone’s version is kept unless you change it. Everything else comes in when you save.'**
  String get phoneAskBody;

  /// Phone app, the label of this phone’s version of a thing asked about.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get phoneAskThisPhone;

  /// Phone app, under a thing asked about: the choice now.
  ///
  /// In en, this message translates to:
  /// **'Keeping this phone’s'**
  String get phoneAskKeepingMine;

  /// Phone app, as phoneAskKeepingMine when this phone deleted it.
  ///
  /// In en, this message translates to:
  /// **'Keeping it deleted (this phone’s)'**
  String get phoneAskKeepingMineDeleted;

  /// Phone app, under a thing asked about: the choice now is the other computer’s. {computer} is its name.
  ///
  /// In en, this message translates to:
  /// **'Keeping {computer}’s'**
  String phoneAskKeepingTheirs(String computer);

  /// Phone app, as phoneAskKeepingTheirs when the other computer deleted it.
  ///
  /// In en, this message translates to:
  /// **'Keeping it deleted ({computer}’s)'**
  String phoneAskKeepingTheirsDeleted(String computer);

  /// Phone app, under a thing asked about: neither version, as it was before either changed it.
  ///
  /// In en, this message translates to:
  /// **'Keeping it as it was'**
  String get phoneAskKeepingNeither;

  /// Phone app, button on a thing asked about: opens the ways to settle it.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get phoneAskChange;

  /// Phone app, a way to settle a thing changed on both: this phone’s version.
  ///
  /// In en, this message translates to:
  /// **'Keep this phone’s'**
  String get phoneAskKeepMine;

  /// Phone app, as phoneAskKeepMine when this phone deleted it.
  ///
  /// In en, this message translates to:
  /// **'Keep it deleted (this phone’s)'**
  String get phoneAskKeepMineDeleted;

  /// Phone app, button at the foot of the page that asks: makes the choices and brings in everything else.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get phoneAskSave;

  /// Phone app, a line across the top while things changed on both wait for an answer. Tapping it opens phoneAskTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing was changed here and on a computer. Choose which to keep.} other{{count} things were changed here and on a computer. Choose which to keep.}}'**
  String phoneAskLine(int count);

  /// Phone app, title of the question when the two ledgers can’t be combined.
  ///
  /// In en, this message translates to:
  /// **'This phone’s ledger and the one in the folder can’t be put together'**
  String get phoneApartTitle;

  /// Phone app, under phoneApartTitle. {count} is how many entries made on this phone no computer has taken in.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{The folder’s ledger can be kept. Nothing made on this phone is lost.} =1{The folder’s ledger can be kept. 1 entry made on this phone isn’t on a computer yet and would be lost.} other{The folder’s ledger can be kept. {count} entries made on this phone aren’t on a computer yet and would be lost.}}'**
  String phoneApartBody(int count);

  /// Phone app, button of the question phoneApartTitle: this phone takes the folder’s ledger as its own.
  ///
  /// In en, this message translates to:
  /// **'Keep the folder’s ledger'**
  String get phoneApartKeepFolder;

  /// Kept in the phone's Recent problems when the answers to the question phoneAskTitle couldn't be made.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save the choices about what was changed on two computers'**
  String get phoneProblemAnswer;

  /// Phone app, under phoneApartTitle when only changes besides entries are unapplied.
  ///
  /// In en, this message translates to:
  /// **'The folder’s ledger can be kept. Changes made on this phone that no computer has taken in yet, such as assigned amounts, would be lost.'**
  String get phoneApartBodyOther;

  /// Phone app, under phoneApartTitle when entries and other changes are unapplied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The folder’s ledger can be kept. 1 entry and other changes made on this phone aren’t on a computer yet and would be lost.} other{The folder’s ledger can be kept. {count} entries and other changes made on this phone aren’t on a computer yet and would be lost.}}'**
  String phoneApartBodyMore(int count);

  /// Phone app, under a thing asked about when nothing is chosen yet (one computer deleted it and the other changed it).
  ///
  /// In en, this message translates to:
  /// **'Choose one:'**
  String get phoneAskChoose;

  /// Phone app, under one version of a thing asked about: when it was last changed. {when} reads “2026.11.20 14:30”.
  ///
  /// In en, this message translates to:
  /// **'Changed {when}'**
  String phoneAskChanged(String when);

  /// Phone app, one line above Save: how many things are kept each way. {computer} is the other computer’s name.
  ///
  /// In en, this message translates to:
  /// **'This phone’s: {mine} · {computer}’s: {theirs} · As it was: {neither}'**
  String phoneAskSummary(int mine, String computer, int theirs, int neither);

  /// Phone Budget: button in a category's open row; starts an entry in that category.
  ///
  /// In en, this message translates to:
  /// **'Add a transaction'**
  String get phoneBudgetAddTransaction;

  /// Phone Budget, a category's open row: takes its Assigned this period back to Not assigned.
  ///
  /// In en, this message translates to:
  /// **'Clear Assigned'**
  String get phoneClearAssigned;

  /// Phone Budget: the snack bar, with Undo, after Clear Assigned on a category's open row.
  ///
  /// In en, this message translates to:
  /// **'Cleared {category}’s Assigned'**
  String phoneAssignedCleared(String category);

  /// Phone Budget, the Income page's title when the budget runs by months, opened from the sum's Income line (#528). {month} is a month's name from monthNames.
  ///
  /// In en, this message translates to:
  /// **'Income in {month}'**
  String phoneIncomeIn(String month);

  /// Phone Budget, the Income page's title when the budget runs by pay periods. {date} is the period's last day, like 10.14.
  ///
  /// In en, this message translates to:
  /// **'Income until {date}'**
  String phoneIncomeUntil(String date);

  /// Phone Budget, Income page: after a payday's amount, when its pay has come.
  ///
  /// In en, this message translates to:
  /// **'came'**
  String get phonePaydayCame;

  /// Phone Budget, Income page: after a payday's amount, when its pay is still to come.
  ///
  /// In en, this message translates to:
  /// **'still to come'**
  String get phonePaydayAhead;

  /// Phone Budget, Income page: after a payday's amount, when the day went by without its pay, so the sum doesn't count on it.
  ///
  /// In en, this message translates to:
  /// **'didn’t come'**
  String get phonePaydayMissed;

  /// Phone Budget, Income page, under a payday's name: the account its pay goes into.
  ///
  /// In en, this message translates to:
  /// **'into {account}'**
  String phonePaydayInto(String account);

  /// Phone Budget, Income page: regular income is set up, but none of it falls in this period.
  ///
  /// In en, this message translates to:
  /// **'No paydays in this period.'**
  String get phoneNoPaydays;

  /// Phone Budget: the spoken label for the sum's Income line, which opens the Income page.
  ///
  /// In en, this message translates to:
  /// **'Show the paydays'**
  String get phoneOpenIncome;

  /// Phone Income page, a quiet line under the heading of the regular incomes (#528).
  ///
  /// In en, this message translates to:
  /// **'Each payday above comes from one of these.'**
  String get phoneIncomeRules;

  /// Phone, a form with changes in it, when the person goes back.
  ///
  /// In en, this message translates to:
  /// **'Leave without saving?'**
  String get phoneLeaveAsk;

  /// Phone: the choice that stays on the form.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get phoneKeepEditing;

  /// Phone: the choice that leaves the form and drops its changes.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get phoneLeaveIt;

  /// Phone, asked before a regular income is stopped, when a payday is still to come. {amount} is like ₮1,050,000 and {date} like 11.25.
  ///
  /// In en, this message translates to:
  /// **'{name} stops. {amount} still to come on {date} won’t be expected. Paydays that came stay.'**
  String phoneStopPayNext(String name, String amount, String date);

  /// Phone, asked before a regular income is stopped, when no payday is still to come.
  ///
  /// In en, this message translates to:
  /// **'{name} stops. Paydays that came stay.'**
  String phoneStopPayNoNext(String name);

  /// Phone, under the list of categories set by a regular income's pay periods, when it is stopped.
  ///
  /// In en, this message translates to:
  /// **'They will be budgeted by the month from now.'**
  String get phoneStopPayMonth;

  /// Phone Accounts page, beside an archived account: puts it back in the lists (#529).
  ///
  /// In en, this message translates to:
  /// **'Show again'**
  String get phoneShowAgain;

  /// Phone: the snack bar, with Undo, after an archived account is shown again.
  ///
  /// In en, this message translates to:
  /// **'{name} is back'**
  String phoneAccountShown(String name);

  /// An account's ⋯ menu, on the computer and the phone: opens Edit, which holds its name, its type, a card's rate and what its payments come out of (owner, 2026-11-21).
  ///
  /// In en, this message translates to:
  /// **'Edit…'**
  String get accountEditMenu;

  /// The title of an account's Edit. {name} is the account's name.
  ///
  /// In en, this message translates to:
  /// **'Edit {name}'**
  String accountEditTitle(String name);

  /// The toast or snack bar, with Undo, after an account's Edit is saved.
  ///
  /// In en, this message translates to:
  /// **'Changes to {name} saved'**
  String accountEdited(String name);

  /// An account's Edit, Type: the choice that keeps it money you hold, when it is a card or loan now and was made as a bank account or cash.
  ///
  /// In en, this message translates to:
  /// **'Bank account or cash'**
  String get accountKindBankOrCash;

  /// An account's Edit, said before Save when Type changes to a card or loan and its opening balance turns into a debt. {amount} like ₮400,000; {before} and {after} are Net worth in its currency.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes a credit card or loan. Its starting balance of {amount} becomes {amount} owed, so Net worth goes from {before} to {after}.'**
  String accountToOwedFlips(
    String name,
    String amount,
    String before,
    String after,
  );

  /// An account's Edit, said before Save when Type changes from a card or loan and its opening balance turns into money held.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes a bank account. The {amount} it owed at the start becomes {amount} in it, so Net worth goes from {before} to {after}.'**
  String accountToBankFlips(
    String name,
    String amount,
    String before,
    String after,
  );

  /// An account's Edit, said before Save when Type changes to a card or loan and nothing it holds changes.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes a credit card or loan. Its rows keep their amounts, and Net worth stays {before}.'**
  String accountToOwed(String name, String before);

  /// An account's Edit, said before Save when Type changes from a card or loan and nothing it holds changes.
  ///
  /// In en, this message translates to:
  /// **'{name} becomes a bank account. Its rows keep their amounts, and Net worth stays {before}.'**
  String accountToBank(String name, String before);

  /// The phone's reconcile, asked before a difference is added as an adjustment while rows through the statement's date are still uncleared.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction through {date} isn’t cleared, and stays that way.} other{{count} transactions through {date} aren’t cleared, and stay that way.}}'**
  String reconcileStayUncleared(int count, String date);

  /// Under reconcileStayUncleared: the account's Working balance once the adjustment is in.
  ///
  /// In en, this message translates to:
  /// **'Working will be {amount}.'**
  String reconcileWorkingWillBe(String amount);

  /// Under reconcileStayUncleared, on a card or loan: what is owed once the adjustment is in.
  ///
  /// In en, this message translates to:
  /// **'Owed will be {amount}.'**
  String reconcileOwedWillBe(String amount);

  /// Phone, Payees page: over the lines phonePayeesFileLine and the button that files them (payeesFileWaiting), while payees fit rows still in Not categorized this period.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 row in Not categorized this period fits a payee here} other{{count} rows in Not categorized this period fit a payee here}}'**
  String phonePayeesFit(int count);

  /// Phone, Payees page: one line per payee under phonePayeesFit, saying where its waiting rows go before the button files them. {amount} is what they come to, money out with a minus, each currency once, joined by ' · '.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{payee}: 1 row, {amount}, to {category}} other{{payee}: {count} rows, {amount}, to {category}}}'**
  String phonePayeesFileLine(
    int count,
    String payee,
    String amount,
    String category,
  );

  /// Phone, Payees page: the hint in the search field over a long list.
  ///
  /// In en, this message translates to:
  /// **'Find a payee'**
  String get phonePayeesFind;

  /// Phone, Payees page: the snack bar after payeesFileWaiting's button is tapped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Filed 1 row} other{Filed {count} rows}}'**
  String phonePayeesFiled(int count);

  /// Setup step name across the top: what the accounts hold today.
  ///
  /// In en, this message translates to:
  /// **'Money you have'**
  String get setupStepMoney;

  /// Heading of setup's Money you have step.
  ///
  /// In en, this message translates to:
  /// **'The money in your accounts today'**
  String get setupMoneyHeading;

  /// Line under the Money you have heading. The owner's word is 'uses', not 'counts'.
  ///
  /// In en, this message translates to:
  /// **'Your budget uses the income that comes in from today on. To use the money you already have too, add it here.'**
  String get setupMoneyLine;

  /// Answer: the budget uses all the money the accounts hold. amount is that total.
  ///
  /// In en, this message translates to:
  /// **'All of it: {amount}'**
  String setupHadAll(String amount);

  /// Answer: the budget uses part of the money, with an amount field beside it.
  ///
  /// In en, this message translates to:
  /// **'Some of it'**
  String get setupHadPart;

  /// Answer: the budget uses none of the money already in the accounts.
  ///
  /// In en, this message translates to:
  /// **'None of it'**
  String get setupHadNone;

  /// Under the answers. amount is what the budget will use.
  ///
  /// In en, this message translates to:
  /// **'Your budget will use this {amount} as well. You can change it later in Settings, under Had before the budget.'**
  String setupHadUses(String amount);

  /// Under the answers when None of it is picked.
  ///
  /// In en, this message translates to:
  /// **'Your budget will use only the income that comes in from today on.'**
  String get setupHadNoneLine;

  /// Small heading over the list of accounts and what each holds.
  ///
  /// In en, this message translates to:
  /// **'From your accounts'**
  String get setupFromAccounts;

  /// Under the accounts list when a credit card or loan owes money.
  ///
  /// In en, this message translates to:
  /// **'What your credit cards and loans owe isn’t taken off here. Each one’s payment becomes a category on the Budget page.'**
  String get setupOwedNote;

  /// Question on Money you have, with an amount field.
  ///
  /// In en, this message translates to:
  /// **'Is any of this money kept for emergencies?'**
  String get setupEmergencyQ;

  /// Beside the emergency amount. name is the Safety net category's name.
  ///
  /// In en, this message translates to:
  /// **'It goes into your {name}, so the budget won’t offer it for spending.'**
  String setupEmergencyHint(String name);

  /// Warning when the emergency amount is more than the budget uses. amount is the shortfall.
  ///
  /// In en, this message translates to:
  /// **'That’s more than your budget will use, so it would start {amount} short.'**
  String setupEmergencyMore(String amount);

  /// Setup's last button when money goes into the Safety net. name is that category's name.
  ///
  /// In en, this message translates to:
  /// **'Assign {amount} to {name} and finish setup'**
  String setupFinishAssign(String amount, String name);

  /// The walkthrough band's step names, across its top: bills paid on a set date.
  ///
  /// In en, this message translates to:
  /// **'Recurring payments'**
  String get walkStepBills;

  /// The walkthrough band's step name: a payment for each credit card or loan.
  ///
  /// In en, this message translates to:
  /// **'Credit cards and loans'**
  String get walkStepDebts;

  /// The walkthrough band's step name: giving each category its money.
  ///
  /// In en, this message translates to:
  /// **'Assign'**
  String get walkStepAssign;

  /// Walkthrough band, the bills step.
  ///
  /// In en, this message translates to:
  /// **'Start with the payments you make on a set date, such as Rent, СӨХ or a Storepay instalment.'**
  String get walkBills;

  /// Walkthrough band, under the bills step's sentence.
  ///
  /// In en, this message translates to:
  /// **'Each one is a category with its date, so the forecast plans for it.'**
  String get walkBillsWhy;

  /// Walkthrough band, under the bills step's sentence, when a credit card or loan step follows.
  ///
  /// In en, this message translates to:
  /// **'Each one is a category with its date, so the forecast plans for it. Credit card and loan payments come next.'**
  String get walkBillsWhyCards;

  /// Walkthrough band, the bills step once some are added.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You have 1 recurring payment. Add each one you make on a set date.} other{You have {count} recurring payments. Add each one you make on a set date.}}'**
  String walkBillsSome(int count);

  /// Walkthrough band button: opens New category on its Bill card.
  ///
  /// In en, this message translates to:
  /// **'Add a recurring payment'**
  String get walkAddBill;

  /// Walkthrough band button: the bills step is done.
  ///
  /// In en, this message translates to:
  /// **'That’s all my recurring payments'**
  String get walkAllBills;

  /// Walkthrough band button: go past this step for now.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get walkNotNow;

  /// Walkthrough band, the credit cards and loans step, one account at a time.
  ///
  /// In en, this message translates to:
  /// **'{account} owes {amount}. Add the payment that pays it off, so your budget plans for it.'**
  String walkDebt(String account, String amount);

  /// Walkthrough band button: New category on its Bill card; once added, the account's payments come out of it.
  ///
  /// In en, this message translates to:
  /// **'Add the payment for {account}'**
  String walkAddDebtBill(String account);

  /// Walkthrough band, the day-to-day step.
  ///
  /// In en, this message translates to:
  /// **'Then everyday spending, such as groceries and bus fare.'**
  String get walkDay;

  /// Walkthrough band, under the day-to-day step's sentence.
  ///
  /// In en, this message translates to:
  /// **'Each one gets an amount to spend, and this page shows what’s left of it.'**
  String get walkDayWhy;

  /// Walkthrough band button: opens New category on its As needed card.
  ///
  /// In en, this message translates to:
  /// **'Add an As needed category'**
  String get walkAddDay;

  /// Walkthrough band button: the day-to-day step is done.
  ///
  /// In en, this message translates to:
  /// **'That’s all my everyday spending'**
  String get walkAllDay;

  /// Walkthrough band, the assign step, when there is money to give out.
  ///
  /// In en, this message translates to:
  /// **'Now give each category its money: Fill categories, below, gives each one its plan’s amount.'**
  String get walkAssign;

  /// Walkthrough band, the assign step, before any money is there to give out. date is the next payday.
  ///
  /// In en, this message translates to:
  /// **'Your regular income is due {date}. Then Fill categories, below, gives each category its money.'**
  String walkAssignWait(String date);

  /// Walkthrough band, the assign step, before any money is there and with no regular income.
  ///
  /// In en, this message translates to:
  /// **'When money comes in, Fill categories, below, gives each category its money.'**
  String get walkAssignNoPay;

  /// Setup, Money you have: warning when Some of it is more than the accounts hold. amount is the difference.
  ///
  /// In en, this message translates to:
  /// **'That’s {amount} more than your accounts hold today, so your budget would start with money that isn’t there.'**
  String setupHadMore(String amount);

  /// Phone's walkthrough band, the assign step. Fill category is in a category's open row on the phone, not above.
  ///
  /// In en, this message translates to:
  /// **'Now give each category its money: tap one, then Fill category gives it its plan’s amount.'**
  String get phoneWalkAssign;

  /// Phone's walkthrough band, the assign step, before any money is there to give out. date is the next payday.
  ///
  /// In en, this message translates to:
  /// **'Your regular income is due {date}. Then tap a category, and Fill category gives it its money.'**
  String phoneWalkAssignWait(String date);

  /// Phone's walkthrough band, the assign step, before any money is there and with no regular income.
  ///
  /// In en, this message translates to:
  /// **'When money comes in, tap a category, and Fill category gives it its money.'**
  String get phoneWalkAssignNoPay;

  /// Phone snack bar after That’s all my bills or That’s all my everyday spending on the walkthrough band, with Undo. step is the step's name, such as Bills.
  ///
  /// In en, this message translates to:
  /// **'“{step}” done'**
  String phoneWalkDone(String step);

  /// Walkthrough band, the assign step, when more is assigned than there is (Not assigned below zero). Both computer and phone.
  ///
  /// In en, this message translates to:
  /// **'You’ve assigned more than you have. Reduce a category’s amount, or wait for more money to come in.'**
  String get walkAssignShort;

  /// Phone app, first launch with no ledger: under Restore from backup.
  ///
  /// In en, this message translates to:
  /// **'I have a backup file, saved with Back up to… in Settings. This phone gets its own copy.'**
  String get phoneStartRestoreNote;

  /// Phone app, first launch with no ledger: under Open ledger.
  ///
  /// In en, this message translates to:
  /// **'My household already uses BetterBudget on a computer or another phone, and the ledger is in a folder, such as Google Drive. This phone shares it.'**
  String get phoneStartOpenNote;

  /// Phone app, Start fresh: paragraph under the title, above the new recovery key.
  ///
  /// In en, this message translates to:
  /// **'BetterBudget encrypts your ledger and its backups. This key opens them on a computer or another phone, and on a new phone if this one is lost. This is the only time it’s shown: BetterBudget doesn’t keep a copy, and it can’t be replaced.'**
  String get phoneNewKeyIntro;

  /// Phone app, Start fresh: small note right under the key.
  ///
  /// In en, this message translates to:
  /// **'Keep it away from this phone, somewhere you, and anyone who manages the money with you, can find it: printed with your important papers, or in a password manager.'**
  String get phoneNewKeyWhere;

  /// Phone app, Start fresh: after Copy, in place of the warning.
  ///
  /// In en, this message translates to:
  /// **'Copied · paste it somewhere off this phone before you continue. The clipboard is cleared in a minute.'**
  String get phoneNewKeyCopiedWarning;

  /// Phone app, Start fresh: warning in coral while the key hasn’t been copied.
  ///
  /// In en, this message translates to:
  /// **'If you continue without copying it, it’s gone: BetterBudget can’t show it again, and if this phone is lost, your ledger and its backups can’t be opened.'**
  String get phoneNewKeyNotKeptWarning;

  /// Phone app, Start fresh: heading when making the ledger failed, above Try again.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t make a ledger on this phone'**
  String get phoneNewLedgerFailed;

  /// Phone app, first launch: under Restore from backup when restoring failed for a reason with no words of its own.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t restore that backup on this phone'**
  String get phoneRestoreFailed;

  /// Phone app: heading when the ledger kept on the phone (no folder) can't be opened, above Try again.
  ///
  /// In en, this message translates to:
  /// **'The ledger on this phone couldn’t be opened'**
  String get phoneOwnCantOpen;

  /// Phone app: heading when the ledger (on the phone or in its folder) was saved by a newer version of the app than the one on this phone. No Try again: it can't work.
  ///
  /// In en, this message translates to:
  /// **'This ledger was saved by a newer BetterBudget'**
  String get phoneNewerLedger;

  /// Phone app: under 'This ledger was saved by a newer BetterBudget'.
  ///
  /// In en, this message translates to:
  /// **'Nothing in it was changed. Update BetterBudget on this phone to open it.'**
  String get phoneNewerLedgerBody;

  /// Phone app, first launch: link under a problem screen reached from Open ledger, back to How do you want to start?
  ///
  /// In en, this message translates to:
  /// **'Other ways to start'**
  String get phoneOtherWays;

  /// Phone setup, Money you have: under Some of it while its amount is empty.
  ///
  /// In en, this message translates to:
  /// **'Type how much of it your budget uses.'**
  String get phoneSetupHadType;

  /// Phone app: snack bar after I don't have regular income.
  ///
  /// In en, this message translates to:
  /// **'No regular income: the app won’t ask for it. Tap Income on Budget to change this.'**
  String get phoneNoRegularPayToast;

  /// Setup, Money you have, while the accounts hold more than one currency (#616): the question over a choice per currency.
  ///
  /// In en, this message translates to:
  /// **'Which currency do you save in?'**
  String get setupSaveInQ;

  /// Setup, Money you have: under Which currency do you save in?
  ///
  /// In en, this message translates to:
  /// **'Your Safety net is kept in it, and your budget counts in it first.'**
  String get setupSaveInHint;

  /// Setup, Money you have: heading while Balances as of isn't today. {date} reads 10.07.
  ///
  /// In en, this message translates to:
  /// **'The money in your accounts on {date}'**
  String setupMoneyHeadingOn(String date);

  /// Setup, Money you have, under All of it while Balances as of is before the budget's first day (#618). {start} is the first day (11.01), {from} the day after the balances (10.08), {end} the day before the budget began (10.31).
  ///
  /// In en, this message translates to:
  /// **'Your budget uses what was in your accounts on {start}. Rows you add from {from} to {end} change it.'**
  String setupHadFollows(String start, String from, String end);

  /// The Budget page's sum: the box for what the bank and cash accounts were overdrawn by when the budget began (#617), with a minus before it.
  ///
  /// In en, this message translates to:
  /// **'Overdrawn when the budget began'**
  String get planSumOverdrawn;

  /// The sum's result below zero when the only cause is that the accounts were overdrawn when the budget began (#617).
  ///
  /// In en, this message translates to:
  /// **'Overdrawn when the budget began'**
  String get planKeyOverOverdrawn;

  /// One part under Short: what the overdraft the budget began with still leaves short (#617). {amount} reads ₮400,000.
  ///
  /// In en, this message translates to:
  /// **'{amount} overdrawn when the budget began'**
  String planKeyOverOverdrawnPart(String amount);

  /// Phone app, on a phone with its own ledger and no computer: the line that opens the list of entries that couldn’t be taken into the ledger yet (#534).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 entry isn’t in your ledger yet} other{{count} entries aren’t in your ledger yet}}'**
  String phoneWaitingOwn(int count);

  /// Phone app, on a phone with its own ledger: the waiting line when only categories are waiting (#534).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new category isn’t in your ledger yet} other{{count} new categories aren’t in your ledger yet}}'**
  String phoneWaitingCategoriesOwn(int count);

  /// Phone app, on a phone with its own ledger: the waiting line when entries and categories are both waiting (#534).
  ///
  /// In en, this message translates to:
  /// **'{entries, plural, =1{1 entry} other{{entries} entries}} and {categories, plural, =1{1 new category} other{{categories} new categories}} aren’t in your ledger yet'**
  String phoneWaitingBothOwn(int entries, int categories);

  /// Phone app, on a phone with its own ledger: heading of the list of entries not yet taken into it (#534).
  ///
  /// In en, this message translates to:
  /// **'Not in your ledger yet'**
  String get phoneWaitingTitleOwn;

  /// Under a waiting count, on a phone with its own ledger, whose account was deleted, archived or made not cash (#534).
  ///
  /// In en, this message translates to:
  /// **'This account isn’t a cash account any more, so this count can’t go in.'**
  String get phoneCountCantGoInOwn;

  /// Phone, Backups page (#534 piece 3), beside Daily copy: when the newest copy was made. {when} reads “Today 08:10”. The computer’s says “on this computer”.
  ///
  /// In en, this message translates to:
  /// **'{when} · on this phone'**
  String phoneDailyCopyWhen(String when);

  /// Phone, Backups page: the daily copy has been failing for two days. {when} reads “Yesterday 08:10”.
  ///
  /// In en, this message translates to:
  /// **'Failing · the last one is from {when}. Check the phone has room, and back up off it.'**
  String phoneDailyCopyFailingSince(String when);

  /// Phone, Backups page: the daily copy fails and none has ever been made.
  ///
  /// In en, this message translates to:
  /// **'Failing. Check the phone has room, and back up off it.'**
  String get phoneDailyCopyFailingNone;

  /// Phone, Backups page, beside Backed up: Back up to… has never worked on this phone.
  ///
  /// In en, this message translates to:
  /// **'Not yet · Back up to… saves a copy off this phone'**
  String get phoneCopiedElsewhereNever;

  /// Phone, Backups page on Android: under the lines, above Back up to… and Restore from…. The computer’s says “another drive or a USB stick”; the iPhone’s is phoneBackupsNoteIos.
  ///
  /// In en, this message translates to:
  /// **'The daily copies are on this phone, so they won’t help if it’s lost or breaks: back up to Google Drive now and then. A backup opens only with your recovery key, so keep that off this phone too. Restoring saves what you have first, and Undo brings it back.'**
  String get phoneBackupsNote;

  /// Phone, the snack bar after Back up to… saved the copy where the person chose.
  ///
  /// In en, this message translates to:
  /// **'Backed up'**
  String get phoneBackedUp;

  /// Phone, the snack bar when Back up to… couldn’t write the copy.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t back up · try again'**
  String get phoneCouldntBackUp;

  /// Phone, the snack bar after Restore from…, with Undo. {date} reads “2026.11.10”.
  ///
  /// In en, this message translates to:
  /// **'Restored the copy from {date} · what you had is saved'**
  String phoneRestoredFrom(String date);

  /// Phone, Backups page on an iPhone: the note above Back up to…. phoneBackupsNote is Android’s.
  ///
  /// In en, this message translates to:
  /// **'The daily copies are on this phone, so they won’t help if it’s lost or breaks: back up to iCloud Drive or Google Drive now and then. A backup opens only with your recovery key, so keep that off this phone too. Restoring saves what you have first, and Undo brings it back.'**
  String get phoneBackupsNoteIos;

  /// Phone, Backups page: heading over the daily copies and the copies saved before a restore, each of which can be restored. The phone’s file picker can’t reach them.
  ///
  /// In en, this message translates to:
  /// **'Copies on this phone'**
  String get phoneCopiesHere;

  /// Phone, Backups page, a copy under Copies on this phone: what the ledger was before a restore. {when} reads “Today 14:05”.
  ///
  /// In en, this message translates to:
  /// **'{when} · saved before a restore'**
  String phoneCopyBeforeRestore(String when);

  /// Phone, the snack bar when Back up to… saved the copy on the phone itself (Downloads, its storage): it is saved, but isn’t counted as a backup.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone · it won’t help if the phone is lost. Back up to Google Drive instead.'**
  String get phoneSavedOnPhone;

  /// Phone, Accounts, the row at its foot under Backups that opens the page for a second phone or a computer (#534 piece 4).
  ///
  /// In en, this message translates to:
  /// **'Use it on another phone or computer'**
  String get phoneShareRow;

  /// Phone, under the row Use it on another phone or computer, while the ledger is only on this phone.
  ///
  /// In en, this message translates to:
  /// **'Only this phone has your ledger'**
  String get phoneShareRowAlone;

  /// Phone, under the row Use it on another phone or computer, once the ledger is in a folder that no other phone or computer has opened. {folder} reads “BetterBudget”.
  ///
  /// In en, this message translates to:
  /// **'Stored in {folder} · nothing else has opened it yet'**
  String phoneShareRowStored(String folder);

  /// Phone, as phoneShareRowStored when the phone doesn't say what the folder is called.
  ///
  /// In en, this message translates to:
  /// **'Stored in the folder you chose · nothing else has opened it yet'**
  String get phoneShareRowStoredNoName;

  /// Phone, under the row Use it on another phone or computer, once one other phone or computer has opened the ledger. {name} reads “Tom’s MacBook”.
  ///
  /// In en, this message translates to:
  /// **'Also on {name}'**
  String phoneShareRowAlso(String name);

  /// Phone, the page's title: using the ledger on a second phone or a computer too.
  ///
  /// In en, this message translates to:
  /// **'Another phone or computer'**
  String get phoneShareTitle;

  /// Phone (Android), the line at the top of Another phone or computer while the ledger is only on this phone.
  ///
  /// In en, this message translates to:
  /// **'Your ledger is only on this phone. To use it on a second phone or a computer too, it moves to a folder, and each of them opens it from there.'**
  String get phoneShareIntro;

  /// Phone (iPhone), as phoneShareIntro.
  ///
  /// In en, this message translates to:
  /// **'Your ledger is only on this phone. To use it on a second phone or a computer too, it moves to a folder, and each of them opens it from there.'**
  String get phoneShareIntroIos;

  /// Phone, Another phone or computer, step 1's heading.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get phoneShareStepHere;

  /// Phone (Android), Another phone or computer, under step 1 before the move.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder in Google Drive that the other phone or computer can open too: in the same Google account, or one shared with theirs. Your ledger is stored there, encrypted, and kept up after each change. It keeps working without a signal.'**
  String get phoneShareStepHereBody;

  /// Phone (iPhone), as phoneShareStepHereBody.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder in iCloud Drive or Google Drive that the other phone or computer can open too: in the same account, or one shared with theirs. For an Android phone or a Windows computer, choose Google Drive. Your ledger is stored there, encrypted, and kept up after each change. It keeps working without a signal.'**
  String get phoneShareStepHereBodyIos;

  /// Phone, Another phone or computer, step 1 once the ledger is in the folder. {folder} reads “BetterBudget”.
  ///
  /// In en, this message translates to:
  /// **'Stored in {folder}'**
  String phoneShareStoredIn(String folder);

  /// Phone, as phoneShareStoredIn when the phone doesn't say what the folder is called.
  ///
  /// In en, this message translates to:
  /// **'Stored in the folder you chose'**
  String get phoneShareStoredInNoName;

  /// Phone, Another phone or computer, the button under step 1 once the ledger is in a folder.
  ///
  /// In en, this message translates to:
  /// **'Move it back to this phone'**
  String get phoneShareMoveBack;

  /// Phone, Another phone or computer, step 2's heading.
  ///
  /// In en, this message translates to:
  /// **'On the other phone or computer'**
  String get phoneShareStepThere;

  /// Phone, Another phone or computer, under step 2. “Open ledger” is the name of the way on the first screen (startOpen).
  ///
  /// In en, this message translates to:
  /// **'Install BetterBudget, tap Open ledger, type your recovery key, and choose the same folder. On a computer, the folder shows once Google Drive or iCloud Drive is installed there.'**
  String get phoneShareStepThereBody;

  /// Phone, Another phone or computer, the note under step 2.
  ///
  /// In en, this message translates to:
  /// **'Your recovery key is the one shown when you started, which you kept off this phone. Without it the other can’t open your ledger.'**
  String get phoneShareKeyNote;

  /// Phone, Another phone or computer, under step 2 once the ledger is in a folder that nothing else has opened.
  ///
  /// In en, this message translates to:
  /// **'Nothing has opened it yet. When one does, it is named here.'**
  String get phoneShareNoneYet;

  /// Phone, Another phone or computer, under step 2: a phone or computer that has opened the ledger. {name} reads “Tom’s MacBook”.
  ///
  /// In en, this message translates to:
  /// **'Opened on {name}'**
  String phoneShareOpenedOn(String name);

  /// Phone, as phoneShareOpenedOn for one that hasn't said what it is called.
  ///
  /// In en, this message translates to:
  /// **'Opened on another phone or computer'**
  String get phoneShareOpenedUnnamed;

  /// Phone, the snack bar after the move, with Undo. {folder} reads “BetterBudget”.
  ///
  /// In en, this message translates to:
  /// **'Your ledger was moved to {folder}'**
  String phoneShareMoved(String folder);

  /// Phone, as phoneShareMoved when the phone doesn't say what the folder is called.
  ///
  /// In en, this message translates to:
  /// **'Your ledger was moved to the folder you chose'**
  String get phoneShareMovedNoName;

  /// Phone, the snack bar after Move it back to this phone, with Undo.
  ///
  /// In en, this message translates to:
  /// **'Your ledger is back on this phone · the file in {folder} stays there'**
  String phoneShareBack(String folder);

  /// Phone, as phoneShareBack when the phone doesn't say what the folder is called.
  ///
  /// In en, this message translates to:
  /// **'Your ledger is back on this phone · the file in the folder stays there'**
  String get phoneShareBackNoName;

  /// Phone, the question when the folder picked for the move already has a ledger in it.
  ///
  /// In en, this message translates to:
  /// **'This folder already holds a ledger'**
  String get phoneShareHasLedgerTitle;

  /// Phone, under phoneShareHasLedgerTitle, above Cancel and Replace it.
  ///
  /// In en, this message translates to:
  /// **'If you replace it, that ledger is saved on this phone first, in Backups, and it opens only with its own recovery key. Anyone who opens it from this folder will have yours instead. To keep it, tap Cancel and choose another folder.'**
  String get phoneShareHasLedgerBody;

  /// Phone, Backups page, a copy under Copies on this phone: the ledger that was in a folder before this phone's replaced it. {when} reads “Today 14:05”.
  ///
  /// In en, this message translates to:
  /// **'{when} · the ledger that was in the folder'**
  String phoneCopyFromFolder(String when);

  /// Phone, the question before Move it back to this phone while another phone or computer uses the ledger from its folder.
  ///
  /// In en, this message translates to:
  /// **'Move your ledger back to this phone?'**
  String get phoneShareBackAskTitle;

  /// Phone, under phoneShareBackAskTitle when one other phone or computer has opened the ledger. {name} reads “Tom’s MacBook”.
  ///
  /// In en, this message translates to:
  /// **'{name} will stop getting this phone’s changes, and what is entered on it won’t reach this phone. Each will have its own ledger from then on. The file in the folder stays there.'**
  String phoneShareBackAskOne(String name);

  /// Phone, under phoneShareBackAskTitle when more than one, or one with no name, has opened the ledger.
  ///
  /// In en, this message translates to:
  /// **'The other phones and computers that opened it will stop getting this phone’s changes, and what is entered on them won’t reach this phone. Each will have its own ledger from then on. The file in the folder stays there.'**
  String get phoneShareBackAskOthers;

  /// Phone Settings: Appearance and Language follow what the phone itself is set to.
  ///
  /// In en, this message translates to:
  /// **'Same as this phone'**
  String get languageSameAsPhone;

  /// Phone Settings: fills {system} in 'Showing dark now · changes when {system} does'.
  ///
  /// In en, this message translates to:
  /// **'the phone'**
  String get thePhone;

  /// Phone Settings: the card with this phone's name.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get phoneSettingsThisPhone;

  /// Phone Settings: label of the box for this phone's name.
  ///
  /// In en, this message translates to:
  /// **'Name for this phone'**
  String get phoneSettingsName;

  /// Phone Settings: under the name box.
  ///
  /// In en, this message translates to:
  /// **'Shown beside what you enter on this phone, wherever your ledger is opened.'**
  String get phoneSettingsNameNote;

  /// Phone Settings: the Security card's note.
  ///
  /// In en, this message translates to:
  /// **'Your ledger and backups are encrypted. Your recovery key opens them on another phone or computer. BetterBudget doesn’t keep a copy of the key.'**
  String get phoneSecurityNote;

  /// Phone Settings: button beside an archived account, bringing it back to the Accounts page.
  ///
  /// In en, this message translates to:
  /// **'Show in Accounts'**
  String get phoneShowInAccounts;

  /// Phone Settings: snack bar after an archived account is shown in Accounts again.
  ///
  /// In en, this message translates to:
  /// **'{name} back in Accounts'**
  String phoneBackInAccounts(String name);

  /// Phone Settings: toast after Had before the budget is saved; left is the budget's Not assigned after it, such as ₮2,500,000 or −₮300,000.
  ///
  /// In en, this message translates to:
  /// **'Had before the budget: {amount} · Left to assign is now {left}'**
  String settingsHadBeforeSetLeft(String amount, String left);

  /// Phone Settings: the label of Had before the budget when the budget has more than one currency; currency is its code, such as USD.
  ///
  /// In en, this message translates to:
  /// **'Had before the budget, in {currency}'**
  String settingsHadBeforeIn(String currency);

  /// Phone, Backups page: a copy kept on the phone, saved just before Settings' Start over erased the ledger. when reads Today 08:10.
  ///
  /// In en, this message translates to:
  /// **'{when} · saved before Start over'**
  String phoneCopyBeforeStartOver(String when);

  /// The ledger's first budget, until the person names it (#675).
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get budgetsFirstName;

  /// Small label over the open budget's name at the top of the sidebar (#675).
  ///
  /// In en, this message translates to:
  /// **'Budget'**
  String get budgetsSwitcherLabel;

  /// Settings card listing the ledger's budgets (#675).
  ///
  /// In en, this message translates to:
  /// **'Budgets'**
  String get settingsBudgetsTitle;

  /// Under the Budgets card's title (#675).
  ///
  /// In en, this message translates to:
  /// **'Each account and category belongs to one budget. A new one goes into the budget that\'s open.'**
  String get settingsBudgetsHint;

  /// Button that opens the New budget window (#675).
  ///
  /// In en, this message translates to:
  /// **'New budget…'**
  String get budgetsNew;

  /// Title of the window that makes a budget (#675).
  ///
  /// In en, this message translates to:
  /// **'New budget'**
  String get budgetsNewTitle;

  /// Label of a budget's name field (#675).
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get budgetsName;

  /// Makes the budget typed in the New budget window (#675).
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get budgetsAdd;

  /// On a budget's row in Settings' Budgets card (not the first budget's): opens the Delete budget window (#675).
  ///
  /// In en, this message translates to:
  /// **'Delete…'**
  String get budgetsDelete;

  /// Title of the Delete budget window.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String budgetsDeleteTitle(String name);

  /// In the Delete budget window: the budget's open accounts by name, and what they hold together (each currency apart, e.g. '₮500,000').
  ///
  /// In en, this message translates to:
  /// **'{name} accounts: {names}, holding {held}.'**
  String budgetsDeleteAccounts(String name, String names, String held);

  /// In the Delete budget window, when the budget has no accounts.
  ///
  /// In en, this message translates to:
  /// **'{name} has no accounts.'**
  String budgetsDeleteNoAccounts(String name);

  /// In the Delete budget window: how many categories the budget has and how many rows are in its accounts.
  ///
  /// In en, this message translates to:
  /// **'{name} has {categories, plural, =0{no categories} =1{1 category} other{{categories} categories}} and {rows, plural, =0{no rows} =1{1 row} other{{rows} rows}}.'**
  String budgetsDeleteCounts(String name, int categories, int rows);

  /// First choice in the Delete budget window, the default: the budget goes, its accounts, categories and rows join the first budget ({first}, e.g. Household).
  ///
  /// In en, this message translates to:
  /// **'Move {name} accounts and categories into {first}'**
  String budgetsDeleteMove(String name, String first);

  /// Under the Move choice.
  ///
  /// In en, this message translates to:
  /// **'Every row stays, counted on the {first} Budget page from then on.'**
  String budgetsDeleteMoveLine(String first);

  /// Under the Move choice, when categories of the same name are in both budgets.
  ///
  /// In en, this message translates to:
  /// **'{first} already has {names}, so {first} will have two of each, which can be merged.'**
  String budgetsDeleteTwins(String first, String names);

  /// Second choice in the Delete budget window: the budget's accounts, categories and rows are deleted with it.
  ///
  /// In en, this message translates to:
  /// **'Delete {name} accounts, categories and rows'**
  String budgetsDeleteAll(String name);

  /// Under the Delete accounts, categories and rows choice: what goes, read on its own.
  ///
  /// In en, this message translates to:
  /// **'{rows, plural, =0{{name} accounts have no rows to delete.} =1{The 1 row in {name} accounts is deleted, reconciled or not.} other{All {rows} rows in {name} accounts are deleted, reconciled ones included.}}'**
  String budgetsDeleteAllLine(String name, int rows);

  /// Under the Delete accounts, categories and rows choice, when money moved between this budget and another.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transfer between {name} and another budget stays on the other budget\'s side.} other{{count} transfers between {name} and another budget stay on the other budget\'s side.}}'**
  String budgetsDeleteTransfers(String name, int count);

  /// Last line of the Delete budget window.
  ///
  /// In en, this message translates to:
  /// **'Undo brings {name} back with everything in it.'**
  String budgetsDeleteUndo(String name);

  /// The Delete budget window's line above the box where the budget's name is typed before Delete works, as GitHub asks before a repository is deleted.
  ///
  /// In en, this message translates to:
  /// **'To confirm, type “{name}” in the box below.'**
  String budgetsDeleteTypeName(String name);

  /// The Delete budget window's button that deletes it.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}'**
  String budgetsDeleteButton(String name);

  /// Toast and undo label after a budget is deleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted'**
  String budgetsDeleted(String name);

  /// Closes the New budget window without making one (#675).
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get budgetsCancel;

  /// Button beside a budget in Settings that opens it (#675).
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get budgetsOpen;

  /// Beside the budget that is open, in Settings (#675).
  ///
  /// In en, this message translates to:
  /// **'Open now'**
  String get budgetsIsOpen;

  /// Undo-menu label after a budget is made (#675).
  ///
  /// In en, this message translates to:
  /// **'New budget {name}'**
  String budgetsMade(String name);

  /// Settings: the Budget card's title while the ledger has more than one budget; its choices are the open budget's (#675).
  ///
  /// In en, this message translates to:
  /// **'Budget: {name}'**
  String settingsBudgetTitleNamed(String name);

  /// Sidebar section and page title (#704), Reports (owner, 2026-12-02): what went out over a month or a span picked, by category. The page's own heading says it is spending. Also the phone's link to it on Accounts.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get ledgerSectionSpending;

  /// Short month names separated by |, under the columns of a category's spending over several months (#704).
  ///
  /// In en, this message translates to:
  /// **'Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec'**
  String get monthShortNames;

  /// Spending page (#704): a choice of span, one calendar month, moved by the arrows beside it.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get spendingMonth;

  /// Spending page (#704): a choice of span, three calendar months, moved by the arrows beside it.
  ///
  /// In en, this message translates to:
  /// **'3 months'**
  String get spendingQuarter;

  /// Spending page (#704): a choice of span, one calendar year, moved by the arrows beside it.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get spendingYear;

  /// Spending page (#704): a choice of span, any first and last day the person types or picks.
  ///
  /// In en, this message translates to:
  /// **'Custom…'**
  String get spendingCustom;

  /// Spending page (#704): tooltip of the arrow that moves the span back by its own length.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get spendingEarlier;

  /// Spending page (#704): tooltip of the arrow that moves the span forward by its own length.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get spendingLater;

  /// Spending page (#704): three months in one year, like 'September – November 2026'. {from} and {to} are month names.
  ///
  /// In en, this message translates to:
  /// **'{from} – {to} {year}'**
  String spendingMonthsSpan(String from, String to, String year);

  /// Spending page (#704): three months across two years, like 'November 2026 – January 2027'.
  ///
  /// In en, this message translates to:
  /// **'{from} {fromYear} – {to} {toYear}'**
  String spendingMonthsSpanYears(
    String from,
    String fromYear,
    String to,
    String toYear,
  );

  /// Spending page (#704): a span the person picked, first and last day as dates, like '2026.09.15 – 2026.11.10'.
  ///
  /// In en, this message translates to:
  /// **'{from} – {to}'**
  String spendingDatesSpan(String from, String to);

  /// Spending page (#704), Custom…: the label before the span's first day.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get spendingFrom;

  /// Spending page (#704), Custom…: the label before the span's last day.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get spendingTo;

  /// Spending page (#704): over the total of what went out. {span} is like 'November 2026', '2026' or two dates.
  ///
  /// In en, this message translates to:
  /// **'Spent in {span}'**
  String spendingSpentIn(String span);

  /// Spending page (#704): the span shown has no money out at all.
  ///
  /// In en, this message translates to:
  /// **'Nothing was spent in {span}.'**
  String spendingNothing(String span);

  /// Spending page (#704): the line for money out still in Not categorized (or in a category since deleted). Clicking it shows those rows.
  ///
  /// In en, this message translates to:
  /// **'Not yet in a category'**
  String get spendingLoose;

  /// Spending page (#704): the link back from one category to every category.
  ///
  /// In en, this message translates to:
  /// **'All spending'**
  String get spendingAll;

  /// Spending page (#704): over one category's total. {category} is its name.
  ///
  /// In en, this message translates to:
  /// **'Spent on {category} in {span}'**
  String spendingOnIn(String category, String span);

  /// Spending page (#704), one category: what was assigned to it within the span, under what it spent.
  ///
  /// In en, this message translates to:
  /// **'{amount} was assigned to it in {span}.'**
  String spendingAssigned(String amount, String span);

  /// Spending page (#704), one category: opens All accounts on its rows in the span.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show the row} other{Show the {count} rows}}'**
  String spendingShowRows(int count);

  /// Spending page (#704), one category: the heading over its payees, most first.
  ///
  /// In en, this message translates to:
  /// **'Where it went'**
  String get spendingWhere;

  /// Spending page (#704), one category: the line for its rows with no payee.
  ///
  /// In en, this message translates to:
  /// **'No payee'**
  String get spendingNoPayee;

  /// Reports page (#704): under the span when it reaches back before the budget's first day; the figures start that day. {date} is like 2026.11.01.
  ///
  /// In en, this message translates to:
  /// **'The budget began on {date}. Spending before then isn\'t counted here.'**
  String spendingBeganNote(String date);

  /// Reports page (#704), one category's Where it went: payments on more than one credit card or loan counted in this category, together.
  ///
  /// In en, this message translates to:
  /// **'Payments on cards and loans'**
  String get spendingCardPayments;

  /// Reports page (#704): the heading over what was spent out of the Safety net, set apart from everyday spending under it (owner, 2026-12-02). A Fund or Goal is among everyday spending.
  ///
  /// In en, this message translates to:
  /// **'Spent from savings'**
  String get spendingFromSavings;

  /// Reports page (#704): the view switch, every category as a bar, most first.
  ///
  /// In en, this message translates to:
  /// **'Bars'**
  String get spendingViewBars;

  /// Reports page (#704): the view switch, every category as a slice of a pie (the owner's word: 'pie charts or something').
  ///
  /// In en, this message translates to:
  /// **'Pie'**
  String get spendingViewPie;

  /// Reports page, Pie (#704): the slice and line for the categories past the five biggest together. A click on the line shows each of them.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Everything else: 1 more} other{Everything else: {count} more}}'**
  String spendingEverythingElse(int count);

  /// Reports page, Pie, one category (#704): the slice and line for the payees past the five biggest together. A click on the line shows each of them.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Everyone else: 1 more} other{Everyone else: {count} more}}'**
  String spendingEveryoneElse(int count);

  /// Reports page (#704): the view switch, what went out each week (a month or less) or each month (longer) as columns, over the list.
  ///
  /// In en, this message translates to:
  /// **'Over time'**
  String get spendingViewTime;

  /// Reports page, Over time (#704): under the columns when they are months; the months shown, the one today is in counted as far as it has gone.
  ///
  /// In en, this message translates to:
  /// **'{amount} a month on average'**
  String spendingAverageMonth(String amount);

  /// Reports page, Over time (#704): under the columns when they are weeks.
  ///
  /// In en, this message translates to:
  /// **'{amount} a week on average'**
  String spendingAverageWeek(String amount);

  /// Budget page, beside the Recurring payments heading (owner, 2026-12-02, sketch A with the total): what this pay period's recurring payments still ask to be assigned, before the next paycheck. {date} is the next payday, like 12.10.
  ///
  /// In en, this message translates to:
  /// **'{amount} still to set aside before your {date} paycheck'**
  String planRecurringToSetAsidePay(String amount, String date);

  /// Budget page, beside the Recurring payments heading (owner, 2026-12-02): what this month's recurring payments still ask to be assigned. {month} is like December.
  ///
  /// In en, this message translates to:
  /// **'{amount} still to set aside in {month}'**
  String planRecurringToSetAsideMonth(String amount, String month);

  /// An account's ⋯: opens Move to budget's window; shown while there are two budgets or more (#685).
  ///
  /// In en, this message translates to:
  /// **'Move to budget…'**
  String get accountMoveMenu;

  /// Move to budget's window: its title (#685).
  ///
  /// In en, this message translates to:
  /// **'Move {account} to {budget}?'**
  String accountMoveTitle(String account, String budget);

  /// Move to budget's window: what happens to the account's rows, past months included (#685, owner's pick: all of them move).
  ///
  /// In en, this message translates to:
  /// **'{rows, plural, =0{It has no rows yet. From now on it is {budget}\'s, and its spending counts there.} =1{Its 1 row goes with it: from now on it counts in {budget}\'s Budget, in the month it was spent, and no longer in {from}\'s.} other{Its {rows} rows go with it: from now on they count in {budget}\'s Budget, each in the month it was spent, and no longer in {from}\'s.}}'**
  String accountMoveRows(int rows, String budget, String from);

  /// Move to budget's window: categories the other budget already has, which the rows go under.
  ///
  /// In en, this message translates to:
  /// **'In {budget} they go under its own {names}.'**
  String accountMoveFiled(String budget, String names);

  /// Move to budget's window: categories the other budget doesn't have, made for the rows; the assigned money stays in the budget it leaves.
  ///
  /// In en, this message translates to:
  /// **'{budget} gets new categories for them: {names}. What {from} assigned to its own stays there.'**
  String accountMoveMade(String budget, String names, String from);

  /// Move to budget's window: the budget it leaves' categories that this account paid, and the account that pays them now (one sentence per account).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{names} is paid from {account}. From now on {payer} pays it.} other{{names} are paid from {account}. From now on {payer} pays them.}}'**
  String accountMoveRepaid(
    int count,
    String names,
    String account,
    String payer,
  );

  /// Move to budget's window: categories this account paid, with no other account in their budget and currency to pay them.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{names} is paid from {account}. {from} has no other account in its currency, so it is paid from none until you pick one in its Edit.} other{{names} are paid from {account}. {from} has no other account in their currency, so they are paid from none until you pick one in their Edit.}}'**
  String accountMoveRepaidNone(
    int count,
    String names,
    String account,
    String from,
  );

  /// Move to budget's window: the button that moves it.
  ///
  /// In en, this message translates to:
  /// **'Move to {budget}'**
  String accountMoveAction(String budget);

  /// The toast after Move to budget, with Undo.
  ///
  /// In en, this message translates to:
  /// **'{account} moved to {budget}'**
  String accountMoved(String account, String budget);

  /// Move to budget's window: one category in a list, with what the account's rows spent there.
  ///
  /// In en, this message translates to:
  /// **'{name} ({amount})'**
  String accountMoveCategoryAmount(String name, String amount);

  /// Move to budget's window: rows older than the other budget's first day (owner's pick, #685).
  ///
  /// In en, this message translates to:
  /// **'{rows, plural, =1{1 of its rows, {amount}, is from before {budget} began on {date}, so it counts in neither budget.} other{{rows} of its rows, {amount}, are from before {budget} began on {date}, so they count in neither budget.}}'**
  String accountMoveBefore(int rows, String amount, String budget, String date);

  /// Move to budget's window: a box that moves the other budget's first day back to the account's oldest row (owner's pick, #685).
  ///
  /// In en, this message translates to:
  /// **'Start {budget} on {date} instead, so they count there'**
  String accountMoveStartEarlier(String budget, String date);

  /// Move to budget's window: the Income the account received, which moves with it.
  ///
  /// In en, this message translates to:
  /// **'{amount} it received as Income counts in {budget} from now on, not in {from}.'**
  String accountMoveIncome(String amount, String budget, String from);

  /// Move to budget's window: the pay schedules paid into the account, which count in the other budget from now on (owner's pick, 2026-12-04, #719).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The paycheck set up to come into {account} goes with it: from now on it is {budget}\'s income, not {from}\'s.} other{The {count} paychecks set up to come into {account} go with it: from now on they are {budget}\'s income, not {from}\'s.}}'**
  String accountMovePay(int count, String account, String budget, String from);

  /// Move to budget's window: every paycheck of the budget it leaves goes with the account.
  ///
  /// In en, this message translates to:
  /// **'{from} will have no paychecks left to budget by.'**
  String accountMovePayNoneLeft(String from);

  /// Move to budget's window: the budget it leaves' recurring payments that come on a payday that goes with the account.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{names} is set to come on that payday, which will be {budget}\'s.} other{{names} are set to come on that payday, which will be {budget}\'s.}}'**
  String accountMovePayFollowers(int count, String names, String budget);

  /// Move to budget's window: the budget it leaves follows its accounts for Had before the budget, so loses what the account held on its first day.
  ///
  /// In en, this message translates to:
  /// **'{budget}\'s Had before the budget goes down by {amount}, which this account held when {budget} began.'**
  String accountMoveHadDown(String budget, String amount);

  /// Move to budget's window: the budget it goes into follows its accounts for Had before the budget, so gains what the account held on its first day.
  ///
  /// In en, this message translates to:
  /// **'{budget}\'s Had before the budget goes up by {amount}, which this account held when {budget} began.'**
  String accountMoveHadUp(String budget, String amount);

  /// Move to budget's window: a budget whose Had before the budget was typed in Settings doesn't follow the move.
  ///
  /// In en, this message translates to:
  /// **'{budget}\'s Had before the budget stays {had}, as typed in Settings, though this account held {amount} when {budget} began. Change it in Settings, under Budget, if it should.'**
  String accountMoveHadTyped(String budget, String had, String amount);

  /// Move to budget's window: payments into a card from the budget it leaves, counted under the card's payment category there (owner's pick, #685).
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment into it from {from}\'s accounts, {amount}, is spent under {category} in {from}, and is money in for {budget}.} other{{count} payments into it from {from}\'s accounts, {amount}, are spent under {category} in {from}, and are money in for {budget}.}}'**
  String accountMovePaymentsUnder(
    int count,
    String amount,
    String from,
    String category,
    String budget,
  );

  /// Move to budget's window: payments into the account from the budget it leaves, which become money between the budgets.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 payment into it from {from}\'s accounts, {amount}, becomes money {from} spent, with no category until you pick one on its row, and money in for {budget}.} other{{count} payments into it from {from}\'s accounts, {amount}, become money {from} spent, with no category until you pick one on each row, and money in for {budget}.}}'**
  String accountMovePaymentsLoose(
    int count,
    String amount,
    String from,
    String budget,
  );

  /// Move to budget's window: money the account sent to the budget it leaves, which becomes money between the budgets.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transfer from it into {from}\'s accounts, {amount}, becomes money {budget} spent, with no category until you pick one, and Income in {from}.} other{{count} transfers from it into {from}\'s accounts, {amount}, become money {budget} spent, with no category until you pick one, and Income in {from}.}}'**
  String accountMoveBetween(
    int count,
    String amount,
    String budget,
    String from,
  );

  /// Move to budget's window: a box for each recurring payment the account pays (owner's pick, #685). Unticked, it stays and another account pays it.
  ///
  /// In en, this message translates to:
  /// **'Move {category}\'s recurring payment to {budget} too, still paid from {account}'**
  String accountMoveRecurringWith(
    String category,
    String budget,
    String account,
  );

  /// Button above the register, after the filter tabs: opens what can be done to every ticked row. Dim until a row's box is ticked
  ///
  /// In en, this message translates to:
  /// **'Bulk actions'**
  String get rowsBulkActions;

  /// The Bulk actions button once rows are ticked: count is how many
  ///
  /// In en, this message translates to:
  /// **'Bulk actions ({count})'**
  String rowsBulkActionsCount(int count);

  /// Bulk actions menu: count is how many ticked rows are uncleared
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mark 1 transaction cleared} other{Mark {count} transactions cleared}}'**
  String rowsBulkMarkCleared(int count);

  /// Bulk actions menu: count is how many ticked rows are cleared
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Mark 1 transaction uncleared} other{Mark {count} transactions uncleared}}'**
  String rowsBulkMarkUncleared(int count);

  /// Bulk actions menu: opens the category list; splits and transfers aren't counted
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Categorize 1 transaction…} other{Categorize {count} transactions…}}'**
  String rowsBulkCategorize(int count);

  /// Bulk actions menu: opens a list of accounts to move them to (they were entered in the wrong account). Not a transfer
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Move 1 transaction to…} other{Move {count} transactions to…}}'**
  String rowsBulkMoveTo(int count);

  /// Bulk actions menu, in coral: reconciled rows aren't counted
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete 1 transaction} other{Delete {count} transactions}}'**
  String rowsBulkDelete(int count);

  /// Toast after Bulk actions' Delete, with Undo
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction deleted} other{{count} transactions deleted}}'**
  String ledgerBulkDeleted(int count);

  /// Toast after Bulk actions' Mark cleared, with Undo
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction marked cleared} other{{count} transactions marked cleared}}'**
  String ledgerBulkCleared(int count);

  /// Toast after Bulk actions' Mark uncleared, with Undo
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction marked uncleared} other{{count} transactions marked uncleared}}'**
  String ledgerBulkUncleared(int count);

  /// Toast after Bulk actions' Categorize, with Undo
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction filed under {category}} other{{count} transactions filed under {category}}}'**
  String ledgerBulkFiled(int count, String category);

  /// Toast after Bulk actions' Move to, with Undo
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transaction moved to {account}} other{{count} transactions moved to {account}}}'**
  String ledgerBulkMoved(int count, String account);

  /// Part of a Bulk actions toast, after " · ": ticked rows a statement locks, left as they were
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 reconciled transaction kept} other{{count} reconciled transactions kept}}'**
  String ledgerBulkKeptReconciled(int count);

  /// Part of the Bulk actions Categorize toast, after " · ": they have no one category to change
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 split or transfer left as it was} other{{count} splits and transfers left as they were}}'**
  String ledgerBulkKeptSplits(int count);

  /// Part of the Bulk actions Move toast, after " · ": reconciled, an opening balance, or already in that account
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 couldn’t move} other{{count} couldn’t move}}'**
  String ledgerBulkCouldntMove(int count);

  /// Part of the Bulk actions Delete toast, after " · ", or alone when nothing else went: rows taken out of an opening balance are deleted one at a time, where the popup offers to put them back
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 taken out of an opening balance kept: delete it on its own} other{{count} taken out of an opening balance kept: delete each on its own}}'**
  String ledgerBulkKeptOpening(int count);

  /// Coral button on a reconciled row's bar, in its right-click menu and in its editor (#778): opens a warning naming the reconciles that deleting takes back
  ///
  /// In en, this message translates to:
  /// **'Delete…'**
  String get rowsDeleteLocked;

  /// Title of the warning before deleting a reconciled row. name is its payee
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String ledgerDeleteLockedTitle(String name);

  /// The warning's text before deleting a reconciled row (owner, 2026-12-15: plain English, "reconcile" never a noun). name is its payee, first the date of the statement it is part of, dates every reconciliation undone (month.day, oldest first, joined by commas)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{name} is part of the statement you reconciled on {first}. Deleting it undoes that reconciliation, and you’ll need to reconcile the statement again.} other{{name} is part of the statement you reconciled on {first}. Deleting it undoes the reconciliations of {dates}, since each later one builds on it, and you’ll need to reconcile those {count} statements again.}}'**
  String ledgerDeleteTakesBack(
    int count,
    String name,
    String first,
    String dates,
  );

  /// The warning's coral button: deletes the reconciled row and takes back the reconciles, with Undo
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Delete and undo the reconciliation} other{Delete and undo {count} reconciliations}}'**
  String ledgerDeleteLockedAction(int count);

  /// Computer's entry row (under Amount) and the phone's Ledger (beside the amount, stacked): one side of a two-part switch, Money out | Money in. Money out is a purchase or a bill. Mongolian: Гарсан (not Зарлага, so the pair doesn't read as a category).
  ///
  /// In en, this message translates to:
  /// **'Money out'**
  String get entryMoneyOut;

  /// The other side of the Money out | Money in switch: a refund (money back to a spending category) or income. Mongolian: Орсон, not Орлого, which is the Income category's name: someone recording a refund would then pick Income in the list.
  ///
  /// In en, this message translates to:
  /// **'Money in'**
  String get entryMoneyIn;

  /// Forecast, the key above the chart, while the first worst-case switch is on (#760): what's left in day-to-day categories (groceries, gas, household) goes out at once, today and on the first day of each later month, not a day at a time. Same chip as planRailSpend; the words say the switch is on so it can't be forgotten.
  ///
  /// In en, this message translates to:
  /// **'Spending −{amount}, all at once'**
  String planRailSpendAtOnce(String amount);

  /// Forecast, the key above the chart, only while the second worst-case switch is on (#760): everything in As needed categories built up for something later and in Savings goals, paid from this account (car repairs, Tsagaan Sar) counted as spent today.
  ///
  /// In en, this message translates to:
  /// **'Money put aside −{amount}, all at once'**
  String planRailFunds(String amount);

  /// Forecast, the box that opens from the “Spending” chip: the first worst-case switch, a checkbox (#760). On, everything left in day-to-day categories comes out today instead of a little each day. Read as what happens, not an order.
  ///
  /// In en, this message translates to:
  /// **'Spend what\'s left today'**
  String get planWorstAtOnce;

  /// Forecast, under planWorstAtOnce: which categories it takes and how much today; later months go out whole on their first day. names is a list of category names.
  ///
  /// In en, this message translates to:
  /// **'{names}: {amount} today, then each month\'s whole amount on its 1st.'**
  String planWorstAtOnceMonth(String names, String amount);

  /// As planWorstAtOnceMonth, for a budget that runs by paycheck rather than by month.
  ///
  /// In en, this message translates to:
  /// **'{names}: {amount} today, then each pay period\'s whole amount on its first day.'**
  String planWorstAtOncePay(String names, String amount);

  /// Forecast, a gray sentence under the chart (#417), on the computer and the phone: money saved in the Safety net, As needed categories built up for something later, Savings goals and dated costs is still in the balance the line draws, although it isn't there to spend. names is a list of category names.
  ///
  /// In en, this message translates to:
  /// **'{amount} of the money in this forecast is put aside for later: {names}.'**
  String forecastPutAside(String amount, String names);

  /// In place of forecastPutAside when the categories hold more than the account they are paid from has today (#417): the money may be in another account, or may have been spent. names is a list of category names.
  ///
  /// In en, this message translates to:
  /// **'{amount} is put aside for later in {names}, more than {account} holds today. If the money is in another account, change “Account paid from”.'**
  String forecastPutAsideMore(String amount, String names, String account);

  /// Forecast, under the chart of the account pay goes into (#417): the Safety net has money and no Paid from account, and there are several bank accounts it could be in. Paid from is the field in the category's Edit. name is the Safety net's name.
  ///
  /// In en, this message translates to:
  /// **'{amount} is put aside in {name}. To show which account holds that money, choose “Account paid from” in {name}.'**
  String forecastPutAsideNoAccount(String amount, String name);

  /// Forecast, the box that opens from the “Spending” chip: the second worst-case switch, a checkbox (#760). On, everything in As needed categories built up for something later and in Savings goals paid from this account is counted as spent today. Shown only while one of them has money in it.
  ///
  /// In en, this message translates to:
  /// **'Count the money put aside as spent today'**
  String get planWorstFunds;

  /// Forecast, under planWorstFunds: the categories it takes and what is in them now. names is a list of category names.
  ///
  /// In en, this message translates to:
  /// **'{names}: {amount}.'**
  String planWorstFundsSay(String names, String amount);

  /// A list of category names cut short: the first three, then how many more. Used inside planWorstAtOnceMonth, planWorstAtOncePay and planWorstFundsSay.
  ///
  /// In en, this message translates to:
  /// **'{names} and {count} more'**
  String planNamesMore(String names, int count);

  /// Forecast, in coral above the card's title, only when the worst-case switches are what make the balance go to zero or below (without them it holds up) (#760). A real shortfall says planShortAhead instead.
  ///
  /// In en, this message translates to:
  /// **'Short {amount} on {date} if you spend it all today.'**
  String planWorstShort(String amount, String date);

  /// Forecast chart: the name written inside the shaded band where it is widest, the same name as the “Spending” chip in the key (#760: a first-time reader could not tell what the band was).
  ///
  /// In en, this message translates to:
  /// **'Spending'**
  String get planBandName;

  /// Forecast, the ⓘ beside the word Forecast, in place of planForecastWhatBand while the first worst-case switch is on (#760).
  ///
  /// In en, this message translates to:
  /// **'The shaded band is the budget’s money that is spent each month, all of what’s left going out at once.'**
  String get planForecastWhatBandAtOnce;

  /// Forecast chart: the small card shown while the pointer is on the shaded band (#760), listing what makes it up, each category with its amount. date is the forecast's last day.
  ///
  /// In en, this message translates to:
  /// **'Spending, before {date}'**
  String planBandCardTitle(String date);

  /// The phone's worst-case sheet (#760): closes it. Each tick is already saved.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get planWorstDone;

  /// Sidebar and the phone's Accounts, under an account, when only the forecast's worst-case switches make it run out (#760): the line itself says so, so a switch left on can't pass for a real warning.
  ///
  /// In en, this message translates to:
  /// **'Runs out on {date} if spent now'**
  String planRunsOutIfSpent(String date);

  /// As planRunsOutIfSpent when that day is today.
  ///
  /// In en, this message translates to:
  /// **'Runs out today if spent now'**
  String get planRunsOutTodayIfSpent;

  /// As planWorstShort when only the second switch (the money put aside) is on.
  ///
  /// In en, this message translates to:
  /// **'Short {amount} on {date} if the money put aside is spent today.'**
  String planWorstShortFunds(String amount, String date);

  /// The phone's Move money sheet, going out: a category that needs more than this one has.
  ///
  /// In en, this message translates to:
  /// **'needs {need}, a tap moves {amount}'**
  String phoneMoveNeedsGets(String need, String amount);

  /// The phone's Move money sheet, over the list, coming in: one tap on a line moves the money.
  ///
  /// In en, this message translates to:
  /// **'Tap where the {amount} comes from'**
  String phoneMoveTapFrom(String amount);

  /// The phone's Move money sheet, over the list, going out: one tap on a line moves the money.
  ///
  /// In en, this message translates to:
  /// **'Tap where the {amount} goes'**
  String phoneMoveTapTo(String amount);

  /// Budget page and phone Budget, a second line under a repeating savings goal's row after its date (#425): money left in the category from the date that passed, kept apart from what's saved for the next one. form: year (a yearly goal while the passed date is in this calendar year), years (a yearly goal after New Year: last is the year number, 2026), other (any other repeat: last is the passed date, 06.30). Like: ₮500,000 left to spend on Christmas this year.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{{amount} left to spend on {name} this year} years{{amount} left to spend on {name} {last}} other{{amount} left to spend on {name} for {last}}}'**
  String goalLeftToSpend(String form, String amount, String name, String last);

  /// Button beside goalLeftToSpend (#425, the owner's own words): opens a message that moves what's left to the next date. form as in goalLeftToSpend.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{I\'m done spending on {name} this year} years{I\'m done spending on {name} {last}} other{I\'m done spending on {name} for {last}}}'**
  String goalDoneSpending(String form, String name, String last);

  /// Budget page and phone Budget, the line under a repeating savings goal's row after its date, when nothing of that date is left in the category but the forecast of its Paid from account (a bank account, a wallet or a card) still counts the rest of the goal's amount as going to be spent (#819). The goalDoneSpending button follows it; where spending also ran over, it follows goalRanOver. amount is what is still expected on top of what was bought. form as in goalLeftToSpend. Like: TDB Checking’s forecast still expects you to spend ₮1,500,000 more on Tsagaan Sar this year.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{{account}’s forecast still expects you to spend {amount} more on {name} this year.} years{{account}’s forecast still expects you to spend {amount} more on {name} {last}.} other{{account}’s forecast still expects you to spend {amount} more on {name} for {last}.}}'**
  String goalStillExpected(
    String form,
    String account,
    String amount,
    String name,
    String last,
  );

  /// Toast after goalDoneSpending is pressed beside goalStillExpected, with Undo; also what follows Undone and Redone (#819). Nothing moves: the forecast stops expecting the rest. The sentence of goalStillExpected with one change. form as in goalLeftToSpend.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{{account}’s forecast stopped expecting you to spend {amount} more on {name} this year} years{{account}’s forecast stopped expecting you to spend {amount} more on {name} {last}} other{{account}’s forecast stopped expecting you to spend {amount} more on {name} for {last}}}'**
  String goalDoneSpendingUndo(
    String form,
    String account,
    String amount,
    String name,
    String last,
  );

  /// Title of the message goalDoneSpending opens (#425). form as in goalLeftToSpend.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{Move what\'s left from {name} this year to {name} next year?} years{Move what\'s left from {name} {last} to {name} {next}?} other{Move what\'s left from {name} for {last} to {name} for {next}?}}'**
  String goalMoveTitle(String form, String name, String last, String next);

  /// The message's first sentence (#425): what moves and what the next date then has. Nothing moves between categories: it stays in the same one, and counts for the next date.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{The {amount} left from {name} this year will count toward {name} next year, which will then have {ready} of {whole} ready.} years{The {amount} left from {name} {last} will count toward {name} {next}, which will then have {ready} of {whole} ready.} other{The {amount} left from {name} for {last} will count toward {name} for {next}, which will then have {ready} of {whole} ready.}}'**
  String goalMoveBody(
    String form,
    String amount,
    String name,
    String last,
    String next,
    String ready,
    String whole,
  );

  /// The message's second sentence (#425), when Budget is by the month: the next date's new monthly part.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{{name} next year will need {now} a month instead of {was}.} years{{name} {next} will need {now} a month instead of {was}.} other{{name} for {next} will need {now} a month instead of {was}.}}'**
  String goalMoveNeedsMonth(
    String form,
    String name,
    String next,
    String now,
    String was,
  );

  /// As goalMoveNeedsMonth, when Budget is by pay period.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{{name} next year will need {now} a paycheck instead of {was}.} years{{name} {next} will need {now} a paycheck instead of {was}.} other{{name} for {next} will need {now} a paycheck instead of {was}.}}'**
  String goalMoveNeedsPay(
    String form,
    String name,
    String next,
    String now,
    String was,
  );

  /// The message's button (#425): says the whole act with the amount and where it goes.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{Move {amount} to {name} next year} years{Move {amount} to {name} {next}} other{Move {amount} to {name} for {next}}}'**
  String goalMoveButton(String form, String amount, String name, String next);

  /// Toast after the move, with Undo; also what Undo and Redo name (#425).
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{Moved {amount} to {name} next year} years{Moved {amount} to {name} {next}} other{Moved {amount} to {name} for {next}}}'**
  String goalLeftMovedUndo(
    String form,
    String amount,
    String name,
    String next,
  );

  /// Budget page and phone Budget, under a repeating savings goal's row, in the period spending ran past the money from its last date (#425): that much counts against the next one, whose part is worked out again.
  ///
  /// In en, this message translates to:
  /// **'{form, select, year{{name} this year ran {amount} over, so {amount} came out of {name} next year.} years{{name} {last} ran {amount} over, so {amount} came out of {name} {next}.} other{{name} for {last} ran {amount} over, so {amount} came out of {name} for {next}.}}'**
  String goalRanOver(
    String form,
    String name,
    String amount,
    String last,
    String next,
  );

  /// After goalRanOver, in the period the part changed (#425): the new part, then the one it was.
  ///
  /// In en, this message translates to:
  /// **'{now} a month · was {was}'**
  String goalWasMonth(String now, String was);

  /// As goalWasMonth, when Budget is by pay period.
  ///
  /// In en, this message translates to:
  /// **'{now} a paycheck · was {was}'**
  String goalWasPay(String now, String was);

  /// Settings: title of the card about programs on this computer that can ask the app to make changes (#801).
  ///
  /// In en, this message translates to:
  /// **'Programs on this computer'**
  String get settingsProgramsTitle;

  /// Settings, Programs card: the checkbox. Off at first.
  ///
  /// In en, this message translates to:
  /// **'Take in changes from programs on this computer'**
  String get settingsProgramsSwitch;

  /// Settings, Programs card: under the checkbox, what it lets a program do.
  ///
  /// In en, this message translates to:
  /// **'A program that has your recovery key can ask BetterBudget to make a change, such as adding a category or skipping a bill. Each change comes in with Undo, and nothing leaves this computer.'**
  String get settingsProgramsNote;

  /// Message after the app took in a program's changes (#801). program is the name the program gives itself, such as Claude. Undo is beside it.
  ///
  /// In en, this message translates to:
  /// **'Changes from {program} are in.'**
  String programChangesIn(String program);

  /// What Undo takes back, in the Edit menu's Undo: the program's changes as one.
  ///
  /// In en, this message translates to:
  /// **'Changes from {program}'**
  String programChangesUndo(String program);

  /// A program's changes couldn't all be made; none were kept. Details says why.
  ///
  /// In en, this message translates to:
  /// **'Changes from {program} didn’t go in, so nothing changed.'**
  String programChangesFailed(String program);

  /// A file of changes from a program that wasn't made with this ledger's recovery key.
  ///
  /// In en, this message translates to:
  /// **'A program’s changes don’t open with this ledger’s key, so nothing changed.'**
  String get programWrongKey;

  /// A program asked for changes the budget already had.
  ///
  /// In en, this message translates to:
  /// **'Changes from {program} were in the budget already, so nothing changed.'**
  String programNothingNew(String program);

  /// Shown at the next start when the app closed partway through a program's file (#801).
  ///
  /// In en, this message translates to:
  /// **'BetterBudget closed while it was taking in a program’s changes, so some of them may be in the budget. Check the budget before sending them again.'**
  String get programClosedHalfway;

  /// A program's change failed and taking back the ones before it also failed; what's left is one change with Undo.
  ///
  /// In en, this message translates to:
  /// **'Changes from {program} didn’t all go in, and some couldn’t be taken back. Undo takes back the ones that are in.'**
  String programPartlyIn(String program);

  /// Forecast, the key above the chart (#418): what the Savings goals paid from this account are expected to take out before the end, each whole on its Ready by date. A goal is spent by the household in several purchases, so it is not in Money out and has no row to confirm.
  ///
  /// In en, this message translates to:
  /// **'Savings goals −{amount}'**
  String planRailGoals(String amount);

  /// Forecast, the list of what's coming, after a savings goal's name (#418): its money is expected to be spent from this date, the goal's Ready by. Follows ' · '. Lowercase start in English. {date} is like 01.28.
  ///
  /// In en, this message translates to:
  /// **'savings goal, to spend from {date}'**
  String planGoalToSpend(String date);

  /// Forecast, the list of what's coming, after a savings goal's name (#418): its date has gone by and this much of it is not spent yet, so the forecast counts it today. Follows ' · '. Lowercase start in English.
  ///
  /// In en, this message translates to:
  /// **'savings goal, still to spend'**
  String get planGoalStill;

  /// Forecast, the card over a savings goal's mark on the chart, under its name (#418). {date} is like 01.28.
  ///
  /// In en, this message translates to:
  /// **'Savings goal, to spend from {date}'**
  String planGoalToSpendCard(String date);

  /// Forecast, the card over a savings goal's mark on the chart, under its name, once its date has gone by (#418).
  ///
  /// In en, this message translates to:
  /// **'Savings goal, still to spend'**
  String get planGoalStillCard;

  /// Category Edit and New category, beside a savings goal's Ready by date (#418): the forecast takes the money out on this day, so it should be the day the spending starts, not the holiday itself. {name} is the category, like Tsagaan Sar.
  ///
  /// In en, this message translates to:
  /// **'The day you start spending on {name}.'**
  String planReadyByNote(String name);

  /// As planReadyByNote, before the category has a name.
  ///
  /// In en, this message translates to:
  /// **'The day you start spending this money.'**
  String get planReadyByNoteNoName;

  /// Category Edit and New category, beside Paid from, for a savings goal (#418): what the account's forecast does with it. {account} is like TDB Checking, {amount} like ₮2,000,000, {date} like 01.28, {name} the category, like Tsagaan Sar.
  ///
  /// In en, this message translates to:
  /// **'{account}’s forecast takes {amount} out on {date}, less each purchase you enter in {name}.'**
  String planGoalPaidFromHint(
    String account,
    String amount,
    String date,
    String name,
  );

  /// As planGoalPaidFromHint, before the category has a name.
  ///
  /// In en, this message translates to:
  /// **'{account}’s forecast takes {amount} out on {date}, less each purchase you enter in this category.'**
  String planGoalPaidFromHintNoName(String account, String amount, String date);

  /// Category Edit and New category, beside Paid from, for a savings goal with no amount or no date yet (#418).
  ///
  /// In en, this message translates to:
  /// **'Enter the amount and the date, and {account}’s forecast takes the amount out on that date.'**
  String planGoalPaidFromHintNone(String account);

  /// As planGoalPaidFromHint, when Paid from is a credit card or loan: its forecast is what is owed, which goes up. {account} is like Golomt Visa.
  ///
  /// In en, this message translates to:
  /// **'{account}’s forecast adds {amount} to what is owed on {date}, less each purchase you enter in {name}.'**
  String planGoalPaidFromHintOwed(
    String account,
    String amount,
    String date,
    String name,
  );

  /// As planGoalPaidFromHintOwed, before the category has a name.
  ///
  /// In en, this message translates to:
  /// **'{account}’s forecast adds {amount} to what is owed on {date}, less each purchase you enter in this category.'**
  String planGoalPaidFromHintOwedNoName(
    String account,
    String amount,
    String date,
  );

  /// Sidebar, beside Ledger while its accounts are folded away, when a bank account runs out. Short: it shares the line. {date} is like 11.10.
  ///
  /// In en, this message translates to:
  /// **'Runs out {date}'**
  String forecastRunsOutTag(String date);

  /// The sum of a Projected Balance bar, the first line of the sum under the bars, for the bar that starts today.
  ///
  /// In en, this message translates to:
  /// **'Working Balance today'**
  String get barsToday;

  /// The sum of a Projected Balance bar, the first and last line of a bar's sum. {date} is like 10.31.
  ///
  /// In en, this message translates to:
  /// **'Left on {date}'**
  String barsLeftOn(String date);

  /// The sum of a Projected Balance bar, a line of a bar's sum: what is planned for the categories money is spent from as needed. {names} is a list like Groceries, Transport.
  ///
  /// In en, this message translates to:
  /// **'Spending: {names}'**
  String barsSpending(String names);

  /// The sum of a Projected Balance bar, under it: pay that is late, so in no bar. A click opens the row.
  ///
  /// In en, this message translates to:
  /// **'{name}, {amount}, was due on {date}. It isn’t counted until you confirm that it arrived.'**
  String barsLate(String name, String amount, String date);

  /// Ledger, a link under the Projected Balance bars, until the ledger has regular income.
  ///
  /// In en, this message translates to:
  /// **'Add your regular income'**
  String get barsAddPay;

  /// In the box under Warn under…, over a Projected Balance bar's sum: what the amount does. The phone, which has no sidebar, has forecastWarnUnderHow.
  ///
  /// In en, this message translates to:
  /// **'A bar below this amount turns amber, and the sidebar names the day.'**
  String get barsWarnHow;

  /// The sum of a Projected Balance bar, a line of a bar's sum: what the bank has to give a cash wallet for what is planned from it. {name} is like Cash wallet.
  ///
  /// In en, this message translates to:
  /// **'Cash for {name}'**
  String barsWallet(String name);

  /// The sum of a Projected Balance bar, a line of a bar's sum: what is planned to go on a credit card. {name} is like Golomt Visa.
  ///
  /// In en, this message translates to:
  /// **'Spending on {name}'**
  String barsCard(String name);

  /// The sum of a Projected Balance bar, under it: a bill due on a payday that what was left the day before can't pay. A click opens the row.
  ///
  /// In en, this message translates to:
  /// **'{name} on {date} can only be paid after that day’s income arrives.'**
  String barsNeedsPay(String name, String date);

  /// Budget, over the As needed amounts (#856): what each category still has to spend. Not a bank's available balance.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get budgetAvailable;

  /// Budget, over the Recurring payments amounts (#856): each row says how much of its payment is there.
  ///
  /// In en, this message translates to:
  /// **'Set aside so far'**
  String get budgetSetAsideSoFar;

  /// Budget, over the Savings goals and Safety net amounts (#856).
  ///
  /// In en, this message translates to:
  /// **'Saved so far'**
  String get budgetSavedSoFar;

  /// Budget, in place of what's left in a category that spent more than it had (#856).
  ///
  /// In en, this message translates to:
  /// **'{amount} overspent'**
  String budgetOverspentBy(String amount);

  /// Budget, pointing at or clicking a gold amount, and in the phone's opened row (#856, the owner's words): what its plan still asks this period.
  ///
  /// In en, this message translates to:
  /// **'Assign an additional {amount} to be on track'**
  String budgetAssignMore(String amount);

  /// Budget, the button under budgetAssignMore: adds this much to what is assigned (#856).
  ///
  /// In en, this message translates to:
  /// **'Assign {amount}'**
  String budgetAssignButton(String amount);

  /// Budget, gold, under budgetAssignMore, when less is left to assign than it asks: the button under it assigns just this much (#858).
  ///
  /// In en, this message translates to:
  /// **'Only {amount} is left to assign'**
  String budgetAssignOnly(String amount);

  /// Budget, gold, under budgetAssignMore, when there is no money left to assign, so no button (#858).
  ///
  /// In en, this message translates to:
  /// **'Nothing is left to assign'**
  String get budgetAssignNone;

  /// Budget, gold, in place of budgetAssignOnly on an overspent category: the amount also covers what was overspent, which already came off what's left to assign, so it is more than the page says is left (#858).
  ///
  /// In en, this message translates to:
  /// **'You can assign {amount} of it without over-allocating'**
  String budgetAssignUpTo(String amount);

  /// Budget, gold, in place of budgetAssignOnly on an overspent category when nothing is left to assign: that money already came off, so the button gives just it (#858).
  ///
  /// In en, this message translates to:
  /// **'{amount} of it covers what was overspent. Nothing more is left to assign'**
  String budgetAssignCovers(String amount);

  /// Budget, gold, in place of budgetAssignOnly before anything was ever assigned: the page's Left to assign doesn't count what was spent yet, and will once something is assigned (#858).
  ///
  /// In en, this message translates to:
  /// **'Only {amount} is left to assign after what was already spent'**
  String budgetAssignAfterSpent(String amount);

  /// As budgetAssignAfterSpent, when none would be left, so no button (#858).
  ///
  /// In en, this message translates to:
  /// **'Nothing is left to assign after what was already spent'**
  String get budgetAssignNoneAfterSpent;

  /// Budget, tooltip on what's left: what the category held when the period began on {date} (#856).
  ///
  /// In en, this message translates to:
  /// **'Includes {amount} from before {date}'**
  String budgetCarriedIn(String amount, String date);

  /// Budget, tooltip on what's left: the category began the period, on {date}, that much overspent (#856).
  ///
  /// In en, this message translates to:
  /// **'{amount} of overspending from before {date} is taken off'**
  String budgetCarriedShort(String amount, String date);

  /// Budget, in small words by a category's name, only when it began the period overspent (#885): {amount} has a minus, like -₮50,000.
  ///
  /// In en, this message translates to:
  /// **'started {amount}'**
  String budgetStarted(String amount);

  /// Phone Budget, under a category's name (#856): assigned this period, of what its plan asks.
  ///
  /// In en, this message translates to:
  /// **'{amount} of {asked} assigned'**
  String phoneAssignedOf(String amount, String asked);

  /// Phone Budget, under a category's name with no plan (#856).
  ///
  /// In en, this message translates to:
  /// **'{amount} assigned'**
  String phoneAssignedAmount(String amount);

  /// Phone Budget, a savings goal's date on its card (#856).
  ///
  /// In en, this message translates to:
  /// **'By {date}'**
  String phoneGoalBy(String date);

  /// Ledger, over the bars beside a bank account's balances (the owner's words, 2026-12-25). The star goes with barsNote's.
  ///
  /// In en, this message translates to:
  /// **'Projected Balance*'**
  String get barsTitle;

  /// Ledger, small, under the bars: what barsTitle's star says (the owner's words, 2026-12-25).
  ///
  /// In en, this message translates to:
  /// **'*Based on budgeted spending'**
  String get barsNote;

  /// Ledger, how far ahead the bars look, in a dropdown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 month} other{{count} months}}'**
  String barsAheadMonths(int count);

  /// As barsAheadMonths, for twelve months.
  ///
  /// In en, this message translates to:
  /// **'1 year'**
  String get barsAheadYear;

  /// The dropdown's last line: it opens a calendar.
  ///
  /// In en, this message translates to:
  /// **'Custom date…'**
  String get barsAheadCustom;

  /// The dropdown, with a day picked. {date} is like 2027.10.15.
  ///
  /// In en, this message translates to:
  /// **'Until {date}'**
  String barsAheadUntil(String date);

  /// Resting the mouse on a bar that ends the day before a payday. {date} is like 01.09.
  ///
  /// In en, this message translates to:
  /// **'Left on {date}: {amount}'**
  String barsLeftOnAmount(String date, String amount);

  /// Resting the mouse on a month's bar. {month} is like June.
  ///
  /// In en, this message translates to:
  /// **'Lowest in {month}: {amount}'**
  String barsLowestIn(String month, String amount);

  /// The button over a bar's sum, which is in place of the transactions.
  ///
  /// In en, this message translates to:
  /// **'Back to transactions'**
  String get barsBack;

  /// A line of a bar's sum: what a credit card owes today that no scheduled payment covers.
  ///
  /// In en, this message translates to:
  /// **'Owed on {name}'**
  String barsOwed(String name);

  /// A line of a bar's sum, taken away: the money saved up in {names}, like Car repairs, Safety net.
  ///
  /// In en, this message translates to:
  /// **'Put aside for later: {names}'**
  String barsPutAside(String names);

  /// A line of a bar's sum, added: money put aside earlier that pays for one of the bills above it.
  ///
  /// In en, this message translates to:
  /// **'From money put aside: {names}'**
  String barsFromPutAside(String names);
}

class _WordsDelegate extends LocalizationsDelegate<Words> {
  const _WordsDelegate();

  @override
  Future<Words> load(Locale locale) {
    return SynchronousFuture<Words>(lookupWords(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'mn'].contains(locale.languageCode);

  @override
  bool shouldReload(_WordsDelegate old) => false;
}

Words lookupWords(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return WordsEn();
    case 'mn':
      return WordsMn();
  }

  throw FlutterError(
    'Words.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
