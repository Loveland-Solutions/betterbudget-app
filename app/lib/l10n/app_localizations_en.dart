// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class WordsEn extends Words {
  WordsEn([String locale = 'en']) : super(locale);

  @override
  String get languageTitle => 'Language';

  @override
  String get languageSameAsMac => 'Same as this Mac';

  @override
  String get languageSameAsWindows => 'Same as Windows';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageMongolian => 'Монгол';

  @override
  String languageShowingNow(String language, String system) {
    return 'Showing $language now · changes when $system does';
  }

  @override
  String languageUndoLabel(String choice) {
    return 'Language: $choice';
  }

  @override
  String get dateFormatTitle => 'Date format';

  @override
  String dateFormatUndoLabel(String choice) {
    return 'Date format: $choice';
  }

  @override
  String get theMac => 'the Mac';

  @override
  String get windowsName => 'Windows';

  @override
  String dayMonth(String date, int monthNumber, int dayNumber) {
    return '$date';
  }

  @override
  String dayMonthYear(
    String date,
    String year,
    int monthNumber,
    int dayNumber,
  ) {
    return '$date';
  }

  @override
  String dayNamedMonth(
    String month,
    String year,
    int monthNumber,
    int dayNumber,
  ) {
    return '$month $dayNumber, $year';
  }

  @override
  String calendarMonth(String month, String year, int monthNumber) {
    return '$month $year';
  }

  @override
  String get monthNames =>
      'January|February|March|April|May|June|July|August|September|October|November|December';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get ledgerStartEmpty => 'Start empty';

  @override
  String ledgerAdded(String name) {
    return '$name added';
  }

  @override
  String ledgerOpeningCountsIt(String amount, String date) {
    return 'it’s dated on or before the opening balance ($amount on $date), which already counts it';
  }

  @override
  String ledgerOpeningOfCountsIt(String account, String amount, String date) {
    return 'it’s dated on or before the opening balance of $account ($amount on $date), which already counts it';
  }

  @override
  String get ledgerTakeOutOfBothOpenings =>
      'Take it out of both opening balances';

  @override
  String ledgerOpeningOfNow(String account, String amount, String date) {
    return 'Opening balance of $account now $amount on $date';
  }

  @override
  String get ledgerOpeningTookIt => 'it was taken out of the opening balance';

  @override
  String ledgerOpeningOfTookIt(String account) {
    return 'it was taken out of the opening balance of $account';
  }

  @override
  String get ledgerCorrectBothOpenings => 'Correct both opening balances';

  @override
  String ledgerOpeningBackTo(String amount) {
    return 'Opening balance back to $amount';
  }

  @override
  String ledgerMakeOpening(String amount) {
    return 'Make the opening balance $amount';
  }

  @override
  String ledgerMoreRowsFiled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more rows filed',
      one: '1 more row filed',
    );
    return '$_temp0';
  }

  @override
  String rowsAdjustOwedUpAndLock(String amount) {
    return 'Add $amount to what you owe and lock';
  }

  @override
  String rowsAdjustOwedDownAndLock(String amount) {
    return 'Take $amount off what you owe and lock';
  }

  @override
  String get ledgerTakeOutOfOpening => 'Take it out of the opening balance';

  @override
  String ledgerOpeningNow(String amount, String date) {
    return 'Opening balance now $amount on $date';
  }

  @override
  String ledgerAddedTo(String name, String account) {
    return '$name added to $account';
  }

  @override
  String ledgerNewCategory(String name) {
    return 'new category “$name”';
  }

  @override
  String ledgerScheduledFor(String date) {
    return 'scheduled for $date';
  }

  @override
  String get ledgerNotInThisView => 'not in this view';

  @override
  String ledgerScheduledToast(String date) {
    return 'Scheduled for $date · not in balances until confirmed';
  }

  @override
  String get ledgerCouldntSave => 'Couldn’t save that change';

  @override
  String ledgerCouldntSaveBecause(String reason) {
    return 'Couldn’t save: $reason';
  }

  @override
  String get ledgerShowDetails => 'Show details';

  @override
  String get ledgerHideDetails => 'Hide details';

  @override
  String ledgerUndoNewerFirst(String shortcut) {
    return 'Undo the newer changes first · $shortcut';
  }

  @override
  String get ledgerNothingToUndo => 'Nothing to undo';

  @override
  String get ledgerNothingToRedo => 'Nothing to redo';

  @override
  String ledgerCouldntUndo(String action) {
    return 'Couldn’t undo “$action” · it was changed afterwards';
  }

  @override
  String ledgerCouldntRedo(String action) {
    return 'Couldn’t redo “$action” · it was changed afterwards';
  }

  @override
  String ledgerUndone(String action) {
    return 'Undone · $action';
  }

  @override
  String ledgerRedone(String action) {
    return 'Redone · $action';
  }

  @override
  String get ledgerUndo => 'Undo';

  @override
  String get ledgerSaveOrDiscard => 'Save or cancel the open row first';

  @override
  String ledgerConfirmed(String name) {
    return '$name confirmed';
  }

  @override
  String ledgerConfirmedAmount(String when, String name, String amount) {
    String _temp0 = intl.Intl.selectLogic(when, {
      'early': '$name confirmed early · $amount',
      'other': '$name confirmed · $amount',
    });
    return '$_temp0';
  }

  @override
  String ledgerConfirmedAmountPlanned(
    String when,
    String name,
    String amount,
    String planned,
  ) {
    String _temp0 = intl.Intl.selectLogic(when, {
      'early': '$name confirmed early · $amount, planned $planned',
      'other': '$name confirmed · $amount, planned $planned',
    });
    return '$_temp0';
  }

  @override
  String ledgerStillOwed(String amount, String date) {
    return '$amount still owed, due $date';
  }

  @override
  String ledgerPostedToday(String date) {
    return 'entered today, $date';
  }

  @override
  String ledgerPostedOn(String date) {
    return 'entered $date';
  }

  @override
  String ledgerUnderEstimate(String amount) {
    return '$amount under the estimate · lower it on the Budget page';
  }

  @override
  String ledgerEdited(String name) {
    return '$name edited';
  }

  @override
  String ledgerMovedToFuture(String date) {
    return 'Moved to $date · now scheduled, out of balances until confirmed';
  }

  @override
  String get ledgerChangesSaved => 'Changes saved';

  @override
  String ledgerTypeADate(String example) {
    return 'Enter the date like $example';
  }

  @override
  String get ledgerStatementAfterToday => 'The statement can’t be after today';

  @override
  String ledgerAlreadyReconciled(String date) {
    return 'Already reconciled through $date';
  }

  @override
  String get ledgerClearedRowsChanged =>
      'The cleared rows changed · check the difference again';

  @override
  String ledgerReconciledThrough(String account, String date) {
    return '$account reconciled through $date';
  }

  @override
  String ledgerLocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count locked',
      one: '1 locked',
    );
    return '$_temp0';
  }

  @override
  String ledgerAdjustmentAdded(String amount) {
    return '$amount adjustment added';
  }

  @override
  String ledgerReconcileUndone(String date) {
    return 'Reconcile of $date undone';
  }

  @override
  String ledgerBackToCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows back to cleared',
      one: '1 row back to cleared',
    );
    return '$_temp0';
  }

  @override
  String ledgerMarkedCleared(String name) {
    return '$name marked cleared';
  }

  @override
  String ledgerMarkedUncleared(String name) {
    return '$name marked uncleared';
  }

  @override
  String ledgerCantDeleteTransfer(String account) {
    return 'Can’t delete · this transfer is reconciled in $account';
  }

  @override
  String get ledgerCantUnclearReconciled =>
      'Can’t mark it uncleared · it matches a bank statement';

  @override
  String get ledgerCantDeleteReconciled =>
      'Can’t delete · it matches a bank statement';

  @override
  String ledgerDeleted(String name) {
    return '$name deleted';
  }

  @override
  String ledgerCantMove(String reason) {
    return 'Can’t move · $reason';
  }

  @override
  String get ledgerCouldntMove => 'Couldn’t move it';

  @override
  String ledgerMovedTo(String name, String account) {
    return '$name moved to $account';
  }

  @override
  String get ledgerShowMoved => 'Show';

  @override
  String ledgerTransferToMovedTo(String payee, String account) {
    return 'Transfer to $payee moved to $account';
  }

  @override
  String ledgerTransferFromMovedTo(String payee, String account) {
    return 'Transfer from $payee moved to $account';
  }

  @override
  String get ledgerUnclearedThere => 'uncleared there until it clears';

  @override
  String get ledgerAddBankAccountFirst => 'Add a bank account first';

  @override
  String get ledgerPayStopped => 'Regular income stopped';

  @override
  String get ledgerPayStoppedToast =>
      'Not counting on this income any more · past paydays stay';

  @override
  String ledgerPayStoppedMoved(int count, String how) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Not counting on this income any more · $count categories now $how',
      one: 'Not counting on this income any more · 1 category now $how',
    );
    return '$_temp0';
  }

  @override
  String get ledgerPaySaved => 'Regular income saved';

  @override
  String ledgerPaySavedNext(String date) {
    return 'Regular income saved · next payday $date';
  }

  @override
  String get ledgerNoRegularPay => 'No regular income';

  @override
  String get ledgerAskingForPayAgain => 'Asking for regular income again';

  @override
  String get ledgerNoRegularPayToast =>
      'No regular income · the app won’t ask for it · the Budget page’s Income tab changes this';

  @override
  String get ledgerAskForPayAgainToast =>
      'The forecast will ask for your regular income again';

  @override
  String get ledgerBudgetByMonth => 'Budget viewed by month';

  @override
  String ledgerBudgetByPayPeriod(String name) {
    return 'Budget viewed by pay period · $name';
  }

  @override
  String get ledgerAppearanceTitle => 'Appearance';

  @override
  String get ledgerAppearanceLight => 'Light';

  @override
  String get ledgerAppearanceDark => 'Dark';

  @override
  String ledgerAppearanceUndoLabel(String choice) {
    return 'Appearance: $choice';
  }

  @override
  String ledgerShowingLightNow(String system) {
    return 'Showing light now · changes when $system does';
  }

  @override
  String ledgerShowingDarkNow(String system) {
    return 'Showing dark now · changes when $system does';
  }

  @override
  String get ledgerAllAccounts => 'All accounts';

  @override
  String ledgerCategoryChip(String name) {
    return 'Category: $name';
  }

  @override
  String ledgerPayeeRowsChip(String payee, String category) {
    return '«$payee» rows not in $category';
  }

  @override
  String get ledgerAdd => 'Manually add a transaction';

  @override
  String ledgerFilterRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows',
      one: '1 row',
    );
    return '$_temp0';
  }

  @override
  String ledgerFilterTotal(String kind, String amount) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'received': '$amount received',
      'paidBack': '$amount paid back',
      'refunded': '$amount refunded',
      'other': '$amount spent',
    });
    return '$_temp0';
  }

  @override
  String ledgerFilterTotalSince(String kind, String amount, String date) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'received': '$amount received since $date',
      'paidBack': '$amount paid back since $date',
      'refunded': '$amount refunded since $date',
      'other': '$amount spent since $date',
    });
    return '$_temp0';
  }

  @override
  String ledgerFilterScheduled(int count) {
    return '$count scheduled';
  }

  @override
  String get ledgerCouldntAddAccount => 'Couldn’t add the account';

  @override
  String get ledgerCouldntKeepRate =>
      'Couldn’t keep the interest rate. The account was added; type the rate on Savings, step 2.';

  @override
  String get ledgerCouldntSaveBalance => 'Couldn’t save the balance';

  @override
  String get ledgerCouldntChangeAccount => 'Couldn’t change the account';

  @override
  String get ledgerCouldntChangePay => 'Couldn’t change the regular income';

  @override
  String get ledgerCouldntChangeBudgetPeriod =>
      'Couldn’t change the budget period';

  @override
  String get ledgerCouldntChangeCategory => 'Couldn’t change the category';

  @override
  String ledgerRenamed(String old, String name) {
    return 'Renamed $old to $name';
  }

  @override
  String ledgerIsNowCardOrLoan(String name) {
    return '$name is now a credit card or loan';
  }

  @override
  String ledgerIsNowBankAccount(String name) {
    return '$name is now a bank account';
  }

  @override
  String get ledgerOpeningBalanceFlipped =>
      'its opening balance flipped with it';

  @override
  String ledgerArchiveTitle(String name) {
    return 'Archive $name?';
  }

  @override
  String ledgerArchiveAction(String name) {
    return 'Archive $name';
  }

  @override
  String ledgerArchived(String name) {
    return '$name archived';
  }

  @override
  String ledgerBackInSidebar(String name) {
    return '$name back in the sidebar';
  }

  @override
  String ledgerAccountArchivedToast(String name) {
    return '$name archived · Settings brings it back';
  }

  @override
  String ledgerDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String ledgerDeleteAction(String name) {
    return 'Delete $name';
  }

  @override
  String ledgerAlreadyCategory(String name) {
    return '$name is already a category';
  }

  @override
  String ledgerBackInMenus(String name) {
    return '$name back in the menus';
  }

  @override
  String ledgerCategoryArchivedToast(String name) {
    return '$name archived · its rows keep it; new rows can’t pick it';
  }

  @override
  String ledgerMergedInto(String name, String target) {
    return '$name merged into $target';
  }

  @override
  String ledgerRowsMoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows moved',
      one: '1 row moved',
    );
    return '$_temp0';
  }

  @override
  String ledgerDeletedRowsMovedTo(String name, int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows',
      one: '1 row',
    );
    return '$name deleted · $_temp0 moved to $target';
  }

  @override
  String get ledgerBackUpButton => 'Back Up';

  @override
  String get ledgerCouldntOpenSaveDialog => 'Couldn’t open the save dialog';

  @override
  String get ledgerCouldntBackUp =>
      'Couldn’t back up · check the drive has room and try again';

  @override
  String ledgerBackedUp(String file) {
    return 'Backed up · $file';
  }

  @override
  String get ledgerBackupFileType => 'BetterBudget backup';

  @override
  String get ledgerChoose => 'Choose';

  @override
  String get ledgerCouldntOpenFileDialog => 'Couldn’t open the file dialog';

  @override
  String get ledgerCouldntReadBackup => 'Couldn’t read that backup';

  @override
  String get ledgerCouldntRestore => 'Couldn’t restore · nothing was changed';

  @override
  String ledgerRestoredFrom(String date) {
    return 'Restored the copy from $date';
  }

  @override
  String get ledgerWhatYouHadIsSaved => 'what you had is saved';

  @override
  String ledgerArchivedName(String name) {
    return '$name (archived)';
  }

  @override
  String get ledgerCouldntStartNewLedger =>
      'Couldn’t start a new ledger · nothing was changed';

  @override
  String get ledgerNewLedgerStarted => 'New ledger started';

  @override
  String get ledgerEverythingErased =>
      'Everything erased · what you had is saved in Backups';

  @override
  String ledgerCouldntOpenLedger(String error) {
    return 'Couldn’t open the ledger: $error';
  }

  @override
  String get ledgerGroupAccounts => 'Accounts';

  @override
  String get ledgerGroupCashBank => 'Cash & bank';

  @override
  String get ledgerGroupBank => 'Bank';

  @override
  String get ledgerGroupCash => 'Cash';

  @override
  String get ledgerGroupCredit => 'Credit';

  @override
  String get ledgerSectionLedger => 'Ledger';

  @override
  String get ledgerSectionBudget => 'Budget';

  @override
  String get ledgerSectionSavings => 'Savings';

  @override
  String get ledgerNetWorth => 'Net worth';

  @override
  String ledgerInclArchived(String amount) {
    return 'incl. $amount in archived';
  }

  @override
  String ledgerLastCopiedElsewhere(int days) {
    return 'Last backup $days days ago';
  }

  @override
  String get ledgerNeverCopiedElsewhere => 'No backup yet';

  @override
  String get ledgerCopiedElsewhere => 'Backed up';

  @override
  String get ledgerCopiedElsewhereNever =>
      'Not yet · Back up to… saves a copy to another drive';

  @override
  String get ledgerDailyCopyFailing => 'The daily copy is failing';

  @override
  String get ledgerSettings => 'Settings';

  @override
  String get reportProblem => 'Send feedback…';

  @override
  String get reportProblemFailed =>
      'The browser didn’t open. The form is at lls.mn/en/contact.';

  @override
  String get detailsCopy => 'Copy';

  @override
  String get detailsCopied => 'Copied';

  @override
  String get recentProblemsTitle => 'Recent problems';

  @override
  String get recentProblemsNote =>
      'Kept on this computer only. To send them to us, choose Copy all, then paste them into the form that Send feedback… opens.';

  @override
  String get phoneRecentProblemsNote =>
      'Kept on this phone only. To send them to us, choose Copy all, then Send feedback…, and paste them into the form it opens.';

  @override
  String get recentProblemsCopyAll => 'Copy all';

  @override
  String recentProblemsMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count earlier problems are in Copy all.',
      one: '1 earlier problem is in Copy all.',
    );
    return '$_temp0';
  }

  @override
  String get phoneProblemFolderLost => 'Couldn’t find the folder chosen before';

  @override
  String phoneNotKeptFull(String what) {
    String _temp0 = intl.Intl.selectLogic(what, {
      'count': 'This count wasn’t saved because the phone’s storage is full. Keep the app open, free up some space, then try again.',
      'category': 'This category wasn’t saved because the phone’s storage is full. Keep the app open, free up some space, then try again.',
      'undo': 'The entry is still saved: it couldn’t be undone because the phone’s storage is full. Keep the app open, free up some space, then try again.',
      'removal': 'This wasn’t deleted because the phone’s storage is full. Keep the app open, free up some space, then try again.',
      'other': 'This transaction wasn’t saved because the phone’s storage is full. Keep the app open, free up some space, then tap Save again.',
    });
    return '$_temp0';
  }

  @override
  String phoneNotKept(String what) {
    String _temp0 = intl.Intl.selectLogic(what, {
      'count': 'This count wasn’t saved because the phone couldn’t store it. Try again.',
      'category': 'This category wasn’t saved because the phone couldn’t store it. Try again.',
      'undo': 'The entry is still saved: it couldn’t be undone because the phone couldn’t store the change. Try again.',
      'removal': 'This wasn’t deleted because the phone couldn’t store the change. Try again.',
      'other': 'This transaction wasn’t saved because the phone couldn’t store it. Tap Save again.',
    });
    return '$_temp0';
  }

  @override
  String get phoneProblemNotKept =>
      'Couldn’t save this phone’s entries on the phone. While the app is open, it tries again every half minute.';

  @override
  String get problemCouldntUndo => 'Couldn’t undo a change';

  @override
  String get problemCouldntRedo => 'Couldn’t redo a change';

  @override
  String get ledgerBackupsTitle => 'Backups';

  @override
  String get ledgerDailyCopy => 'Daily copy';

  @override
  String ledgerTimeAt(String day, String time) {
    return '$day $time';
  }

  @override
  String ledgerDailyCopyFailingSince(String when) {
    return 'Failing · the last one is from $when. Check the disk has room, and back up to another drive.';
  }

  @override
  String get ledgerDailyCopyFailingNone =>
      'Failing. Check the disk has room, and back up to another drive.';

  @override
  String get ledgerDailyCopyNone =>
      'None yet · one is made each day the app is open';

  @override
  String ledgerDailyCopyWhen(String when) {
    return '$when · on this computer';
  }

  @override
  String get ledgerKept => 'Kept';

  @override
  String get ledgerKeptWhich =>
      'The newest 14, plus the first of each month for a year';

  @override
  String get ledgerBackUpTo => 'Back up to…';

  @override
  String get ledgerRestoreFrom => 'Restore from…';

  @override
  String get ledgerBackupsNote =>
      'The daily copies are on this computer, so they won’t help if it’s lost or breaks: back up to another drive or a USB stick now and then. Restoring saves what you have first, and Undo brings it back.';

  @override
  String get ledgerSecurityTitle => 'Security';

  @override
  String get ledgerSecurityKeySaved =>
      'Your ledger and backups are encrypted. Your recovery key opens them on another computer, but only the copies you saved off this one (Back up to…) survive losing it. BetterBudget doesn’t keep a copy of the key.';

  @override
  String get ledgerSecurityKeyNotSaved =>
      'Your ledger and backups are encrypted. Your recovery key wasn’t saved or copied when it was shown, and BetterBudget doesn’t keep a copy: if this computer is lost, they can’t be opened.';

  @override
  String get ledgerCheckRecoveryKey => 'Check my recovery key…';

  @override
  String get ledgerStartOverTitle => 'Start over';

  @override
  String get ledgerStartOverNote =>
      'This erases every account and transaction in this ledger, so you start empty. You choose whether your categories stay. What you have now is saved in Backups first, and Undo brings it back.';

  @override
  String settingsVersion(String version, String build) {
    return 'Version $version ($build)';
  }

  @override
  String get settingsCredit =>
      'The Budget page was laid out with help from Cynthia G. Loveland.';

  @override
  String get ledgerEraseAndStartOverButton =>
      'Erase everything and start over…';

  @override
  String get ledgerRestoreTitle => 'Restore this backup?';

  @override
  String get ledgerBackupFrom => 'Backup from';

  @override
  String get ledgerItHolds => 'It holds';

  @override
  String get ledgerHereNow => 'Here now';

  @override
  String ledgerCounts(int transactions, int accounts) {
    String _temp0 = intl.Intl.pluralLogic(
      transactions,
      locale: localeName,
      other: '$transactions transactions',
      one: '1 transaction',
    );
    String _temp1 = intl.Intl.pluralLogic(
      accounts,
      locale: localeName,
      other: '$accounts accounts',
      one: '1 account',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get ledgerRestoreNote =>
      'Everything here is replaced by the backup. What you have now is saved first, and Undo brings it back.';

  @override
  String get ledgerCancel => 'Cancel';

  @override
  String get ledgerRestore => 'Restore';

  @override
  String ledgerBankOwesYou(String amount) {
    return 'Bank owes you $amount';
  }

  @override
  String ledgerOwed(String amount) {
    return '$amount owed';
  }

  @override
  String get ledgerYourPay => 'Your regular income';

  @override
  String ledgerReconciles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reconciliations',
      one: '1 reconciliation',
    );
    return '$_temp0';
  }

  @override
  String get ledgerPayees => 'Payees';

  @override
  String get ledgerBudgetSavingsSettings => 'Budget and Savings settings';

  @override
  String ledgerMoreAccounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more accounts',
      one: '1 more account',
    );
    return '+ $_temp0';
  }

  @override
  String ledgerTransactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$_temp0';
  }

  @override
  String get ledgerEraseTitle => 'Erase everything and start over?';

  @override
  String get ledgerAllOfThisErased => 'All of this is erased:';

  @override
  String get ledgerStartWithNothing =>
      'You start with no accounts and no money in the app.';

  @override
  String ledgerYourCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return 'Your $_temp0';
  }

  @override
  String get ledgerKeepThemEmpty => 'Keep them, empty';

  @override
  String get ledgerEraseThemToo => 'Erase them too';

  @override
  String get ledgerKeptNoRows =>
      'Kept with no rows in them, ready for your real accounts.';

  @override
  String get ledgerAddCategoriesAgain =>
      'You’ll add categories again on the Budget page.';

  @override
  String get ledgerEraseNote =>
      'What you have now is saved in Backups first. Undo brings it back, and so does Restore from… later.';

  @override
  String get ledgerEraseEverything => 'Erase everything';

  @override
  String get ledgerSearchHint => 'Search payee, memo, amount';

  @override
  String ledgerPeriodChip(String period, String start, String end) {
    return '$period · $start–$end';
  }

  @override
  String get ledgerDbReconciled =>
      'Reconciled · the date and amount match a bank statement';

  @override
  String get ledgerDbOwnAccount => 'It can’t move money to its own account';

  @override
  String get ledgerDbFutureConfirm => 'It can’t be confirmed on a future date';

  @override
  String get ledgerDbOpeningStays =>
      'An opening balance or adjustment stays put';

  @override
  String get ledgerDbAlreadyThere => 'It already moves money in that account';

  @override
  String get ledgerDbNotInAccount => 'Not in this account';

  @override
  String get ledgerDbNotAnAccount => 'Not an account';

  @override
  String get ledgerDbSplitNotEditable =>
      'Change a split’s categories in its own card';

  @override
  String get ledgerDbChangedSince => 'It was changed afterwards';

  @override
  String get ledgerDbStillHasRows => 'It still has rows; pick where they go';

  @override
  String get ledgerDbNotSingleCategory => 'Not a single-category transaction';

  @override
  String get ledgerDbPayIsIn => 'Regular income is money in';

  @override
  String get ledgerDbNotCategory => 'Not a category';

  @override
  String get ledgerDbSameCategory => 'Same category';

  @override
  String get ledgerDbAccountDeleted => 'That account was deleted';

  @override
  String get ledgerDbNeverReconciled => 'Never reconciled';

  @override
  String planNotClearedYet(int count) {
    return '$count not cleared yet';
  }

  @override
  String get planWorking => 'Working';

  @override
  String get planWorkingBalance => 'Working Balance';

  @override
  String get planAccountBalance => 'Account Balance';

  @override
  String get planUnclearedTransactions => 'Uncleared Transactions';

  @override
  String get planOwed => 'Owed';

  @override
  String get planBankOwesYou => 'Bank owes you';

  @override
  String get planNeverReconciled => 'Never reconciled';

  @override
  String planLastReconciled(String date) {
    return 'Last reconciled on $date';
  }

  @override
  String get planReconcile => 'Reconcile';

  @override
  String planLateSeveral(String amount, int count) {
    return '+$amount in, $count not arrived';
  }

  @override
  String planLateToday(String amount) {
    return '+$amount in, due today';
  }

  @override
  String planLateDays(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days late',
      one: '1 day late',
    );
    return '+$amount in, $_temp0';
  }

  @override
  String get planLateNotCounted => ' · not counted';

  @override
  String get planNotCounted =>
      'Not counted: it may arrive after the payments go out.';

  @override
  String get planNothingScheduled => 'Nothing scheduled';

  @override
  String planCreditAfter(String amount, String date) {
    return '$amount in credit after $date';
  }

  @override
  String planOwedAfterDate(String amount, String date) {
    return '$amount owed after $date';
  }

  @override
  String planCardCharges(int charges, String chargeTotal, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      charges,
      locale: localeName,
      other: '$charges charges',
      one: '1 charge',
    );
    return '$_temp0 · $chargeTotal through $date';
  }

  @override
  String planCardPayments(int payments, String paymentTotal, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      payments,
      locale: localeName,
      other: '$payments payments',
      one: '1 payment',
    );
    return '$_temp0 · $paymentTotal through $date';
  }

  @override
  String planCardChargesPayments(
    int charges,
    String chargeTotal,
    int payments,
    String paymentTotal,
    String date,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      charges,
      locale: localeName,
      other: '$charges charges',
      one: '1 charge',
    );
    String _temp1 = intl.Intl.pluralLogic(
      payments,
      locale: localeName,
      other: '$payments payments',
      one: '1 payment',
    );
    return '$_temp0 · $chargeTotal · $_temp1 · $paymentTotal through $date';
  }

  @override
  String get planCardNothing => 'No charges or payments in the next 30 days';

  @override
  String get planBelowZeroNow => 'Below zero now';

  @override
  String planBelowZeroShort(String amount) {
    return 'Below zero now · up to $amount short';
  }

  @override
  String planBelowZeroUnless(String amount) {
    return 'Below zero now unless $amount due today comes';
  }

  @override
  String planRunsOutUnless(String date, String amount) {
    return 'Runs out $date unless $amount due today comes';
  }

  @override
  String planRunsOut(String date, String amount) {
    return 'Runs out on $date · up to $amount short';
  }

  @override
  String planRunsOutBy(String date, String amount) {
    return 'Runs out on $date · $amount short';
  }

  @override
  String get planExpected => 'expected';

  @override
  String planOfThemExpected(int count) {
    return '$count of them expected';
  }

  @override
  String get planRunsOutToday => 'Runs out today';

  @override
  String planRunsOutTodayBy(String amount) {
    return 'Runs out today · $amount short';
  }

  @override
  String planRunsOutZero(String date) {
    return 'Runs out on $date';
  }

  @override
  String planShortAhead(String end, String date, String amount) {
    return 'After $end: runs out on $date · $amount short';
  }

  @override
  String planShortAheadZero(String end, String date) {
    return 'After $end: runs out on $date';
  }

  @override
  String get planSpanNextPay => 'Next paycheck';

  @override
  String get planSpanTwoPays => 'Two paychecks';

  @override
  String planSpanDays(int count) {
    return '$count days';
  }

  @override
  String planSpanMonths(int count) {
    return '$count months';
  }

  @override
  String get planSpanYear => '1 year';

  @override
  String get planSpanCustom => 'Custom…';

  @override
  String get planSpanCustomTip => 'Choose the day the forecast runs to.';

  @override
  String get planForecastWhatLabel => 'What the forecast is';

  @override
  String get planForecastWhatOne =>
      'The forecast shows your financial short-term future if the budget is followed.';

  @override
  String get planForecastWhatTwo =>
      'It puts scheduled payments and income on a timeline.';

  @override
  String get planForecastWhatThree => 'It starts with today’s working balance.';

  @override
  String get planForecastWhatBand =>
      'The shaded band is the budget’s money that is spent each month, spread over the days.';

  @override
  String get planForecastWhatFour =>
      'You can change how far ahead it looks with the buttons above.';

  @override
  String get planForecastWhatZoom =>
      'Drag across the chart to look closer at those days.';

  @override
  String forecastZoomedDays(String from, String to) {
    return '$from–$to';
  }

  @override
  String get forecastZoomOut => 'Zoom out';

  @override
  String forecastWarnUnder(String amount) {
    return 'Warn under $amount';
  }

  @override
  String get forecastWarnUnderNone => 'Warn under…';

  @override
  String forecastWarnUnderAsk(String account) {
    return 'Warn me before $account goes under:';
  }

  @override
  String get forecastWarnUnderHow =>
      'A bar below this amount turns amber, and Accounts names the day.';

  @override
  String get forecastWarnUnderWrong => 'Type an amount, such as 500,000.';

  @override
  String get forecastWarnUnderOff => 'Turn off the warning';

  @override
  String forecastWarnUnderSet(String account, String amount) {
    return 'Warning set: $account under $amount';
  }

  @override
  String forecastWarnUnderCleared(String account) {
    return 'Warning turned off for $account';
  }

  @override
  String forecastUnderOn(String amount, String date) {
    return 'Under $amount on $date';
  }

  @override
  String forecastUnderOnTip(String date, String balance, String amount) {
    return 'On $date the balance is $balance under the $amount you set.';
  }

  @override
  String forecastUnderToday(String amount) {
    return 'Under $amount today';
  }

  @override
  String planRailOut(String amount) {
    return 'Money out −$amount';
  }

  @override
  String planRailMoveOut(String amount) {
    return 'Transfer −$amount';
  }

  @override
  String planRailMoveIn(String amount) {
    return 'Transfer +$amount';
  }

  @override
  String planRailBills(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments −$amount',
      one: '1 payment −$amount',
    );
    return '$_temp0';
  }

  @override
  String planBandLabel(String amount) {
    return '$amount to spend';
  }

  @override
  String planRailSpend(String amount) {
    return 'Spending −$amount';
  }

  @override
  String planRailIn(String amount) {
    return 'Money in +$amount';
  }

  @override
  String planLowest(String amount, String date) {
    return 'Lowest $amount on $date';
  }

  @override
  String get planLowestWord => 'Lowest';

  @override
  String get planMineName => 'Money you have today';

  @override
  String get planToComeName => 'Money in after today';

  @override
  String get planMineGone => 'Today\'s money spent';

  @override
  String planMineGoneOn(String date) {
    return 'Today\'s money spent $date';
  }

  @override
  String planMineLeft(String amount) {
    return '$amount of what you have today';
  }

  @override
  String planToComeLeft(String amount) {
    return '$amount of what comes in after today';
  }

  @override
  String get planForecast => 'Forecast';

  @override
  String get planTodaysBalance => 'Today’s balance';

  @override
  String get planExpectedIncome => 'Expected income';

  @override
  String get planNothingBudgeted =>
      'Fill in your budget and the forecast appears here.';

  @override
  String planUntilPaycheck(String date) {
    return 'Until your income on $date';
  }

  @override
  String planLowestToday(String amount) {
    return 'Lowest $amount, today';
  }

  @override
  String planChartPay(String amount) {
    return '+$amount income';
  }

  @override
  String planLowestAfterPay(String amount, String date) {
    return 'Lowest $amount on $date, after payday';
  }

  @override
  String get planNoBillsOrIncome => 'No payments or income in the next 30 days';

  @override
  String planNoBillsBefore(String date) {
    return 'No payments through $date';
  }

  @override
  String planInBefore(String amount, String date) {
    return '+$amount in through $date';
  }

  @override
  String planBillsBefore(int count, String amount, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0 · $amount through $date';
  }

  @override
  String planBillsBeforeIn(
    int count,
    String amount,
    String date,
    String inAmount,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments',
      one: '1 payment',
    );
    return '$_temp0 · $amount through $date · +$inAmount in';
  }

  @override
  String get planNext30Days => 'Next 30 days';

  @override
  String planNextDays(int count) {
    return 'Next $count days';
  }

  @override
  String get planNext6Months => 'Next 6 months';

  @override
  String get planNextYear => 'Next 12 months';

  @override
  String get planSpanTip => 'How far ahead the forecast looks';

  @override
  String get planAddPay => ' · no payday ahead · Add your regular income →';

  @override
  String planUntilDate(String date) {
    return 'Through $date';
  }

  @override
  String get planBalanceAfter => 'Balance after';

  @override
  String get planOwedAfter => 'Owed after';

  @override
  String planTransferTo(String account) {
    return 'To $account';
  }

  @override
  String planTransferFrom(String account) {
    return 'From $account';
  }

  @override
  String planAtLeastEstimate(String category) {
    return '$category · at least, an estimate';
  }

  @override
  String get planBudget => 'Budget';

  @override
  String get planAddCategory => 'Add category';

  @override
  String get setupAddPayTip =>
      'Set up regular income: how much, how often, and the account it goes into';

  @override
  String planIncomeToCome(String received, String toCome) {
    return '$received received · $toCome still to come';
  }

  @override
  String planIncomeReceived(String received) {
    return '$received received';
  }

  @override
  String get planIncomeTab => 'Income';

  @override
  String planPayInto(String amounts, String account) {
    return '$amounts · into $account';
  }

  @override
  String planPayIntoNext(String amounts, String account, String date) {
    return '$amounts · into $account · next $date';
  }

  @override
  String get planSpending => 'Spending';

  @override
  String planShowArchived(int count) {
    return 'Show archived ($count)';
  }

  @override
  String planHideArchived(int count) {
    return 'Hide archived ($count)';
  }

  @override
  String get phoneEditUnsaved =>
      'Changes made on this page aren’t kept if you archive or delete.';

  @override
  String get planShowInMenus => 'Show in menus';

  @override
  String get planPaydayNoRegular => 'No regular income';

  @override
  String get planPaydayNotSetUp => 'Regular income not set up';

  @override
  String planMorePay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count more',
      one: '+1 more',
    );
    return ' · $_temp0';
  }

  @override
  String get planRaiseSplit =>
      'The last 6 times it came, each was more than 5% over the estimate · raise it?';

  @override
  String planRaiseLowest(String amount) {
    return 'Your lowest of the last 6 was $amount · raise the estimate?';
  }

  @override
  String planLastTwoLess(String amount) {
    return 'The last 2 times it came it was $amount, less than planned · change the amount?';
  }

  @override
  String planLastTwoMore(String amount) {
    return 'The last 2 times it came it was $amount · change the amount?';
  }

  @override
  String planPaydayPay(String pay) {
    return 'Regular income: $pay';
  }

  @override
  String planPaydayPayNext(String pay, String date) {
    return 'Regular income: $pay · next $date';
  }

  @override
  String get planNoRows => 'no rows';

  @override
  String planUsageRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows',
      one: '1 row',
    );
    return '$_temp0';
  }

  @override
  String planUsageRowsLast(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows',
      one: '1 row',
    );
    return '$_temp0 · last $date';
  }

  @override
  String planUsageScheduled(int count) {
    return '$count scheduled';
  }

  @override
  String get planShowTheseRows => 'Show these rows';

  @override
  String get planArchive => 'Archive';

  @override
  String get planDeleteMenu => 'Delete…';

  @override
  String get planCategoryName => 'Category name';

  @override
  String get planCancel => 'Cancel';

  @override
  String get planAdd => 'Add';

  @override
  String get planAddAnother => 'Add another';

  @override
  String planNewAdded(String names) {
    return 'Added: $names';
  }

  @override
  String get planEnterName => 'Type a name';

  @override
  String planNameIsCategory(String name) {
    return '$name is already a category. Add opens it.';
  }

  @override
  String planNameIsCategoryInRow(String name) {
    return '$name is already a category. Add puts it in this row.';
  }

  @override
  String planNameArchived(String name) {
    return '$name is archived. Add brings it back.';
  }

  @override
  String planNameIsAccount(String name) {
    return 'An account is already called $name. Give the category another name.';
  }

  @override
  String get planNothingFiled => 'Nothing is filed under it yet.';

  @override
  String planRowsFiled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows are filed under it. They move to:',
      one: '1 row is filed under it. It moves to:',
    );
    return '$_temp0';
  }

  @override
  String planRowsFiledScheduled(int count, int scheduled) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count rows are filed under it, $scheduled of them scheduled. They move to:',
      one:
          '1 row is filed under it, $scheduled of them scheduled. It moves to:',
    );
    return '$_temp0';
  }

  @override
  String planIntoIncome(String name) {
    return '$name is income: money in these rows will count as income, and money out will take away from it.';
  }

  @override
  String planIntoIncomeScheduled(String name) {
    return '$name is income: money in these rows will count as income, money out will take away from it, and scheduled money in can end a forecast.';
  }

  @override
  String planMergeTitle(String name, String into) {
    return 'Merge $name into $into?';
  }

  @override
  String planDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get planNoOtherCategory =>
      'There’s no other category to move them to. Add one first.';

  @override
  String get planPickCategory => 'Pick a category';

  @override
  String planDeleteButton(String name) {
    return 'Delete $name';
  }

  @override
  String planMergeButton(String into) {
    return 'Merge into $into';
  }

  @override
  String planMoveAndDelete(String into) {
    return 'Move to $into and delete';
  }

  @override
  String get planSavings => 'Savings';

  @override
  String get planAllStepsDone => 'Every step is done';

  @override
  String get planOneStepAtATime => 'Getting prepared, one step at a time';

  @override
  String get planStepOneMonth => 'Build a safety net';

  @override
  String get planStepConsumerDebt => 'Eliminate debt';

  @override
  String get planStepMoreMonths => 'Build three to six months of savings';

  @override
  String get planStepFuture => 'Save for the future';

  @override
  String get planStepRetirement => 'Saving for retirement';

  @override
  String get planStepLongLoans => 'Paying off the mortgage';

  @override
  String get planNow => 'Now';

  @override
  String get planSetAside => 'Skipped for now';

  @override
  String get planSetAsideState => 'set aside';

  @override
  String planSetAsideUndo(String step) {
    return '“$step” skipped for now';
  }

  @override
  String planBackInStepsUndo(String step) {
    return '“$step” back in the steps';
  }

  @override
  String get planMonthUnknown =>
      'A month of your expenses isn’t known yet. It comes from your budget once you fill that in, or you can type it.';

  @override
  String planMonthNoSpending(int days) {
    return 'There’s no spending in the last $days days. Type what you spend in a month.';
  }

  @override
  String planMonthBudget(String amount) {
    return 'A month of expenses: $amount, from your budget';
  }

  @override
  String planMonthTyped(String amount) {
    return 'A month of expenses: $amount, as you typed it';
  }

  @override
  String planMonthAverage3(String amount, String loans) {
    String _temp0 = intl.Intl.selectLogic(loans, {
      'yes': ', loan payments included',
      'other': '',
    });
    return 'A month of expenses: $amount, the average of the last 3 months$_temp0';
  }

  @override
  String planMonthAverageDays(String amount, int days, String loans) {
    String _temp0 = intl.Intl.selectLogic(loans, {
      'yes': ', loan payments included',
      'other': '',
    });
    return 'A month of expenses: $amount, the average of the last $days days$_temp0';
  }

  @override
  String planFundOf(String fund, String target) {
    return '$fund of $target';
  }

  @override
  String planFundOfToGo(String fund, String target, String left) {
    return '$fund of $target · $left to go';
  }

  @override
  String planWhichAccount(String category) {
    return 'Your safety net is the $category category in your budget: money you assign to it and don’t spend. A separate savings account is the best place to keep it; until you have one, it can sit in the account you spend from.';
  }

  @override
  String get planFundCategoryName => 'Safety net';

  @override
  String planFundWhere(String there, String names, String move) {
    return '$there in $names · $move still to move there';
  }

  @override
  String planFundAllIn(String names) {
    return 'All of it is in $names';
  }

  @override
  String planFundSetPaidFrom(String category) {
    return 'Keeping it in a savings account? On the Budget page, open $category’s Edit and set “Account paid from” to that account. This step then shows how much you’ve moved there.';
  }

  @override
  String planFundNotAssigned(String amount) {
    return '$amount in your budget isn’t assigned to a category yet.';
  }

  @override
  String get planSaved => 'Saved';

  @override
  String get planBillLeftTip => 'Put aside for its next payment.';

  @override
  String get planKeepReachable =>
      'Keep it where you can reach it. If you use it, fill it back up before anything else.';

  @override
  String planMinimumsOn(String names) {
    return 'Until it’s full, pay only the minimums on $names.';
  }

  @override
  String get planEnoughForJobLoss =>
      'Enough to get through losing a job or a long illness.';

  @override
  String get planRetirementYes => 'You’re putting money into it';

  @override
  String get planRetirementWhat =>
      'Are you putting money into a retirement plan, from your pay or on your own?';

  @override
  String get planEmployerMatch =>
      'If your employer matches what you put in, put in at least enough to get all of it.';

  @override
  String get planIAm => 'I am';

  @override
  String planAnswerYesUndo(String step) {
    return '$step: yes';
  }

  @override
  String planAnswerNotYetUndo(String step) {
    return '$step: not yet';
  }

  @override
  String get planNoCardsOwing => 'No credit cards or loans owing';

  @override
  String planAmountOwed(String amount) {
    return '$amount owed';
  }

  @override
  String get planPayExtraGuide =>
      'Pay the minimum on each, and everything extra on the first one in the list. When it’s paid off, put its payment toward the next.';

  @override
  String get planLongNone => 'You have none';

  @override
  String get planLongAsk => 'Do you have a mortgage?';

  @override
  String get planLongMarkThere =>
      'If a loan under Eliminate debt is the mortgage, mark it there.';

  @override
  String get planIHaveNone => 'I have none';

  @override
  String get planPayingExtraOnThem => 'I\'m paying extra on it';

  @override
  String get planNotYet => 'Not yet';

  @override
  String get planNoLongLoansUndo => 'No mortgage';

  @override
  String get planPayingExtraUndo => 'Paying extra on the mortgage';

  @override
  String get planLoansNotYetUndo => 'Mortgage: not paying extra yet';

  @override
  String get planNotPayingExtraUndo => 'Not paying extra on the mortgage';

  @override
  String get planPaidOff => 'Paid off';

  @override
  String planAmountLeft(String amount) {
    return '$amount left';
  }

  @override
  String get planPayingExtra => 'Paying extra';

  @override
  String planNamesAnd(String names, String last) {
    return '$names and $last';
  }

  @override
  String get planMonthBackToAverage => 'Your own month of expenses taken off';

  @override
  String planMonthSet(String amount) {
    return 'A month of expenses: $amount';
  }

  @override
  String get planTypeMonth => 'Type a month of expenses';

  @override
  String get planChangeMonth => 'Change the amount';

  @override
  String get planTypeOwnMonth => 'Type your own amount';

  @override
  String get planMonthHint => 'A month of expenses';

  @override
  String get planSave => 'Save';

  @override
  String get planEmptyToAverage =>
      'Clear the field to use your budget or your average spending';

  @override
  String planMonthsChoice(int count) {
    return '$count months';
  }

  @override
  String planAimingFor(int count) {
    return 'Aiming for $count months';
  }

  @override
  String get planRoleMortgage => 'Mortgage';

  @override
  String get planRolePaidMonthly => 'Paid in full every month';

  @override
  String get planRoleConsumer => 'Debt to pay off';

  @override
  String planCountsAsMortgage(String account) {
    return '$account counts as mortgage';
  }

  @override
  String planCountsAsPaidMonthly(String account) {
    return '$account counts as paid in full every month';
  }

  @override
  String planCountsAsConsumer(String account) {
    return '$account counts as debt to pay off';
  }

  @override
  String get planNothingOwed => 'nothing owed';

  @override
  String planPayingExtraOn(String account) {
    return 'Paying extra on $account';
  }

  @override
  String get planPayExtraOnThis => 'Pay extra on this one';

  @override
  String get planPayExtraHere => 'Pay extra here';

  @override
  String get planRateAdd => 'Add interest rate';

  @override
  String planRateMonthly(String rate) {
    return '$rate% a month';
  }

  @override
  String planRateYearly(String rate) {
    return '$rate% a year';
  }

  @override
  String get planRateTip =>
      'Step 2 uses this rate for the interest each debt costs a month, and for when it’s all paid off.';

  @override
  String get planRatePerMonth => 'a month';

  @override
  String get planRatePerYear => 'a year';

  @override
  String planInterestAMonth(String amount) {
    return 'about $amount a month in interest';
  }

  @override
  String planRateSet(String name, String rate) {
    return 'Interest rate for $name: $rate';
  }

  @override
  String planRateRemoved(String name) {
    return 'Interest rate for $name taken off';
  }

  @override
  String get planRateEmptyToRemove => 'Clear the field to take the rate off';

  @override
  String planRateLooksYearly(String rate, String year) {
    return '$rate% a month is $year% a year. If your bank’s $rate% is a year’s rate, pick a year.';
  }

  @override
  String planRateLooksMonthly(String rate, String month) {
    return '$rate% a year is $month% a month. If your bank’s $rate% is a month’s rate, pick a month.';
  }

  @override
  String get setupRate => 'Interest rate';

  @override
  String get setupRateHint =>
      'Step 2 of Savings uses it for the interest this debt costs a month, and for when it’s paid off.';

  @override
  String planCarried(String date) {
    return 'What it owed five weeks ago isn’t paid off: a balance has carried since $date. It’s left out of the debt to pay off only because it’s marked paid in full every month.';
  }

  @override
  String get planLooksPaidInFull =>
      'What it owed five weeks ago is paid off. If you pay it in full every month, mark it “Paid in full every month”.';

  @override
  String get planBringBack => 'Bring it back';

  @override
  String get planSetStepAside => 'Skip this step for now';

  @override
  String get rowsNothingScheduled => 'Nothing scheduled';

  @override
  String rowsNextOfScheduled(int count) {
    return 'next of $count scheduled';
  }

  @override
  String rowsMoreOverdue(int count) {
    return '$count more overdue';
  }

  @override
  String get rowsScheduledOnly => 'scheduled';

  @override
  String get rowsNoTransactions => 'No transactions';

  @override
  String rowsNothingMatches(String search) {
    return 'Nothing matches “$search”';
  }

  @override
  String rowsNotReconciledThrough(String date) {
    return 'Not reconciled, through $date';
  }

  @override
  String get rowsColumnDate => 'Date';

  @override
  String get rowsColumnPayee => 'Payee';

  @override
  String get rowsColumnCategory => 'Category';

  @override
  String get rowsColumnAmount => 'Amount';

  @override
  String get rowsColumnBalance => 'Balance';

  @override
  String get rowsColumnOwed => 'Owed';

  @override
  String get rowsColumnClearedBalance => 'Cleared balance';

  @override
  String get rowsColumnAccount => 'Account';

  @override
  String get rowsTabAll => 'All';

  @override
  String get rowsTabUncleared => 'Uncleared';

  @override
  String get rowsTabInAccountBalance => 'In Account Balance';

  @override
  String get rowsTabScheduled => 'Scheduled';

  @override
  String ledgerRowLine(String date, String amount, String payee) {
    return '$date · $amount · $payee';
  }

  @override
  String ledgerRowLineNoPayee(String date, String amount) {
    return '$date · $amount';
  }

  @override
  String ledgerFiledUnder(Object category) {
    return 'Filed under $category';
  }

  @override
  String ledgerAlwaysFile(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remember this for next time, and file $count more rows now',
      one: 'Remember this for next time, and file 1 more row now',
      zero: 'Remember this for next time',
    );
    return '$_temp0';
  }

  @override
  String ledgerRememberedBefore(String category) {
    return 'it was $category before';
  }

  @override
  String ledgerAlwaysFiled(int count, Object category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$category remembered for next time · $count more rows filed',
      one: '$category remembered for next time · 1 more row filed',
      zero: '$category remembered for next time',
    );
    return '$_temp0';
  }

  @override
  String rowsIncomeFrom(Object pay) {
    return 'Income · $pay';
  }

  @override
  String get rowsIncomePaycheck => 'Income · regular income';

  @override
  String get rowsTabUncategorized => 'Not categorized';

  @override
  String get rowsEdit => 'Edit';

  @override
  String get rowsCategorize => 'Categorize';

  @override
  String get rowsMarkCleared => 'Mark cleared';

  @override
  String get rowsMarkUncleared => 'Mark uncleared';

  @override
  String get rowsMoveTo => 'Move to';

  @override
  String get rowsDelete => 'Delete';

  @override
  String get rowsReconciledLocked => 'Reconciled · date and amount locked';

  @override
  String rowsReconciledOnLocked(String date) {
    return 'Reconciled on $date · date and amount locked';
  }

  @override
  String get rowsUndoThisReconcile => 'Undo this reconciliation';

  @override
  String rowsReconciledOnCanChange(String date) {
    return 'Reconciled on $date · its category, payee and memo can still change';
  }

  @override
  String rowsReconciledOnCanChangeTransfer(String date) {
    return 'Reconciled on $date · its payee and memo can still change';
  }

  @override
  String get rowsChangeLockedAmount => 'Change the amount…';

  @override
  String rowsTakesBackReconciles(int count, String dates) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Saving undoes the reconciliations of $dates, since each later one builds on the first, and you’ll need to reconcile those $count statements again.',
      one:
          'Saving undoes the reconciliation of $dates, and you’ll need to reconcile that statement again.',
    );
    return '$_temp0';
  }

  @override
  String ledgerReconcilesTakenBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reconciliations undone',
      one: '1 reconciliation undone',
    );
    return '$_temp0';
  }

  @override
  String rowsReconciledInLocked(String account) {
    return 'Reconciled in $account · date and amount locked';
  }

  @override
  String rowsStatusTip(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'uncleared': 'Uncleared — the bank hasn’t cleared it yet, even if it shows there as pending. Click once it clears.',
      'cleared': 'Cleared — the bank has cleared it. Click to mark uncleared.',
      'other': 'Reconciled — matches a statement, so its date and amount are locked.',
    });
    return '$_temp0';
  }

  @override
  String rowsStatusTipIn(String account, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'uncleared':
          'In $account: Uncleared — the bank hasn’t cleared it yet, even if it shows there as pending. Click once it clears.',
      'cleared':
          'In $account: Cleared — the bank has cleared it. Click to mark uncleared.',
      'other':
          'In $account: Reconciled — matches a statement, so its date and amount are locked.',
    });
    return '$_temp0';
  }

  @override
  String get rowsTransferToBefore => 'To';

  @override
  String get rowsTransferToAfter => '';

  @override
  String get rowsTransferFromBefore => 'From';

  @override
  String get rowsTransferFromAfter => '';

  @override
  String rowsScheduledTransferTo(String account) {
    return 'To $account';
  }

  @override
  String rowsScheduledTransferFrom(String account) {
    return 'From $account';
  }

  @override
  String get rowsBankTipImported => 'Brought in from the bank\'s file.';

  @override
  String rowsBankTipMatched(String date) {
    return 'The bank\'s file has this row, dated $date.';
  }

  @override
  String get rowsBankTipMatchedNoDay => 'The bank\'s file has this row.';

  @override
  String rowsBankTipOtherAmount(String amount, String date) {
    return 'The bank\'s file has this row as $amount, dated $date.';
  }

  @override
  String get rowsScheduledTip =>
      'Scheduled — not in any balance until confirmed';

  @override
  String get rowsConfirm => 'Confirm';

  @override
  String rowsNewCategoryOption(String name) {
    return '+ New category “$name”';
  }

  @override
  String rowsDidYouMeanTransfer(String account) {
    return 'Did you mean “→ $account”?';
  }

  @override
  String rowsNotACategoryPickOne(String typed, String first) {
    return '“$typed” isn’t a category · pick $first, or + New category';
  }

  @override
  String rowsNotACategoryPickTwo(String typed, String first, String second) {
    return '“$typed” isn’t a category · pick $first or $second, or + New category';
  }

  @override
  String get rowsNewCategoryNote => 'new category';

  @override
  String rowsTransferFromTo(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String rowsTransferAmountFromTo(String amount, String from, String to) {
    return '$amount from $from to $to';
  }

  @override
  String get rowsErrorSameAccount => 'Can’t transfer to the same account';

  @override
  String rowsErrorNoAccount(String name) {
    return 'No account “$name”';
  }

  @override
  String rowsErrorAmount(String typed) {
    return '“$typed” isn’t an amount';
  }

  @override
  String get rowsRemember => 'Remember this category for this payee';

  @override
  String get rowsSave => 'Save';

  @override
  String get rowsAdd => 'Add';

  @override
  String rowsSum(String sum) {
    return '= $sum';
  }

  @override
  String rowsSumWithNote(String sum, String note) {
    return '= $sum · $note';
  }

  @override
  String rowsNeeds(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'when': 'Type a date',
      'account': 'Choose an account',
      'payee': 'Type a payee',
      'category': 'Choose a category',
      'other': 'Type an amount',
    });
    return '$_temp0';
  }

  @override
  String rowsEnterMissing(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'when': 'Enter a date',
      'account': 'Pick an account',
      'payee': 'Enter a payee',
      'category': 'Pick a category',
      'other': 'Enter an amount',
    });
    return '$_temp0';
  }

  @override
  String rowsNeedsMore(int count) {
    return '$count more to fill in';
  }

  @override
  String get rowsCancelEdit => 'Cancel';

  @override
  String get rowsNewCategoryBlank => 'New category';

  @override
  String get rowsSplitOption => 'Split';

  @override
  String rowsSplitLeft(String amount) {
    return '$amount left';
  }

  @override
  String phoneSplitPutOn(String amount, String category) {
    return 'Put $amount on $category';
  }

  @override
  String rowsSplitPutHere(String amount) {
    return 'Put $amount here';
  }

  @override
  String rowsSplitWhichCategory(String amount) {
    return 'Which category is $amount for?';
  }

  @override
  String rowsSplitTooMuch(String amount) {
    return '$amount too much';
  }

  @override
  String rowsSplitInAll(String amount) {
    return '$amount in all';
  }

  @override
  String get rowsSplitIsOut => 'The total is money out.';

  @override
  String get rowsSplitIsIn => 'The total is money in.';

  @override
  String get rowsSplitMakeIn => 'Change to money in';

  @override
  String get rowsSplitMakeOut => 'Change to money out';

  @override
  String get rowsSplitEven =>
      'The lines even out, so the account’s balance doesn’t change.';

  @override
  String rowsSplitSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Split · $count categories',
      one: 'Split · 1 category',
    );
    return '$_temp0';
  }

  @override
  String get rowsSplitAnother => '+ Another category';

  @override
  String get rowsSplitRemove => 'Take this category off';

  @override
  String get rowsSplitDone => 'Done';

  @override
  String rowsErrorSplitLeft(String amount) {
    return 'Place the last $amount';
  }

  @override
  String rowsErrorSplitTooMuch(String amount) {
    return 'The lines are $amount more than the total';
  }

  @override
  String rowsErrorSplitNoCategory(String amount) {
    return 'Pick a category for $amount';
  }

  @override
  String rowsErrorSplitUnknown(String name) {
    return 'There’s no category “$name”';
  }

  @override
  String rowsErrorSplitTwice(String name) {
    return '“$name” is already on another line';
  }

  @override
  String get phoneSplitTitle => 'Split';

  @override
  String phoneSplitToPlace(String amount) {
    return '$amount to place';
  }

  @override
  String phoneDeleteCategoryWhole(int count, String name, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Delete $name and the $count entries that use it ($amount in all, other categories’ shares included)?',
      one:
          'Delete $name and the 1 entry that uses it ($amount in all, other categories’ shares included)?',
    );
    return '$_temp0';
  }

  @override
  String get phoneWaitingCategoryGone =>
      'A category in it was deleted on your computer. That part will come in as Not categorized.';

  @override
  String get phoneSplitReturned => 'Returned';

  @override
  String get phoneSplitSpent => 'Spent';

  @override
  String get phoneFixing => 'Changing an entry that’s waiting';

  @override
  String get phoneFixingTaken =>
      'Your computer has taken this entry in. Save will add it as a new one.';

  @override
  String get phoneSavedAsNew =>
      'Your computer had already taken in the first one, so this is saved as a new entry. Fix or delete the first one on your computer.';

  @override
  String get phoneOpenWaiting =>
      'Open this entry? What you’ve typed on the entry screen will be cleared.';

  @override
  String get phoneOpen => 'Open';

  @override
  String get ledgerDbSplitDoesntAddUp =>
      'The split’s lines don’t add up to its amount';

  @override
  String get rowsReconciledTip =>
      'Reconciled · this matches a bank statement, so it can’t change';

  @override
  String get rowsOpeningBalanceTip =>
      'An opening balance belongs to its account';

  @override
  String get rowsAdjustmentTip => 'An adjustment belongs to its account';

  @override
  String get rowsOtherAccountDeleted => 'The other account is deleted';

  @override
  String get rowsOtherAccountArchived => 'The other account is archived';

  @override
  String get rowsHintPayee => 'Payee';

  @override
  String get rowsHintNewPayee => 'New transaction — payee';

  @override
  String get rowsHintMemo => 'Memo';

  @override
  String get rowsHintCategory => 'Category';

  @override
  String get rowsHintDate => 'Date';

  @override
  String get rowsHintAccount => 'Account';

  @override
  String rowsLessThanPlanned(String amount) {
    return '$amount less than planned:';
  }

  @override
  String rowsStillOwedDue(String date) {
    return 'Still owed, due $date';
  }

  @override
  String get rowsPaidInFull => 'Paid in full';

  @override
  String get rowsTurnItAround => 'Turn it around';

  @override
  String get rowsSwap => 'Swap';

  @override
  String get rowsPreviousMonth => 'Previous month';

  @override
  String get rowsNextMonth => 'Next month';

  @override
  String get rowsWeekdayInitials => 'Mo|Tu|We|Th|Fr|Sa|Su';

  @override
  String get rowsAfterTodayScheduled => 'After today · it will be scheduled';

  @override
  String rowsOrPressKey(String key) {
    return 'Or press $key in any field';
  }

  @override
  String get rowsReconcileTitle => 'Reconcile';

  @override
  String get rowsStatementDate => 'Statement date';

  @override
  String get rowsBankSaysYouOwe => 'Bank says you owe';

  @override
  String get rowsBankBalance => 'Bank balance';

  @override
  String get rowsNotAvailableBalance => 'Not the “available” balance';

  @override
  String get rowsClearedHere => 'Cleared here';

  @override
  String get rowsOffBy => 'Off by';

  @override
  String get rowsMatches => 'Matches';

  @override
  String get rowsBankIsLower => 'Bank is lower';

  @override
  String get rowsBankIsHigher => 'Bank is higher';

  @override
  String get rowsBankSaysOweLess => 'Bank says you owe less';

  @override
  String get rowsBankSaysOweMore => 'Bank says you owe more';

  @override
  String get rowsHintClearRows => 'Clear the rows your bank shows';

  @override
  String rowsHintNotCleared(String payee, String date, String amount) {
    return '$payee on $date is $amount and isn’t cleared';
  }

  @override
  String rowsHintDatedAfter(String payee, String date, String amount) {
    return '$payee is $amount but dated $date, after the statement';
  }

  @override
  String rowsHintClearedEarly(String payee, String date, String amount) {
    return '$payee on $date is $amount and cleared here · not at the bank yet?';
  }

  @override
  String get rowsCancel => 'Cancel';

  @override
  String rowsAdjustUpAndLock(String amount) {
    return 'Add $amount to the balance and lock';
  }

  @override
  String rowsAdjustDownAndLock(String amount) {
    return 'Take $amount off the balance and lock';
  }

  @override
  String get rowsMarkReconciled => 'Mark reconciled';

  @override
  String rowsLockTransactions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lock $count transactions',
      one: 'Lock 1 transaction',
    );
    return '$_temp0';
  }

  @override
  String setupOwedStill(String amount) {
    return 'You still owe $amount on it.';
  }

  @override
  String setupInCredit(String amount) {
    return 'It’s $amount in credit: the bank owes you.';
  }

  @override
  String setupStillIn(String amount) {
    return '$amount is still in it.';
  }

  @override
  String setupOverdrawn(String amount) {
    return 'Your accounts are $amount overdrawn, so your budget starts $amount short.';
  }

  @override
  String get setupAddAccount => 'Add account';

  @override
  String get setupNewAccount => 'New account';

  @override
  String get setupName => 'Name';

  @override
  String get setupKind => 'Type';

  @override
  String get setupKindBank => 'Bank account';

  @override
  String get setupKindCash => 'Cash';

  @override
  String get setupKindCashHint =>
      'Cash you hold: a wallet, a tin at home. There’s no statement to check it against, so it’s yours to keep true — type what you spend.';

  @override
  String get setupKindOwed => 'Credit card or loan';

  @override
  String get setupKindOwedHint =>
      'A credit card, a loan or Storepay: shows what you owe, as a positive amount, the way the bank does.';

  @override
  String get setupKindBankHint => 'Checking or savings, at a bank.';

  @override
  String get setupCancel => 'Cancel';

  @override
  String get setupStartOwedToday => 'What do you owe on it today?';

  @override
  String get setupStartInToday => 'What’s in this account today?';

  @override
  String setupStartOwedOn(String date) {
    return 'What did you owe on it on $date?';
  }

  @override
  String setupStartInOn(String date) {
    return 'What was in it on $date?';
  }

  @override
  String get setupYouOwe => 'You owe';

  @override
  String get setupBalance => 'Balance';

  @override
  String get setupOn => 'On';

  @override
  String setupCantRead(String text) {
    return '“$text” isn’t an amount';
  }

  @override
  String setupDateShouldLook(String example) {
    return 'Enter the date like $example';
  }

  @override
  String setupStartOwedHint(Object zero) {
    return 'What you’ve used, not the available limit · empty starts at $zero';
  }

  @override
  String setupStartBankHint(Object zero) {
    return 'From the bank app, a statement or what you count, not the “available” balance · empty starts at $zero';
  }

  @override
  String get setupStartImport => 'Or import a file from your bank';

  @override
  String get setupStartAccount => 'Start account';

  @override
  String get setupRename => 'Rename';

  @override
  String get setupToBank => 'Change to bank account';

  @override
  String get setupToOwed => 'Change to credit card or loan';

  @override
  String get setupArchiveMenu => 'Archive…';

  @override
  String get setupDeleteMenu => 'Delete…';

  @override
  String get setupClickToRename => 'Click to rename';

  @override
  String setupArchiveBalance(String balance) {
    return '$balance It stays in net worth, but the account won’t be in the sidebar.';
  }

  @override
  String setupArchiveScheduled(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count scheduled rows ($list) won’t show in any forecast.',
      one: '1 scheduled row ($list) won’t show in any forecast.',
    );
    return '$_temp0';
  }

  @override
  String setupArchiveTransfers(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count scheduled transfers stay on the other account’s forecast ($list). Delete them there if cancelled.',
      one:
          '1 scheduled transfer stays on the other account’s forecast ($list). Delete it there if cancelled.',
    );
    return '$_temp0';
  }

  @override
  String get setupDeleteNoRows =>
      'This deletes the account. It has no rows of its own.';

  @override
  String setupDeleteRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This deletes the account and its $count rows.',
      one: 'This deletes the account and its 1 row.',
    );
    return '$_temp0';
  }

  @override
  String setupDeleteRowsReconciled(int count, int reconciled) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'This deletes the account and its $count rows, $reconciled of them reconciled.',
      one:
          'This deletes the account and its 1 row, $reconciled of them reconciled.',
    );
    return '$_temp0';
  }

  @override
  String setupWorthDown(String amount) {
    return 'Net worth goes down by $amount.';
  }

  @override
  String setupWorthUp(String amount) {
    return 'Net worth goes up by $amount.';
  }

  @override
  String setupWorthUpOwed(String amount) {
    return 'Net worth goes up by $amount, since what you owe on it is no longer counted.';
  }

  @override
  String setupDeletePending(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count are still scheduled ($list). Confirmed later, they move money from an account that no longer exists; delete them there if cancelled.',
      one:
          'One is still scheduled ($list). Confirmed later, it moves money from an account that no longer exists; delete it there if cancelled.',
    );
    return '$_temp0';
  }

  @override
  String setupKeptOne(int count, String other, String label) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $count transfers with $other stay on $other as “$label”.',
      one: 'Its 1 transfer with $other stay on $other as “$label”.',
    );
    return '$_temp0';
  }

  @override
  String setupKeptMany(String label, String list) {
    return 'Its transfers stay on the other accounts as “$label”: $list.';
  }

  @override
  String setupKeptOn(int count, String account) {
    return '$count on $account';
  }

  @override
  String get setupArchived => 'Archived accounts';

  @override
  String setupAmountOwed(String amount) {
    return '$amount owed';
  }

  @override
  String get setupShowInSidebar => 'Show in sidebar';

  @override
  String get setupAllAccounts => 'All accounts';

  @override
  String get setupShowEveryRow => 'Show every row · Esc';

  @override
  String get setupAmountMissing => 'Type how much comes in';

  @override
  String setupAmountMissingOn(String day) {
    return 'Type how much comes in on the $day';
  }

  @override
  String get setupAmountMissingFirst =>
      'Type how much comes in on the first payday';

  @override
  String get setupAmountMissingSecond =>
      'Type how much comes in on the second payday';

  @override
  String setupOnDay(String day) {
    return 'On the $day';
  }

  @override
  String setupAtLeastOnDay(String day) {
    return 'At least on the $day';
  }

  @override
  String get setupOnFirst => 'On the first payday';

  @override
  String get setupOnSecond => 'On the second payday';

  @override
  String get setupAtLeastOnFirst => 'At least on the first payday';

  @override
  String get setupAtLeastOnSecond => 'At least on the second payday';

  @override
  String get setupWhichTwoDays => 'Say which two days of the month.';

  @override
  String get setupTwoDifferentDays => 'Use two different days of the month.';

  @override
  String setupWhenPayday(String example) {
    return 'When is a payday? ($example)';
  }

  @override
  String get setupAddYourPay => 'Add your regular income';

  @override
  String get setupYourPay => 'Your regular income';

  @override
  String get setupPaidInto => 'Paid into';

  @override
  String get setupFrom => 'From';

  @override
  String get setupEmployerHint => 'Who it’s from (optional)';

  @override
  String get setupNameHint => 'Jenny’s job, or Child support';

  @override
  String get setupPayIs => 'The amount is';

  @override
  String get setupPaySame => 'About the same each time';

  @override
  String get setupPayVaries => 'It varies';

  @override
  String get setupExpectAtLeast => 'Expect at least';

  @override
  String get setupEachPayday => 'Each payday';

  @override
  String get setupSameEachPaycheck => 'Both paydays bring the same amount';

  @override
  String get setupDifferentEachPaycheck =>
      'The two paydays bring different amounts';

  @override
  String setupLastPaycheck(String amount) {
    return 'The last time it came: $amount';
  }

  @override
  String setupLastPaychecks(int count, String lowest, String highest) {
    return 'Your last $count paychecks: lowest $lowest · highest $highest';
  }

  @override
  String setupHigherThan(int above, int count) {
    return 'Higher than $above of your last $count paychecks: the forecast may show more than comes in.';
  }

  @override
  String setupOnDaysField(String first, String second) {
    return 'On the $first and the $second';
  }

  @override
  String get setupDaysMeet =>
      'In shorter months both days land on the last day: one payday that month, not two.';

  @override
  String get setupOnWeekend => 'On a weekend';

  @override
  String get setupMonth => 'Month';

  @override
  String setupPaydaysAYear(int count) {
    return '$count paydays a year, so some months count an extra one.';
  }

  @override
  String setupNextPayday(String date, String amount) {
    return 'Next payday $date · $amount';
  }

  @override
  String setupNextPaydayOrMore(String date, String amount) {
    return 'Next payday $date · $amount or more';
  }

  @override
  String setupNextPaydayMonthly(String date, String amount, String perMonth) {
    return 'Next payday $date · $amount · about $perMonth a month';
  }

  @override
  String setupNextPaydayOrMoreMonthly(
    String date,
    String amount,
    String perMonth,
  ) {
    return 'Next payday $date · $amount or more · about $perMonth a month';
  }

  @override
  String get setupNameMissing => 'Type a name.';

  @override
  String get setupFirstPayday => 'First payday';

  @override
  String get setupHowOftenMissing => 'Say how often it comes.';

  @override
  String get setupEndsMissing => 'Say when it ends.';

  @override
  String get setupNoSetDay => 'No set day';

  @override
  String get setupEndsEarly => 'It ends before its first payday.';

  @override
  String get setupPaydays => 'Paydays';

  @override
  String get setupNoSetDayMeans =>
      'With no set day, the forecast doesn’t expect it. When it comes, mark it as Income.';

  @override
  String get setupNoRegularPay => 'I don’t have regular income';

  @override
  String get setupStopPay => 'Stop counting on this income';

  @override
  String get payMenuEdit => 'Edit…';

  @override
  String get payMenuDelete => 'Delete';

  @override
  String get payMenuDeleteAsks => 'Delete…';

  @override
  String ledgerPayStoppedNext(String name, String amount, String date) {
    return '$name stopped. $amount still to come on $date won’t be expected. Paydays that came stay.';
  }

  @override
  String ledgerPayStoppedNoNext(String name) {
    return '$name stopped. Paydays that came stay.';
  }

  @override
  String ledgerPayStoppedMovedNow(int count, String how) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories are now $how.',
      one: '1 category is now $how.',
    );
    return '$_temp0';
  }

  @override
  String get ledgerPayStoppedByMonth => 'The budget now goes by month.';

  @override
  String get stopPayTitle => 'Stop counting on this income?';

  @override
  String stopPayPerIt(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories are set by this income’s pay periods: $names',
      one: '1 category is set by this income’s pay periods: $names',
    );
    return '$_temp0';
  }

  @override
  String get stopPayFromNow => 'From now, budget them by:';

  @override
  String stopPayBillsMonthly(String names) {
    return 'Recurring payments that came every payday will come every month, starting on their next payday: $names.';
  }

  @override
  String get setupSavePay => 'Save';

  @override
  String setupNameArchived(String name) {
    return '$name (archived · no paydays until it’s back)';
  }

  @override
  String setupCategoryInto(String category, String account) {
    return '$category into $account';
  }

  @override
  String get setupPay => 'Regular income';

  @override
  String setupPayLine(String category, String amounts, String account) {
    return '$category · $amounts · into $account';
  }

  @override
  String get setupEdit => 'Edit';

  @override
  String get setupSaidNoPay =>
      'You said you don’t have regular income, so the forecast doesn’t ask for it.';

  @override
  String get setupAskAgain => 'Ask me again';

  @override
  String get setupAddOtherPay => 'Add regular income';

  @override
  String get startKeyFileName => 'BetterBudget recovery key.txt';

  @override
  String get startSave => 'Save';

  @override
  String startKeyFileText(String key, String date) {
    return 'BetterBudget recovery key\n\n$key\n\nMade $date.\n\nIt opens your BetterBudget ledger and its backups on another computer, or on a phone that records spending. BetterBudget doesn’t keep a copy, and it can’t be replaced: without it, the ledger can’t be opened anywhere else.\n\nKeep it somewhere safe, away from this computer, where the other person who manages the money can find it. Don’t keep this file in the same folder as your backups.\n';
  }

  @override
  String get startKeyTitle => 'Your recovery key';

  @override
  String get startKeyIntro =>
      'BetterBudget encrypts your ledger and its backups. This key opens them on another computer, and on each phone that records spending. This is the only time it’s shown: BetterBudget doesn’t keep a copy, and it can’t be replaced.';

  @override
  String get startKeyWhere =>
      'Keep it away from this computer, where the other person who manages the money can find it: printed with your important papers, or on another drive.';

  @override
  String get startSaveEllipsis => 'Save…';

  @override
  String get startSaved => 'Saved';

  @override
  String get startCopy => 'Copy';

  @override
  String get startCopied => 'Copied';

  @override
  String get startOldCopies =>
      'Copies you saved elsewhere with Back up to… before today aren’t encrypted. Replace them with a new Back up to….';

  @override
  String get startCopiedWarning =>
      'Copied · paste it somewhere off this computer before you continue. The clipboard is cleared in a minute.';

  @override
  String get startNotKeptWarning =>
      'If you continue without saving or copying it, it’s gone: BetterBudget can’t show it again, and if this computer is lost, your ledger and its backups can’t be opened.';

  @override
  String get startContinue => 'Continue';

  @override
  String get startEnterTitle => 'Enter your recovery key';

  @override
  String get startNewLedgerInstead => 'Start a new ledger instead…';

  @override
  String get startSetAsideTitle => 'Start a new ledger?';

  @override
  String startSetAsideBodyNamed(String name) {
    return 'The ledger already on this computer can only be opened with its own recovery key. It won’t be deleted: it’s moved aside as $name, in BetterBudget’s folder, so you can open it later if you find its key.';
  }

  @override
  String get startSetAsideBody =>
      'The ledger already on this computer can only be opened with its own recovery key. It won’t be deleted: it’s moved aside, in BetterBudget’s folder, so you can open it later if you find its key.';

  @override
  String get startCancel => 'Cancel';

  @override
  String get startSetAsideConfirm => 'Move it aside and start new';

  @override
  String get startCheckTitle => 'Check your recovery key';

  @override
  String get startCheckBody =>
      'Type the key you saved. BetterBudget checks whether it opens this ledger. It never shows the key.';

  @override
  String get startCheckAction => 'Check';

  @override
  String get startCheckNo => 'No · this key doesn’t open this ledger';

  @override
  String get startCheckYes => 'Yes · this key opens this ledger';

  @override
  String get startBackupKeyTitle => 'This backup has its own key';

  @override
  String get startBackupKeyBody =>
      'It isn’t encrypted with this ledger’s key. It may be from another ledger: type that ledger’s recovery key to restore it. Your own key doesn’t change.';

  @override
  String get startBackupKeyAction => 'Open backup';

  @override
  String get startClose => 'Close';

  @override
  String get startKeyCyrillic =>
      'Your keyboard is typing Cyrillic · switch to ABC to type the key';

  @override
  String startKeyLength(int typed, int total) {
    return '$typed of $total characters';
  }

  @override
  String get startKeyChecksum =>
      'A character is wrong · check the key against your copy';

  @override
  String get startEntryKeptKeyWrong =>
      'The key kept on this computer doesn’t open the ledger here. Type the ledger’s recovery key to open it.';

  @override
  String get startEntryLedgerHere =>
      'There’s a ledger on this computer. Type its recovery key to open it.';

  @override
  String get startEntryLedgerHereEveryLaunch =>
      'This computer has no keychain BetterBudget can use, so it asks for your recovery key each time it opens. There’s a ledger on this computer. Type its recovery key to open it.';

  @override
  String get startKeyWrongHere =>
      'That key doesn’t open the ledger on this computer';

  @override
  String startCouldntKeepKey(String error) {
    return 'Couldn’t keep the key on this computer · $error';
  }

  @override
  String get startCouldntKeepKeyNothingEncrypted =>
      'Couldn’t keep the key on this computer';

  @override
  String get startNothingEncrypted => 'Nothing was encrypted.';

  @override
  String get startCouldntOpen => 'Couldn’t open your ledger';

  @override
  String get startCouldntReadKey =>
      'Couldn’t read the key kept on this computer';

  @override
  String get startLedgerNotTouched => 'Your ledger hasn’t been touched.';

  @override
  String get startNewerLedger =>
      'Your ledger was saved by a newer BetterBudget';

  @override
  String get startNewerLedgerNote =>
      'Nothing in it was changed. Update BetterBudget on this computer, or open the newer copy you already have.';

  @override
  String get startTryAgain => 'Try again';

  @override
  String get startShowDetails => 'Show details';

  @override
  String startCopiesFailed(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count old copies couldn’t be encrypted and are still readable: $names',
      one: '1 old copy couldn’t be encrypted and is still readable: $names',
    );
    return '$_temp0';
  }

  @override
  String startCopiesEncrypted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Encrypted $count old copies of your ledger',
      one: 'Encrypted 1 old copy of your ledger',
    );
    return '$_temp0';
  }

  @override
  String startEncryptedCopyFailed(String name) {
    return 'The encrypted copy of $name didn’t check out';
  }

  @override
  String get startRestoreNothingInto => 'Nothing to restore into';

  @override
  String get startRestoreNewer =>
      'That backup is from a newer BetterBudget · update the app first';

  @override
  String get startRestoreNotABackup => 'That file isn’t a BetterBudget backup';

  @override
  String get startRestoreNeedsKey =>
      'That backup can’t be opened with this ledger’s key · it may be from another ledger, or damaged';

  @override
  String get startRestoreWrongKey =>
      'That key doesn’t open this backup · it may be from another ledger, or damaged';

  @override
  String get startRestoreDamaged => 'That backup is damaged';

  @override
  String get startRestoreNoAccounts => 'That backup has no accounts in it';

  @override
  String get startUncleared => 'Uncleared';

  @override
  String get startCleared => 'Cleared';

  @override
  String get startReconciled => 'Reconciled';

  @override
  String get startOpeningBalance => 'Opening balance';

  @override
  String get startOpeningBalances => 'Opening balance';

  @override
  String get startBalanceAdjustments => 'Balance adjustments';

  @override
  String get startReconcileAdjustment => 'Reconcile adjustment';

  @override
  String get startTransfer => 'Transfer';

  @override
  String startSplitCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count categories',
      one: '1 category',
    );
    return '$_temp0';
  }

  @override
  String startDeletedAccount(String name) {
    return '$name (deleted)';
  }

  @override
  String startStaleNote(int days) {
    return 'not cleared for $days days';
  }

  @override
  String startNotOnStatement(String date) {
    return 'not on the $date statement';
  }

  @override
  String get startDueYesterday => 'due yesterday';

  @override
  String startDueDaysAgo(int days) {
    return 'due $days days ago';
  }

  @override
  String get rowsDueYesterdayNotInWorking =>
      'due yesterday · not in your balance yet';

  @override
  String rowsDueDaysAgoNotInWorking(int days) {
    return 'due $days days ago · not in your balance yet';
  }

  @override
  String startDayOn(String ordinal, int day, String isTwo) {
    return '$ordinal';
  }

  @override
  String startPayMonthly(String day) {
    return 'monthly on the $day';
  }

  @override
  String startPayTwiceMonthly(String first, String second, int firstDay) {
    return 'on the $first and $second';
  }

  @override
  String get startPayEveryWeek => 'every week';

  @override
  String startPayEveryWeeks(int weeks) {
    return 'every $weeks weeks';
  }

  @override
  String startPayAmountWhen(String amount, String when) {
    return '$amount $when';
  }

  @override
  String startPayAmountOrMoreWhen(String amount, String when) {
    return '$amount or more $when';
  }

  @override
  String startPayAmountDotWhen(String amount, String when) {
    return '$amount · $when';
  }

  @override
  String startPayAmountOrMoreDotWhen(String amount, String when) {
    return '$amount or more · $when';
  }

  @override
  String startPaySplit(
    String first,
    String firstDay,
    String second,
    String secondDay,
  ) {
    return '$first on the $firstDay and $second on the $secondDay';
  }

  @override
  String startPaySplitAtLeast(
    String first,
    String firstDay,
    String second,
    String secondDay,
  ) {
    return 'at least $first on the $firstDay and $second on the $secondDay';
  }

  @override
  String get startThisPayPeriod => 'This pay period';

  @override
  String get startThisMonth => 'This month';

  @override
  String get importButton => 'Import transactions…';

  @override
  String importTitle(Object account) {
    return 'Import into $account';
  }

  @override
  String get importExcelFiles => 'Excel files';

  @override
  String get importTextFiles => 'Text files (CSV)';

  @override
  String get importOfxFiles => 'Bank downloads (OFX, QFX, QBO)';

  @override
  String importCouldntRead(Object file) {
    return 'Couldn’t read $file. BetterBudget reads Excel (.xls, .xlsx), CSV and OFX files.';
  }

  @override
  String get importWhichAccount => 'Which account is this file for?';

  @override
  String importSentNoAccount(Object file) {
    return 'To import $file, first add the bank account or card it’s from on Accounts.';
  }

  @override
  String importFileDays(Object from, Object to) {
    return 'Rows from $from to $to';
  }

  @override
  String importFileOneDay(Object day) {
    return 'Rows on $day';
  }

  @override
  String importLocked(Object file) {
    return '$file is locked. Open it in Excel or Numbers (type its password if it asks for one), save a copy without a password, and import that copy.';
  }

  @override
  String importCouldntReadDamaged(Object file) {
    return 'Couldn’t read $file. The file may be damaged; download it from your bank again.';
  }

  @override
  String importNoDates(Object file) {
    return '$file has no rows with a date in them.';
  }

  @override
  String get importSavedColumns =>
      'Read with the columns you set for this account last time.';

  @override
  String get importChangeColumns => 'Change columns';

  @override
  String get importColumnsHint =>
      'Choose what each column holds. The app filled in its best guess; check the date and the amount.';

  @override
  String get importRoleIgnore => 'Not used';

  @override
  String get importRoleDate => 'Date';

  @override
  String get importRoleAmount => 'Amount (+ in, − out)';

  @override
  String get importRoleIn => 'Money in';

  @override
  String get importRoleOut => 'Money out';

  @override
  String get importRolePayee => 'Payee';

  @override
  String get importRoleMemo => 'Memo';

  @override
  String get importRoleBalance => 'Bank’s balance';

  @override
  String get importNeedDateAmount =>
      'Choose the date column and the amount (or money in and money out).';

  @override
  String get importDateOrder => 'Dates in this file:';

  @override
  String importDayFirst(Object date) {
    return 'Day first: $date';
  }

  @override
  String importMonthFirst(Object date) {
    return 'Month first: $date';
  }

  @override
  String get importSignLabel => 'In the amount column:';

  @override
  String get importMinusOut => 'minus is money out';

  @override
  String get importPlusOut => 'plus is money out';

  @override
  String importCountToImport(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows to import',
      one: '1 row to import',
    );
    return '$_temp0';
  }

  @override
  String importCountSkipped(int count) {
    return '$count skipped';
  }

  @override
  String importHeldCome(int count, Object amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The $count rows the opening balance already counts come to $amount.',
      one: 'The 1 row the opening balance already counts comes to $amount.',
    );
    return '$_temp0';
  }

  @override
  String importBalanceOff(int row, Object found, Object expected) {
    return 'Row $row of the file: the bank’s balance is $found, but the amounts before it come to $expected. A column may be set wrong. You can still import.';
  }

  @override
  String importBalanceOffCount(int count) {
    return '$count rows don’t add up in all.';
  }

  @override
  String importClearedMatches(Object amount) {
    return 'After this, the cleared balance matches the bank: $amount.';
  }

  @override
  String importClearedDiffers(Object ours, Object bank, Object diff) {
    return '$diff apart from the bank. After this, the cleared balance is $ours; the bank’s file ends at $bank. Rows from before this file, or ones not cleared, can make the difference.';
  }

  @override
  String importClearedMatchesOn(Object amount, Object date) {
    return 'After this, the cleared balance matches the bank’s on $date: $amount.';
  }

  @override
  String importClearedDiffersOn(
    Object ours,
    Object bank,
    Object date,
    Object diff,
  ) {
    return '$diff apart from the bank. After this, the cleared balance is $ours; the bank’s was $bank on $date. Rows after that day, rows from before this file, or ones not cleared, can make the difference.';
  }

  @override
  String importStartsEnds(Object start, Object from, Object end, Object to) {
    return 'This file starts at $start on $from and ends at $end on $to. The account starts from it.';
  }

  @override
  String importStartsEndsOwed(
    Object start,
    Object from,
    Object end,
    Object to,
  ) {
    return 'This file starts with $start owed on $from and ends with $end owed on $to. The account starts from it.';
  }

  @override
  String get importStartFrom => 'Start from';

  @override
  String get importWholeFile => 'The whole file';

  @override
  String importEarlierLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count earlier rows in this file are left out',
      one: '1 earlier row in this file is left out',
    );
    return '$_temp0';
  }

  @override
  String importStartsOn(Object from, Object start, Object end, Object to) {
    return 'The account starts on $from at $start. The file ends at $end on $to.';
  }

  @override
  String importStartsOnOwed(Object from, Object start, Object end, Object to) {
    return 'The account starts on $from with $start owed. The file ends with $end owed on $to.';
  }

  @override
  String importNoBalance(Object question) {
    return 'This file doesn’t give a balance. $question';
  }

  @override
  String importNoBalanceHint(Object zero) {
    return 'Empty starts the account at $zero before the file’s first row';
  }

  @override
  String importBillPaid(
    String name,
    String amount,
    String due,
    String paid,
    String bank,
  ) {
    return '$name $amount, due $due, was paid on $paid by “$bank”: it’s confirmed and cleared.';
  }

  @override
  String importBillsPaidMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more payments waiting for Confirm are paid the same way.',
      one: '1 more payment waiting for Confirm is paid the same way.',
    );
    return '$_temp0';
  }

  @override
  String importBillsPaidLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments made',
      one: '1 payment made',
    );
    return '$_temp0';
  }

  @override
  String importDoOnlyClearRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Clear $count rows',
      one: 'Clear 1 row',
    );
    return '$_temp0';
  }

  @override
  String importDo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Import $count rows',
      one: 'Import 1 row',
    );
    return '$_temp0';
  }

  @override
  String get importNothingNew => 'Nothing new in this file';

  @override
  String get importCancel => 'Cancel';

  @override
  String importDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count rows',
      one: 'Imported 1 row',
    );
    return '$_temp0';
  }

  @override
  String importMatchedToast(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count typed rows now cleared',
      one: '1 typed row now cleared',
    );
    return '$_temp0';
  }

  @override
  String importUncategorizedToast(int count, Object name) {
    return '$count in “$name”';
  }

  @override
  String get importUncategorized => 'Not categorized';

  @override
  String get importCouldntImportRows => 'Couldn’t import those rows';

  @override
  String importCouldntImport(Object problem) {
    return 'Couldn’t import: $problem';
  }

  @override
  String importDoClear(int count, int cleared) {
    return 'Import $count rows · clear $cleared';
  }

  @override
  String importDoOnlyClear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Clear $count typed rows',
      one: 'Clear 1 typed row',
    );
    return '$_temp0';
  }

  @override
  String importNoAmountRows(int count, Object rows) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Rows $rows of the file have a date but no amount this can read, so they’re left out.',
      one:
          'Row $rows of the file has a date but no amount this can read, so it’s left out.',
    );
    return '$_temp0';
  }

  @override
  String importOverlap(Object from, Object to, int count) {
    return 'The new rows fall between $from and $to, where this account already has $count imported rows. If this file repeats an earlier one in another form, they’re duplicates.';
  }

  @override
  String get importLeaveNewOut => 'Leave the new rows out';

  @override
  String importMaybeSame(
    String payee,
    String typed,
    String typedDate,
    String bank,
    String bankDate,
  ) {
    return 'You typed $payee $typed on $typedDate. The bank has $bank on $bankDate.';
  }

  @override
  String importSamePurchase(String amount) {
    return 'Same purchase: take the bank’s $amount';
  }

  @override
  String importUnmatched(int count, Object from, Object to, Object list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count rows you typed between $from and $to aren’t in this file: $list. They stay not cleared.',
      one:
          '1 row you typed between $from and $to isn’t in this file: $list. It stays not cleared.',
    );
    return '$_temp0';
  }

  @override
  String importUnmatchedItem(Object payee, Object amount, Object date) {
    return '$payee $amount on $date';
  }

  @override
  String importUnmatchedMore(int count) {
    return '$count more';
  }

  @override
  String rowsLeftOther(Object account) {
    return 'Sent from $account:';
  }

  @override
  String rowsArrivesOther(Object account) {
    return 'Arrives in $account:';
  }

  @override
  String rowsErrorLeftOther(Object account) {
    return 'Enter the amount sent from $account';
  }

  @override
  String rowsErrorArrivesOther(Object account) {
    return 'Enter the amount arriving in $account';
  }

  @override
  String rowsRatePer(String rate, String one) {
    return '$rate per $one';
  }

  @override
  String get ledgerDbOtherCurrency => 'That account is in another currency';

  @override
  String get ledgerDbNeedsOtherAmount =>
      'Accounts in two currencies need a transfer with both amounts';

  @override
  String get setupCurrency => 'Currency';

  @override
  String get setupCurrencyHint =>
      'Every amount in this account is in it, and it can’t be changed later yet. Net worth shows each currency on its own line.';

  @override
  String rowsExchangeNote(
    Object account,
    Object amount,
    Object rate,
    String one,
  ) {
    return '$account: $amount · $rate per $one';
  }

  @override
  String savingsOtherHeld(String account, String amount) {
    return '$account $amount';
  }

  @override
  String savingsOtherOwed(String account, String amount) {
    return '$account $amount owed';
  }

  @override
  String savingsOnlyOne(String accounts, String currency) {
    return 'Not counted here yet: $accounts. Savings counts one currency for now: $currency.';
  }

  @override
  String importFileIn(
    String fileCurrency,
    String account,
    String accountCurrency,
    String example,
    String asIs,
  ) {
    return 'This file looks like it’s in $fileCurrency, and $account is in $accountCurrency. Amounts come in as they are: $example would become $asIs.';
  }

  @override
  String get ledgerNewerLedger =>
      'it was saved by a newer version of BetterBudget. Open it with that version; nothing here was changed.';

  @override
  String importBeforeOpening(int count, Object amount, Object date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count rows are dated on or before this account’s opening balance ($amount on $date), which already counts them.',
      one:
          '1 row is dated on or before this account’s opening balance ($amount on $date), which already counts it.',
    );
    return '$_temp0';
  }

  @override
  String importMoveOpening(Object date, Object amount) {
    return 'Move the opening balance to $date at $amount';
  }

  @override
  String get importKeepOpening => 'Leave it (those rows count twice)';

  @override
  String importEndsEarly(
    Object fileEnd,
    Object amount,
    Object date,
    Object bankEnd,
    Object missing,
  ) {
    return 'This file ends on $fileEnd, before this account’s opening balance ($amount on $date). The file ends at $bankEnd, so rows worth $missing from between those days aren’t in it.';
  }

  @override
  String importStartAsFile(Object amount, Object date) {
    return 'Start the account at $amount on $date, as the file says';
  }

  @override
  String importKeepStated(Object amount, Object date, Object start) {
    return 'Keep $amount for $date: the account would start at $start';
  }

  @override
  String importExportThrough(Object date) {
    return 'Next, export from your bank through $date and import that too.';
  }

  @override
  String ledgerStatedApart(
    Object given,
    Object date,
    Object here,
    Object last,
  ) {
    return 'You gave $given for $date, and the rows here come to $here by then. Rows after $last aren’t here yet.';
  }

  @override
  String ledgerStatedApartNoBank(Object given, Object date, Object here) {
    return 'You gave $given for $date, and the rows here come to $here by then. Some rows up to that day aren’t here yet.';
  }

  @override
  String ledgerStatedApartReached(Object given, Object date, Object here) {
    return 'You gave $given for $date, but the rows here come to $here by then, and the bank’s rows reach that day. The balance you gave may be off.';
  }

  @override
  String get ledgerStatedHide => 'Stop showing this';

  @override
  String ledgerStatedHidden(Object amount, Object date) {
    return 'Stopped showing how far this account is from $amount on $date';
  }

  @override
  String importOpeningMovedToast(Object date, Object amount) {
    return 'opening balance now $amount on $date';
  }

  @override
  String get planAssigned => 'Assigned';

  @override
  String get planSpent => 'Spent';

  @override
  String get planPayPeriod => 'Pay period';

  @override
  String get planViewMonth => 'Month';

  @override
  String get planViewTip =>
      'View by month, or by the periods of one regular income';

  @override
  String planPeriodTitle(String name, String start, String end) {
    return '$name · $start–$end';
  }

  @override
  String get planPeriodPrev => 'Previous period';

  @override
  String get planPeriodNext => 'Next period';

  @override
  String get planBackToToday => 'Back to today';

  @override
  String get planAssignTip =>
      'Click to type how much to assign · Tab for the next';

  @override
  String planAssignUndo(String amount, String category) {
    return 'Assign $amount to $category';
  }

  @override
  String planShowAllRows(String usage) {
    return '$usage · show them';
  }

  @override
  String planStartOffer(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$amount was spent in $count categories before anything was assigned. It counts against them this period.',
      one:
          '$amount was spent in 1 category before anything was assigned. It counts against it this period.',
    );
    return '$_temp0';
  }

  @override
  String planStartLater(String date) {
    return 'Start the budget on $date instead';
  }

  @override
  String get planStartKeep => 'Keep it as it is';

  @override
  String planStartLaterUndo(String date) {
    return 'Start the budget on $date';
  }

  @override
  String planMoneyBack(String amount, String category) {
    return '$amount assigned to $category goes back to Left to assign';
  }

  @override
  String get setupLoanPaidFrom => 'Payments come out of';

  @override
  String get setupLoanNoCategory => 'No category';

  @override
  String setupLoanPaidFromUndo(String loan, String category) {
    return '$loan paid from $category';
  }

  @override
  String setupLoanNoCategoryUndo(String loan) {
    return '$loan paid from no category';
  }

  @override
  String get appearanceColorsTitle => 'Colors';

  @override
  String appearanceColorsUndoLabel(String name) {
    return 'Colors: $name';
  }

  @override
  String get schemeBetterBudget => 'BetterBudget';

  @override
  String get schemeGroupMonochromatic => 'Monochromatic';

  @override
  String get schemeGroupRomantic => 'Romantic';

  @override
  String get schemeGroupPlayful => 'Playful';

  @override
  String get schemeGroupVibrant => 'Vibrant';

  @override
  String get schemeGroupNeutral => 'Neutral';

  @override
  String get schemeGroupTranquil => 'Tranquil';

  @override
  String get schemeGroupSeasonal => 'Seasonal';

  @override
  String get schemeStormyMorning => 'Stormy morning';

  @override
  String get schemeMossyHollow => 'Mossy hollow';

  @override
  String get schemeBlueEclipse => 'Blue eclipse';

  @override
  String get schemeLushForest => 'Lush forest';

  @override
  String get schemeGreenJuice => 'Green juice';

  @override
  String get schemeChiliSpice => 'Chili spice';

  @override
  String get schemeChocolateTruffle => 'Chocolate truffle';

  @override
  String get schemeInkWash => 'Ink wash';

  @override
  String get schemeGoldenTaupe => 'Golden taupe';

  @override
  String get schemeWisteriaBloom => 'Wisteria bloom';

  @override
  String get schemeBurntSienna => 'Burnt sienna';

  @override
  String get schemeBloomingRomance => 'Blooming romance';

  @override
  String get schemeDesertDusk => 'Desert dusk';

  @override
  String get schemeLavenderFields => 'Lavender fields';

  @override
  String get schemeHydrangea => 'Hydrangea';

  @override
  String get schemeCactusFlower => 'Cactus flower';

  @override
  String get schemeWildflowers => 'Wildflowers';

  @override
  String get schemeCountryGarden => 'Country garden';

  @override
  String get schemeLotusGarden => 'Lotus garden';

  @override
  String get schemeIrisGarden => 'Iris garden';

  @override
  String get schemeFreshPeach => 'Fresh peach';

  @override
  String get schemeGoldenHour => 'Golden hour';

  @override
  String get schemeSpicedChai => 'Spiced chai';

  @override
  String get schemeCherryBlossom => 'Cherry blossom';

  @override
  String get schemeEveningRose => 'Evening rose';

  @override
  String get schemePastelGarden => 'Pastel garden';

  @override
  String get schemeTuscanSunset => 'Tuscan sunset';

  @override
  String get schemeZestyLemon => 'Zesty lemon';

  @override
  String get schemeCaliforniaBeaches => 'California beaches';

  @override
  String get schemeFreshlySqueezed => 'Freshly squeezed';

  @override
  String get schemePistachioDream => 'Pistachio dream';

  @override
  String get schemeMangoPopsicle => 'Mango popsicle';

  @override
  String get schemeGuava => 'Guava';

  @override
  String get schemeGlowingHorizon => 'Glowing horizon';

  @override
  String get schemeSunnyDay => 'Sunny day';

  @override
  String get schemeRetroSunset => 'Retro sunset';

  @override
  String get schemeBubblegumPop => 'Bubblegum pop';

  @override
  String get schemeCottonCandySkies => 'Cotton candy skies';

  @override
  String get schemeElectricKiwi => 'Electric kiwi';

  @override
  String get schemeWatermelonSplash => 'Watermelon splash';

  @override
  String get schemeAlchemicalReaction => 'Alchemical reaction';

  @override
  String get schemeElectropop => 'Electropop';

  @override
  String get schemeCoolRevival => 'Cool revival';

  @override
  String get schemeNeonJungle => 'Neon jungle';

  @override
  String get schemeSharpEdge => 'Sharp edge';

  @override
  String get schemeElectricFusion => 'Electric fusion';

  @override
  String get schemeFireworks => 'Fireworks';

  @override
  String get schemeSpaceBerries => 'Space berries';

  @override
  String get schemePopArt => 'Pop art';

  @override
  String get schemeUrbanGraffiti => 'Urban graffiti';

  @override
  String get schemeNeonNoir => 'Neon noir';

  @override
  String get schemeTropicalPunch => 'Tropical punch';

  @override
  String get schemeCobaltSky => 'Cobalt sky';

  @override
  String get schemeTechnicolorDream => 'Technicolor dream';

  @override
  String get schemeJewelBox => 'Jewel box';

  @override
  String get schemeSaltAndPepper => 'Salt and pepper';

  @override
  String get schemeQuiteClear => 'Quite clear';

  @override
  String get schemeGothicNoir => 'Gothic noir';

  @override
  String get schemeYachtClub => 'Yacht club';

  @override
  String get schemeQuietLuxury => 'Quiet luxury';

  @override
  String get schemeNightSands => 'Night sands';

  @override
  String get schemeHarborHaze => 'Harbor haze';

  @override
  String get schemeOldPhotograph => 'Old photograph';

  @override
  String get schemeCappuccino => 'Cappuccino';

  @override
  String get schemeBreakfastTea => 'Breakfast tea';

  @override
  String get schemeCozyCampfire => 'Cozy campfire';

  @override
  String get schemeStonePath => 'Stone path';

  @override
  String get schemeDesertMirage => 'Desert mirage';

  @override
  String get schemeHoneycomb => 'Honeycomb';

  @override
  String get schemeUrbanLoft => 'Urban loft';

  @override
  String get schemeSpicedMocha => 'Spiced mocha';

  @override
  String get schemeCharmingSeaside => 'Charming seaside';

  @override
  String get schemeCalmBlue => 'Calm blue';

  @override
  String get schemeBeachfrontViews => 'Beachfront views';

  @override
  String get schemeUnderTheMoonlight => 'Under the moonlight';

  @override
  String get schemeLavenderLullaby => 'Lavender lullaby';

  @override
  String get schemeMintyFresh => 'Minty fresh';

  @override
  String get schemeRetroCalm => 'Retro calm';

  @override
  String get schemeSiltstone => 'Siltstone';

  @override
  String get schemeEmeraldOdyssey => 'Emerald odyssey';

  @override
  String get schemeOceanTide => 'Ocean tide';

  @override
  String get schemePeachSkyline => 'Peach skyline';

  @override
  String get schemeMountainMist => 'Mountain mist';

  @override
  String get schemeMorningDew => 'Morning dew';

  @override
  String get schemeFrozenLake => 'Frozen lake';

  @override
  String get schemeOliveGrove => 'Olive grove';

  @override
  String get schemeCoastalMorning => 'Coastal morning';

  @override
  String get schemeEucalyptusGrove => 'Eucalyptus grove';

  @override
  String get schemeSoftSpring => 'Soft spring';

  @override
  String get schemeAutumnLeaves => 'Autumn leaves';

  @override
  String get schemeWinterChill => 'Winter chill';

  @override
  String get schemeSpringEnergy => 'Spring energy';

  @override
  String get schemePumpkinSpiceSeason => 'Pumpkin spice season';

  @override
  String get schemeIslandOasis => 'Island oasis';

  @override
  String get schemeAutumnOrchard => 'Autumn orchard';

  @override
  String get schemeTropicalRainforest => 'Tropical rainforest';

  @override
  String get schemeWildflowerMeadow => 'Wildflower meadow';

  @override
  String get schemeHarvestMoon => 'Harvest moon';

  @override
  String get schemeWinterBerry => 'Winter berry';

  @override
  String get schemeSummerBreeze => 'Summer breeze';

  @override
  String appearanceColorsShowAll(int count) {
    return 'See all $count colors';
  }

  @override
  String get appearanceColorsHide => 'Hide the colors';

  @override
  String planRepeatMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count months',
      one: 'Every month',
    );
    return '$_temp0';
  }

  @override
  String planRepeatYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count years',
      one: 'Every year',
    );
    return '$_temp0';
  }

  @override
  String planPlannedLine(String plan) {
    return 'Planned $plan';
  }

  @override
  String planMonthShare(String amount, String month) {
    return '$amount of $month’s this pay period';
  }

  @override
  String planAboutMonthShare(String amount, String month) {
    return 'about $amount of $month’s this pay period';
  }

  @override
  String planSplitOnce(String month) {
    return 'Your Assigned from $month on is now kept by paycheck, so each paycheck shows its own part. Month totals didn’t change. A copy of your ledger from before is in Backups.';
  }

  @override
  String planSpentAhead(String amount, String month) {
    return '$amount past this pay period’s part, which $month’s money still covers';
  }

  @override
  String phoneSavedAhead(String category, String over, String month) {
    return '$category · $over past this pay period’s part, which $month’s money still covers';
  }

  @override
  String phoneAheadNow(String over, String month) {
    return '$over past this pay period’s part, which $month’s money still covers';
  }

  @override
  String get planByMonth => 'By month';

  @override
  String get planByPaycheck => 'By paycheck';

  @override
  String planByPaychecksOf(String name) {
    return 'By $name’s paychecks';
  }

  @override
  String get settingsBudgetTitle => 'Budget';

  @override
  String get setupBudgetByQ => 'Do you budget by month or by paycheck?';

  @override
  String get budgetByHint =>
      'By paycheck, the Budget page shows one paycheck at a time, and each month’s money is shared out over the paychecks it pays for.';

  @override
  String planMonthYear(String month, String year) {
    return '$month $year';
  }

  @override
  String planEachMonth(String amount) {
    return '$amount a month';
  }

  @override
  String planEachMonthFrom(String amount, String date) {
    return '$amount a month from $date';
  }

  @override
  String planEachPayFrom(String amount, String date) {
    return '$amount each pay period from $date';
  }

  @override
  String planEachPay(String amount) {
    return '$amount each pay period';
  }

  @override
  String planThisMonth(String amount) {
    return '$amount this month';
  }

  @override
  String planThisPay(String amount) {
    return '$amount this pay period';
  }

  @override
  String planPaidFromArchived(String account) {
    return '$account is archived, so this payment isn’t in any forecast';
  }

  @override
  String planEachPayOf(String amount, String name) {
    return '$amount each pay period · $name';
  }

  @override
  String planAboutThisMonth(String amount) {
    return 'about $amount this month';
  }

  @override
  String planAboutThisPay(String amount) {
    return 'about $amount this pay period';
  }

  @override
  String planStillFor(String amount, String start, String end) {
    return '$amount still to assign for $start–$end';
  }

  @override
  String planPlusNext(String amount) {
    return 'plus about $amount toward the next';
  }

  @override
  String get planNoCarry => 'what’s left goes back to Left to assign';

  @override
  String planWentBack(String amount) {
    return '$amount left last month went back to Left to assign';
  }

  @override
  String planDue(String amount, String date) {
    return '$amount due $date';
  }

  @override
  String planWasDue(String amount, String date) {
    return '$amount was due $date';
  }

  @override
  String planBy(String amount, String date) {
    return '$amount by $date';
  }

  @override
  String planPaidOn(String date) {
    return 'paid $date';
  }

  @override
  String get planTotal => 'Total';

  @override
  String get planOnTrack => 'on track';

  @override
  String planShort(String amount) {
    return '$amount short';
  }

  @override
  String get planPaidFromGoneShort => 'Its account is archived';

  @override
  String planOtherRowsShort(String amount) {
    return '$amount not counted';
  }

  @override
  String get planEditTip => 'Click to change the plan';

  @override
  String get planKeyBank => 'Bank';

  @override
  String get planKeyCash => 'Cash';

  @override
  String get planKeyCashBank => 'Cash & bank';

  @override
  String get planKeyOverspent => 'Overspent';

  @override
  String planSumFromMonth(String month) {
    return 'From $month';
  }

  @override
  String get planSumHadBefore => 'Had before the budget';

  @override
  String get planSumExchanged => 'Exchanged';

  @override
  String get settingsHadBefore => 'Had before the budget';

  @override
  String settingsHadBeforeHintOn(String date) {
    return 'The budget uses the income that comes in from $date on, and the money you had that day, typed here.';
  }

  @override
  String get settingsHadBeforeHintOff =>
      'The budget uses the income that comes in from the day you first assign money, and the money you had that day, typed here.';

  @override
  String settingsHadBeforeSet(String amount) {
    return 'Had before the budget: $amount';
  }

  @override
  String get settingsHadBeforeCleared => 'Had before the budget no longer used';

  @override
  String get planSumFromPay => 'From the pay period before';

  @override
  String planSpentMonthLoose(String month, String spent, String loose) {
    return 'Spent in $month: $spent, $loose of it not yet in a category';
  }

  @override
  String planSpentThisPayLoose(String spent, String loose) {
    return 'Spent this pay period: $spent, $loose of it not yet in a category';
  }

  @override
  String planSpentPayLoose(String spent, String loose) {
    return 'Spent in that pay period: $spent, $loose of it not yet in a category';
  }

  @override
  String planSpentMonth(String month, String spent) {
    return 'Spent in $month: $spent';
  }

  @override
  String planSpentThisPay(String spent) {
    return 'Spent this pay period: $spent';
  }

  @override
  String planSpentPay(String spent) {
    return 'Spent in that pay period: $spent';
  }

  @override
  String planSumShortFromMonth(String month) {
    return 'Short from $month';
  }

  @override
  String get planSumShortFromPay => 'Short from the pay period before';

  @override
  String get planSumOldDebt => 'Old card and loan debt paid';

  @override
  String get planSumLaterMonth => 'Assigned to later months';

  @override
  String get planSumLaterPay => 'Assigned to later pay periods';

  @override
  String get planKeyNotAssigned => 'Left to assign';

  @override
  String get planKeyNotBegun =>
      'Spending counts against a category once you assign money to it.';

  @override
  String planBeganMovedBack(String date) {
    return 'the budget now begins $date, so spending from then on counts against its categories';
  }

  @override
  String planAssignedTo(String amount, String category) {
    return 'Assigned $amount to $category';
  }

  @override
  String planKeyBeganInside(String date) {
    return 'Income and spending before $date, when the budget began, aren’t counted.';
  }

  @override
  String get planMoveNothingFrom =>
      'No other category in this currency has money to move, and none is unassigned.';

  @override
  String get planKeyOver => 'Assigned too much';

  @override
  String get planKeyOverSpent => 'Over budget';

  @override
  String planKeyOverCarriedMonth(String month) {
    return 'Still short from $month';
  }

  @override
  String get planKeyOverCarriedPay => 'Still short from the pay period before';

  @override
  String get planKeyOverMixed => 'Over-allocated';

  @override
  String planKeyOverAssignedPart(String amount) {
    return '$amount assigned too much';
  }

  @override
  String planKeyOverSpentPart(String amount) {
    return '$amount overspent';
  }

  @override
  String planKeyOverExchangedPart(String amount) {
    return '$amount exchanged';
  }

  @override
  String planKeyOverLoosePart(String amount) {
    return '$amount not categorized';
  }

  @override
  String planKeyOverCarriedMonthPart(String amount, String month) {
    return '$amount short from $month';
  }

  @override
  String planKeyOverCarriedPayPart(String amount) {
    return '$amount short from the pay period before';
  }

  @override
  String get planFill => 'Fill categories';

  @override
  String planFilledCount(int count) {
    return 'Filled $count categories';
  }

  @override
  String get planReduce => 'Fix over-allocation';

  @override
  String planReduceIn(String symbol) {
    return 'Fix $symbol over-allocation';
  }

  @override
  String get planFixHint => 'Choose which categories get less money.';

  @override
  String planTakeShort(String amount) {
    return 'Still over-allocated by $amount';
  }

  @override
  String get planTakeEven => 'No longer over-allocated';

  @override
  String planTakeSpare(String amount) {
    return 'Left to assign: $amount';
  }

  @override
  String planTakeLeft(String amount) {
    return '$amount left';
  }

  @override
  String get planTakeFill => 'Reduce this category by what’s needed';

  @override
  String planTakePast(String amount) {
    return '$amount more than it has left';
  }

  @override
  String planTakeConfirm(String amount) {
    return 'Reduce by $amount';
  }

  @override
  String planTook(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reduced $count categories by $amount',
      one: 'Reduced 1 category by $amount',
    );
    return '$_temp0';
  }

  @override
  String ledgerWaitingTip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions have no category',
      one: '1 transaction has no category',
    );
    return '$_temp0';
  }

  @override
  String planFilled(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Assigned $amount to $count categories',
      one: 'Assigned $amount to 1 category',
    );
    return '$_temp0';
  }

  @override
  String planSetUndo(String category) {
    return 'Plan for $category';
  }

  @override
  String planRemoveUndo(String category) {
    return 'Remove the plan for $category';
  }

  @override
  String planWentBackPay(String amount) {
    return '$amount left last pay period went back to Left to assign';
  }

  @override
  String planWentBackOn(String amount, String date) {
    return '$amount went back to Left to assign on $date';
  }

  @override
  String planReturns(String amount, String category) {
    return '$amount that went back returns to $category, so what’s left to assign goes down by that much';
  }

  @override
  String get planMoneyCurrency => 'Currency';

  @override
  String planMoneyUndo(String category) {
    return 'Accounts for $category';
  }

  @override
  String planMoneyCurrencyUndo(String category, String symbol) {
    return '$category is now in $symbol';
  }

  @override
  String planMoneyChange(String amount) {
    return 'Changing the currency sends the $amount assigned to it back to Left to assign and removes its plan';
  }

  @override
  String planMoneyChangeAmount(String amount) {
    return 'Changing the currency sends the $amount assigned to it back to Left to assign';
  }

  @override
  String get planMoneyChangePlan => 'Changing the currency removes its plan';

  @override
  String planMoneyRestOne(
    String held,
    String account,
    String category,
    String rest,
  ) {
    return '$held of what’s in $account is for $category. $rest there is in no category.';
  }

  @override
  String planOtherRows(int count, String amount, String symbol, String other) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$amount in $count rows isn’t counted here (this category is in $symbol); it came out of the $other left to assign',
      one:
          '$amount in 1 row isn’t counted here (this category is in $symbol); it came out of the $other left to assign',
    );
    return '$_temp0';
  }

  @override
  String get planEdit => 'Edit';

  @override
  String get emojiChoose => 'Choose an emoji';

  @override
  String get emojiChange => 'Change the emoji';

  @override
  String get emojiGroupBudget => 'For a budget';

  @override
  String get emojiGroupSmileys => 'Faces and feelings';

  @override
  String get emojiGroupPeople => 'People';

  @override
  String get emojiGroupNature => 'Animals and nature';

  @override
  String get emojiGroupFood => 'Food and drink';

  @override
  String get emojiGroupTravel => 'Travel and places';

  @override
  String get emojiGroupActivities => 'Sports and fun';

  @override
  String get emojiGroupObjects => 'Things';

  @override
  String get emojiGroupSymbols => 'Signs and symbols';

  @override
  String get emojiGroupFlags => 'Flags';

  @override
  String get emojiFind => 'Find an emoji: meat, car, gift…';

  @override
  String emojiNoneFound(String typed) {
    return 'No emoji found for “$typed”.';
  }

  @override
  String get emojiNone => 'No emoji';

  @override
  String planFundOverAssigned(String amount) {
    return 'Your budget is over-allocated by $amount.';
  }

  @override
  String planMonthOutgrown(String amount) {
    return 'Your budget now holds $amount a month.';
  }

  @override
  String get planMonthWrong => 'Type an amount, like 2,000,000.';

  @override
  String get planRateWrong => 'Type a rate, like 2 or 2.5.';

  @override
  String get planNotPayingExtraYet => 'Not paying extra yet';

  @override
  String planFundAssign(String amount, String category) {
    return 'Assign $amount to $category';
  }

  @override
  String get planInMonthQ => 'In a month of expenses?';

  @override
  String get planInMonthYesMeans =>
      'Savings counts it in the month your safety net covers.';

  @override
  String get planInMonthNoMeans =>
      'Left out, like a card\'s payment when what\'s bought on the card is in its own categories.';

  @override
  String get planNo => 'No';

  @override
  String get planYes => 'Yes';

  @override
  String get planNothingSet => 'nothing set';

  @override
  String get planAmountVaries =>
      'It’s okay if the amount varies. You can update the amount later.';

  @override
  String get planRollover => 'Rollover?';

  @override
  String get planImportanceQ => 'How important is it?';

  @override
  String get planMustHave => 'Must have';

  @override
  String get planImportant => 'Important';

  @override
  String get planCanWait => 'Can wait';

  @override
  String get planCanWaitMeans =>
      'When money is short, take from this one first.';

  @override
  String get planRolloverTip =>
      'Rollover keeps unspent money in the category. Say Groceries has ₮20,000 left when the month ends. Yes: Groceries keeps the ₮20,000. No: the ₮20,000 goes back to Left to assign.';

  @override
  String get planRolloverTipPay =>
      'Rollover keeps unspent money in the category. Say Groceries has ₮20,000 left when the pay period ends. Yes: Groceries keeps the ₮20,000. No: the ₮20,000 goes back to Left to assign.';

  @override
  String get planPaidFromNoneSpend =>
      'Choose an account and this spending comes out of its forecast a day at a time.';

  @override
  String planPaidFromSaveHint(String account) {
    return 'It sits in $account until a payment or a row spends it, so the forecast leaves it there.';
  }

  @override
  String get planStopAt => 'Most it holds';

  @override
  String get planNoLimit => 'no limit';

  @override
  String get planStopAtHint =>
      'When it holds this much, nothing more is set aside.';

  @override
  String get planAmount => 'Amount';

  @override
  String get planLabelDueDate => 'Due';

  @override
  String get planAmountPerMonth => 'Amount per month';

  @override
  String get planSetAsideOften => 'How often you set this money aside';

  @override
  String get planDueOften => 'How often this payment is due';

  @override
  String get planNeedOften => 'How often you need this money';

  @override
  String get planHowOften => 'How often';

  @override
  String get planOnce => 'Once';

  @override
  String planRepeatDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
      one: 'Every day',
    );
    return '$_temp0';
  }

  @override
  String planRepeatWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
      one: 'Every week',
    );
    return '$_temp0';
  }

  @override
  String get planEveryPayday => 'Every payday';

  @override
  String planEveryPaydayOf(String name) {
    return 'Every payday · $name';
  }

  @override
  String get planEveryPayPeriod => 'Every pay period';

  @override
  String planEveryPayPeriodOf(String name) {
    return 'Every pay period · $name';
  }

  @override
  String get planEveryCustom => 'Custom…';

  @override
  String get planCustomOn => 'Custom';

  @override
  String get planRepeatEvery => 'Repeat every';

  @override
  String get planOnWeekdays => 'On';

  @override
  String get planWeekdaysHint =>
      'Pick the days. With none picked, it’s the due date’s weekday.';

  @override
  String get planOnLabel => 'On';

  @override
  String get planDayOfMonth => 'Day of the month';

  @override
  String get planAWeekday => 'A weekday';

  @override
  String get planNthFirst => 'first';

  @override
  String get planNthSecond => 'second';

  @override
  String get planNthThird => 'third';

  @override
  String get planNthFourth => 'fourth';

  @override
  String get planNthLast => 'last';

  @override
  String get planWeekdayNames =>
      'Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday';

  @override
  String get planStarts => 'Starts';

  @override
  String get planStartsThisMonth => 'This month';

  @override
  String planBillsBeforeToday(
    int count,
    String first,
    String last,
    String total,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count payments, $first to $last, are before today, so they show as overdue: $total in all.',
      one:
          'The payment on $first is before today, so it shows as overdue: $total.',
    );
    return '$_temp0';
  }

  @override
  String planFirstBill(String date) {
    return 'First payment $date';
  }

  @override
  String get planEnds => 'Ends';

  @override
  String get planEndsNever => 'Never';

  @override
  String get planEndsOn => 'On a date';

  @override
  String get planEndsAfter => 'After';

  @override
  String get planEndsTimes => 'times';

  @override
  String planEndsBeforeFirst(String end, String first) {
    return 'This ends on $end, before the first payment on $first, so no payments will be scheduled.';
  }

  @override
  String planEndsBeforeNext(String end, String first) {
    return 'This ends on $end, before the next payment on $first, so no more payments will be scheduled.';
  }

  @override
  String planNoPayments(String amount, String end, String first) {
    return '$amount · ends $end, before its first payment on $first, so it has no payments';
  }

  @override
  String planEnded(String amount, String date) {
    return '$amount · ended $date';
  }

  @override
  String get planTwiceAMonth => 'Twice a month';

  @override
  String get planFirstDay => 'First due day';

  @override
  String get planSecondDay => 'Second due day';

  @override
  String get planOnDates => 'On these dates…';

  @override
  String get planUnitDays => 'days';

  @override
  String get planUnitWeeks => 'weeks';

  @override
  String get planUnitMonths => 'months';

  @override
  String get planUnitYears => 'years';

  @override
  String get planDatesLabel => 'Dates';

  @override
  String planDatesAYear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dates a year',
      one: '1 date a year',
      zero: 'On these dates',
    );
    return '$_temp0';
  }

  @override
  String get planDaysAfterPay => 'days after payday';

  @override
  String get planOnPayday => 'on payday';

  @override
  String get planWeekendKeep => 'On the day';

  @override
  String get planWeekendBefore => 'Before a weekend';

  @override
  String get planWeekendAfter => 'After a weekend';

  @override
  String planPaidFromHint(String account, String date) {
    return 'The payment shows in $account’s forecast on $date. When it’s paid, you confirm it there.';
  }

  @override
  String planPaidFromHintNone(String account) {
    return 'Enter the date and the payment shows in $account’s forecast.';
  }

  @override
  String get planRowWillRead => 'The row will read';

  @override
  String get planPaidFromChoose => 'Choose an account';

  @override
  String get planPaidFromWanted =>
      'Choose the account it’s paid from. Any account in its currency can still pay it.';

  @override
  String planPaidFromSpendHint(String account) {
    return 'What’s left of it comes out of $account’s forecast a day at a time.';
  }

  @override
  String planSpendingFromBudget(String amount) {
    return '$amount of spending from the budget';
  }

  @override
  String planPaidFromGone(String account) {
    return 'Paid from $account, which is archived: pick another to see it in a forecast';
  }

  @override
  String planTakeOut(String amount, String date) {
    return 'You’ll need to take out about $amount by $date';
  }

  @override
  String get planAccountPaidFrom => 'Account paid from:';

  @override
  String get planLabelPaidFrom => 'Paid from';

  @override
  String planUpTo(String amount) {
    return 'up to $amount';
  }

  @override
  String planSetAsideAmount(String amount) {
    return '$amount set aside';
  }

  @override
  String planEditedUndo(String category) {
    return 'Changes to $category';
  }

  @override
  String get setupCurrencySearch => 'Search currencies';

  @override
  String get setupCurrencyNoMatch => 'No currency by that name';

  @override
  String get ledgerIncome => 'Income';

  @override
  String payStopped(String name) {
    return '$name (stopped, past paydays kept)';
  }

  @override
  String planIncomeUncategorized(String amount) {
    return '$amount more came in and is still in Not categorized: file it under Income to count it here.';
  }

  @override
  String planIncomeLine(String amounts) {
    return 'Income: $amounts';
  }

  @override
  String rowsNewCategoryRefundNote(String category) {
    return 'Money in counts as a refund to $category. If it’s income, pick Income.';
  }

  @override
  String ledgerPayReplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'replaced $count incomes you scheduled by hand',
      one: 'replaced the income you scheduled by hand',
    );
    return '$_temp0';
  }

  @override
  String ledgerPayCountedOnce(String date) {
    return 'counted once, as your $date income';
  }

  @override
  String ledgerPayAlreadyExpected(String amount, String date) {
    return '$amount is already expected $date';
  }

  @override
  String get ledgerPayItsExtra => 'It’s extra';

  @override
  String get ledgerPayItsTheSame => 'It’s the same income';

  @override
  String ledgerPayCountedAs(String date) {
    return 'Counted once, as your $date income';
  }

  @override
  String ledgerPayCountedBesides(String date) {
    return 'Counted on top of your $date income';
  }

  @override
  String get setupYourAccounts => 'Your accounts';

  @override
  String get setupAddTracked => 'Add the accounts you want to track.';

  @override
  String get setupNeverConnects =>
      'BetterBudget never connects to your bank. You type in what your bank app shows.';

  @override
  String get setupBalancesAsOf => 'Balances as of';

  @override
  String get setupDateChanged => 'Balances date changed';

  @override
  String get setupOwedTodayHint =>
      'A charge from today that the bank hasn’t shown yet isn’t in this figure.';

  @override
  String get setupEverydayQ => 'How do you pay for everyday things?';

  @override
  String get setupEverydayBank => 'From the bank (card, QR or transfer)';

  @override
  String get setupEverydayBoth => 'Both';

  @override
  String get setupNoCashWarning =>
      'You have no Cash account. Money you take out of an ATM will read as spent the day you take it out, and the cash in your wallet won’t be counted.';

  @override
  String get setupAddCashAccount => 'Add a Cash account';

  @override
  String get setupOpenLedger => 'Finish setup';

  @override
  String setupRemoveAccount(String name) {
    return 'Remove $name';
  }

  @override
  String get setupEverydayCash => 'Cash';

  @override
  String setupStartCashHint(String zero) {
    return 'Count what’s in your wallet now · empty starts at $zero';
  }

  @override
  String get setupFinished => 'Setup finished';

  @override
  String get setupStepAccounts => 'Accounts';

  @override
  String get setupStepPay => 'Income';

  @override
  String get setupContinue => 'Continue';

  @override
  String get setupBack => 'Back';

  @override
  String get setupAmountDeposited =>
      'Type what is actually deposited into the account, after tax.';

  @override
  String get payTipName =>
      'What you’ll call this income, like “Jenny’s job” or “Child support”. It’s the name shown on Budget and in the forecast.';

  @override
  String get payTipPaidInto =>
      'The account this money arrives in. Pick the one your bank credits. Money you receive in cash is its own income, paid into your cash account.';

  @override
  String get payTipFrom =>
      'Who pays you. The app uses it to find your earlier paychecks from them and show them under the amount.';

  @override
  String get payTipAmountIs =>
      'Choose “About the same each time” if each payday brings about the same amount. Choose “It varies” if it changes, like hourly work, cash jobs or sales.';

  @override
  String get payTipAmountSame =>
      'Type what arrives in the account after tax, in that account’s currency. If the bank converts it, type the converted amount it credits.';

  @override
  String get payTipAmountVaries =>
      'Type the least you can count on arriving in the account, after tax, in that account’s currency. The forecast treats it as certain, and finding more on payday is better than finding less. Leave out extras: a bonus on a fixed date can be its own regular income.';

  @override
  String get payTipHowOften =>
      'How often this money arrives. Use “Twice a month” for pay on two set days, like an advance and the rest.';

  @override
  String get payTipHowOftenOrNone =>
      'How often this money arrives. Use “Twice a month” for pay on two set days, like an advance and the rest. Choose “No set day” if it comes on no regular date.';

  @override
  String get payTipFirstPayday =>
      'A payday you know, ideally the next one. The forecast counts every payday from this one.';

  @override
  String get payTipEnds =>
      'Leave this on Never unless the income stops, like a contract ending.';

  @override
  String get payTipWeekend =>
      'When a payday falls on a weekend, this says whether the forecast moves it to before the weekend, after it, or leaves it on that day.';

  @override
  String get payTipNoSetDay =>
      'Choose this if the money comes on no regular date. The forecast won’t expect it. When it arrives, mark it as Income.';

  @override
  String get planWeekdaysHintPay =>
      'Pick the days. With none picked, it’s the first payday’s weekday.';

  @override
  String get setupCardForecast => 'Forecast';

  @override
  String get setupCardBudget => 'Budget';

  @override
  String setupCardForecastLine(String amount, String date) {
    return 'Shows $amount coming in on $date, and on every payday after.';
  }

  @override
  String setupCardForecastLineMin(String amount, String date) {
    return 'Shows at least $amount coming in on $date, and on every payday after.';
  }

  @override
  String setupCardBudgetLine(String amount) {
    return 'Counts $amount a month as your income.';
  }

  @override
  String setupCardBudgetLineMin(String amount) {
    return 'Counts at least $amount a month as your income.';
  }

  @override
  String get setupPayNeedsAccount =>
      'Income goes into a bank account or Cash. Add one on Accounts to set up your regular income.';

  @override
  String setupCardForecastSplit(String amounts, String date) {
    return 'Shows $amounts, starting $date.';
  }

  @override
  String setupCardBudgetEachPayday(String amount) {
    return 'Counts $amount for each payday that falls in the month.';
  }

  @override
  String setupCardBudgetEachPaydayMin(String amount) {
    return 'Counts at least $amount for each payday that falls in the month.';
  }

  @override
  String get setupNoRegularPayLine => 'No regular income';

  @override
  String setupCardForecastEnds(String amount, String date) {
    return 'Shows $amount coming in on $date, and on each payday until it ends.';
  }

  @override
  String setupCardForecastEndsMin(String amount, String date) {
    return 'Shows at least $amount coming in on $date, and on each payday until it ends.';
  }

  @override
  String phoneBehindSince(String date) {
    return 'This phone hasn’t been able to bring in changes from your other phones and computers since $date. Its amounts may leave some out.';
  }

  @override
  String phoneFromMacToday(String time) {
    return 'From your computer today $time';
  }

  @override
  String phoneFromMacOn(String date, String time) {
    return 'From your computer $date $time';
  }

  @override
  String phoneWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries aren’t on your computer yet',
      one: '1 entry isn’t on your computer yet',
    );
    return '$_temp0';
  }

  @override
  String get phoneCouldntChange => 'That entry couldn’t be changed. Try again.';

  @override
  String get phoneWaitingTitle => 'Not on your computer yet';

  @override
  String phoneOwed(String amount) {
    return 'Owed $amount';
  }

  @override
  String phoneLeftNow(String left) {
    return '$left left now';
  }

  @override
  String phoneLeftAfter(String left, String after) {
    return '$left left now · $after after this';
  }

  @override
  String get phoneEnterAmount => 'Enter an amount';

  @override
  String get phoneEnterPayee => 'Enter a payee';

  @override
  String get phoneDeleteDigit => 'Delete the last digit';

  @override
  String get phonePadPlus => 'Plus';

  @override
  String get phonePadMinus => 'Minus';

  @override
  String get phonePadTimes => 'Times';

  @override
  String get phonePadDivide => 'Divided by';

  @override
  String get phonePadByZero => 'A number can’t be divided by 0.';

  @override
  String get phonePadTooBig => 'This sum is too big to be an amount.';

  @override
  String get phonePadBelowZero => 'This sum comes to less than zero.';

  @override
  String get ledgerFolderLabel => 'Stored in';

  @override
  String get ledgerFolderChoose => 'Move my ledger to a folder…';

  @override
  String get ledgerFolderPickButton => 'Move It Here';

  @override
  String get ledgerFolderNote =>
      'Move it to a folder that Google Drive, OneDrive, Box or Dropbox keeps on this computer, and your ledger is stored there, encrypted, and saved again after each change.';

  @override
  String ledgerFolderCopied(String folder, String when) {
    return '$folder · $when';
  }

  @override
  String ledgerFolderFailing(String folder, String when) {
    return '$folder · couldn’t copy · the last one is from $when';
  }

  @override
  String ledgerFolderFailingNone(String folder) {
    return '$folder · couldn’t copy';
  }

  @override
  String get ledgerFolderChange => 'Move to another folder…';

  @override
  String get ledgerFolderStop => 'Move it back to this computer';

  @override
  String ledgerFolderKept(String folder) {
    return 'Your ledger was moved to $folder';
  }

  @override
  String ledgerFolderStopped(String folder) {
    return 'Your ledger is back on this computer · the file in $folder stays there';
  }

  @override
  String get ledgerFolderCouldnt => 'Couldn’t move it to that folder';

  @override
  String get ledgerFolderHere => 'This computer';

  @override
  String get phoneKeyTitle => 'Enter your recovery key';

  @override
  String get phoneKeyBody =>
      'The 25 characters you were shown when your ledger was set up on your computer. This phone needs them once, to read your ledger.';

  @override
  String get phoneFolderTitle => 'Where is your ledger?';

  @override
  String get phoneFolderBody =>
      'Choose the folder your ledger was moved to on your computer. In Settings there, the line “Stored in” names it.';

  @override
  String get phoneFolderChoose => 'Choose the folder';

  @override
  String get phoneNoLedger => 'There is no ledger in that folder';

  @override
  String phoneNoLedgerBody(String file) {
    return 'The folder should hold a file named $file. It can take a minute to arrive after your computer saves it.';
  }

  @override
  String get phoneKeyDoesntOpen =>
      'That recovery key doesn’t open the ledger in this folder';

  @override
  String get phoneEnterKeyAgain => 'Enter the key again';

  @override
  String get phoneCantRead => 'The ledger in this folder couldn’t be read';

  @override
  String get phoneCantReadBody =>
      'It may have been saved by a newer BetterBudget than the one on this phone.';

  @override
  String get phoneTryAgain => 'Try again';

  @override
  String get phoneChooseAnother => 'Choose another folder';

  @override
  String get ledgerFolderAlert => 'Your ledger couldn’t be saved to its folder';

  @override
  String phoneDue(String date) {
    return 'Due $date';
  }

  @override
  String phoneOverNow(String over) {
    return 'Overspent by $over';
  }

  @override
  String phoneOverAfter(String left, String over) {
    return '$left left now · overspent by $over after this';
  }

  @override
  String phoneOverBoth(String over, String after) {
    return 'Overspent by $over · by $after after this';
  }

  @override
  String get phoneChooseAccount => 'Choose an account';

  @override
  String get phoneMoveToAccount => 'Move to an account';

  @override
  String phoneTransferTo(String account) {
    return '→ $account';
  }

  @override
  String get phoneFrom => 'From';

  @override
  String phoneTransferAfter(String account, String amount) {
    return '$account · $amount after this';
  }

  @override
  String phoneTransferOwedAfter(String account, String amount) {
    return '$account · $amount owed after this';
  }

  @override
  String phoneSavedTransfer(String from, String to, String amount) {
    return 'Saved · $from → $to $amount';
  }

  @override
  String phoneTransferNow(String account, String amount) {
    return '$account · $amount now';
  }

  @override
  String phoneTransferOwedNow(String account, String amount) {
    return '$account · $amount owed now';
  }

  @override
  String phoneTransferTitle(String from, String to) {
    return '$from → $to';
  }

  @override
  String get phoneBills => 'Recurring payments';

  @override
  String get phoneNewCategory => '+ New category';

  @override
  String get phoneNewCategoryTitle => 'New category';

  @override
  String get phoneChooseCategory => 'Choose a category';

  @override
  String get phoneNothingAssigned => 'Nothing assigned yet';

  @override
  String phoneSaved(String payee, String amount) {
    return 'Saved · $payee $amount';
  }

  @override
  String phoneWaitingCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new categories aren’t on your computer yet',
      one: '1 new category isn’t on your computer yet',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingBoth(int entries, int categories) {
    String _temp0 = intl.Intl.pluralLogic(
      entries,
      locale: localeName,
      other: '$entries entries',
      one: '1 entry',
    );
    String _temp1 = intl.Intl.pluralLogic(
      categories,
      locale: localeName,
      other: '$categories new categories',
      one: '1 new category',
    );
    return '$_temp0 and $_temp1 aren’t on your computer yet';
  }

  @override
  String phoneDeleteCategory(int count, String name, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $name and the $count entries in it ($amount)?',
      one: 'Delete $name and the 1 entry in it ($amount)?',
    );
    return '$_temp0';
  }

  @override
  String get phoneClear => 'Clear';

  @override
  String phoneSavedLeft(String category, String left) {
    return '$category · $left left';
  }

  @override
  String phoneSavedOver(String category, String over) {
    return '$category · overspent by $over';
  }

  @override
  String phoneSavedNothingAssigned(String category) {
    return '$category · nothing assigned yet';
  }

  @override
  String ledgerFromPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions from your phone',
      one: '1 transaction from your phone',
    );
    return '$_temp0';
  }

  @override
  String ledgerCategoryFromPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new categories from your phone',
      one: '1 new category from your phone',
    );
    return '$_temp0';
  }

  @override
  String ledgerEditCategory(String name) {
    return 'Edit $name';
  }

  @override
  String phoneOverThenLeft(String over, String after) {
    return 'Overspent by $over · $after left after this';
  }

  @override
  String ledgerFolderOpenedFrom(String computer) {
    return 'Opened the ledger saved on $computer';
  }

  @override
  String get ledgerFolderOpened =>
      'Opened the ledger saved on another computer';

  @override
  String ledgerCombinedFrom(int count, String computer) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions from $computer',
      one: '1 transaction from $computer',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedMoreFrom(int count, String computer) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions and other changes from $computer',
      one: '1 transaction and other changes from $computer',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedOtherFrom(String computer) {
    return 'Changes from $computer';
  }

  @override
  String ledgerCombined(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions from another computer',
      one: '1 transaction from another computer',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions and other changes from another computer',
      one: '1 transaction and other changes from another computer',
    );
    return '$_temp0';
  }

  @override
  String get ledgerCombinedOther => 'Changes from another computer';

  @override
  String ledgerOthersErased(String computer) {
    return '$computer erased everything';
  }

  @override
  String get ledgerOthersErasedUnnamed => 'Another computer erased everything';

  @override
  String ledgerOthersRestored(String computer, String date) {
    return '$computer restored the copy from $date';
  }

  @override
  String ledgerOthersRestoredUnnamed(String date) {
    return 'Another computer restored the copy from $date';
  }

  @override
  String ledgerOthersUndidErase(String computer) {
    return '$computer undid Erase everything';
  }

  @override
  String get ledgerOthersUndidEraseUnnamed =>
      'Another computer undid Erase everything';

  @override
  String ledgerOthersUndidRestore(String computer, String date) {
    return '$computer undid restoring the copy from $date';
  }

  @override
  String ledgerOthersUndidRestoreUnnamed(String date) {
    return 'Another computer undid restoring the copy from $date';
  }

  @override
  String get ledgerOthersBeforeKept =>
      'This computer’s ledger from before is saved in Backups';

  @override
  String ledgerStayed(String account) {
    return '$account stays, holding only what was added to it here before this came in.';
  }

  @override
  String ledgerStayedMany(int count) {
    return '$count accounts and categories stay, holding only what was added to them here before this came in.';
  }

  @override
  String ledgerCameBack(String account, String computer) {
    return '$account is back: $computer added to it, though it had been deleted here.';
  }

  @override
  String ledgerCameBackUnnamed(String account) {
    return '$account is back: another computer added to it, though it had been deleted here.';
  }

  @override
  String ledgerCameBackMany(int count, String computer) {
    return '$count accounts and categories are back: $computer added to them, though they had been deleted here.';
  }

  @override
  String ledgerCameBackManyUnnamed(int count) {
    return '$count accounts and categories are back: another computer added to them, though they had been deleted here.';
  }

  @override
  String ledgerCombinedAlike(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count look the same as ones already here',
      one: '1 looks the same as one already here',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedOverAssigned(String amount) {
    return '$amount is assigned too much now';
  }

  @override
  String ledgerCombinedOverSpent(String amount) {
    return 'The budget is $amount over now';
  }

  @override
  String ledgerCombinedOverLoose(String amount) {
    return 'The budget is $amount over now, from money spent with no category';
  }

  @override
  String ledgerCombinedOverMixed(String amount) {
    return 'The budget is over-allocated by $amount now';
  }

  @override
  String ledgerFolderCouldntOpen(String folder) {
    return 'Couldn’t open the ledger in $folder · nothing was changed';
  }

  @override
  String ledgerFolderArriving(String folder) {
    return '$folder · the ledger there can’t be read yet';
  }

  @override
  String ledgerFolderNewerAppLine(String folder) {
    return '$folder · saved by a newer version of BetterBudget · update BetterBudget on this computer';
  }

  @override
  String ledgerFolderApart(String folder) {
    return '$folder · changed on another computer too · this computer’s changes aren’t in the folder';
  }

  @override
  String get ledgerFolderChooseWhich => 'Choose which to keep…';

  @override
  String get ledgerFolderApartAlert =>
      'Your ledger was changed on two computers';

  @override
  String get ledgerTwoTitle => 'Your ledger was changed on two computers';

  @override
  String get ledgerTwoTitleFolder => 'This folder already has a ledger';

  @override
  String ledgerTwoBody(String folder) {
    return 'The ledger in $folder has changes that aren’t on this computer, and this computer has changes that aren’t in the folder. BetterBudget can’t put these two together, so choose which one to keep. The other is saved first, and Restore from… in Settings brings it back. Until you choose, this computer’s changes and your phone’s entries stay out of the folder.';
  }

  @override
  String get ledgerTwoInFolder => 'In the folder';

  @override
  String get ledgerTwoHere => 'On this computer';

  @override
  String ledgerTwoSavedOn(String computer, String when) {
    return 'Saved on $computer · $when';
  }

  @override
  String ledgerTwoSavedWhen(String when) {
    return 'Saved on another computer · $when';
  }

  @override
  String get ledgerTwoNotNow => 'Not now';

  @override
  String get ledgerTwoUseMine => 'Keep this computer’s ledger';

  @override
  String get ledgerTwoUseFolder => 'Keep the folder’s ledger';

  @override
  String ledgerFolderKeptMine(String folder) {
    return 'This computer’s ledger is now in $folder · the one that was there is saved in Backups';
  }

  @override
  String get ledgerFolderUnreadableTitle =>
      'The ledger in this folder can’t be opened';

  @override
  String ledgerFolderUnreadableBody(String folder) {
    return '$folder holds a ledger that this computer can’t open. It may be another ledger, or one that is still arriving.';
  }

  @override
  String get ledgerFolderUnreadableKept =>
      'If you replace it, it is saved on this computer first, and Restore from… opens it with its own recovery key.';

  @override
  String get ledgerFolderReplace => 'Replace it';

  @override
  String get ledgerFolderNewerApp =>
      'The ledger in that folder was saved by a newer version of BetterBudget · update BetterBudget on this computer first';

  @override
  String ledgerRestoreKeepOnFolder(String folder) {
    return 'Share the ledger in $folder';
  }

  @override
  String ledgerRestoreKeepOnFolderNote(String folder) {
    return 'What you change here goes to $folder, and what is changed on another computer comes here.';
  }

  @override
  String get ledgerUseThisFolder => 'Use This Folder';

  @override
  String ledgerRestoredOnFolder(String folder) {
    return 'This computer is now on the ledger in $folder';
  }

  @override
  String ledgerRestoredNotOnFolder(String folder) {
    return 'Your ledger is here, but this computer isn’t on $folder · in Settings, use Move my ledger to a folder…';
  }

  @override
  String ledgerRestoreNotKeptNote(String folder) {
    return 'This computer gets its own copy. What you change here won’t reach $folder.';
  }

  @override
  String get ledgerRestoreMacAsks =>
      'Your Mac asks for the folder next: press Use This Folder.';

  @override
  String get ledgerBringLedgerTitle => 'Bring this ledger here?';

  @override
  String get ledgerLastChanged => 'Last changed';

  @override
  String get ledgerBringLedgerNote =>
      'Everything here is replaced by this ledger. What you have now is saved first, and Undo brings it back.';

  @override
  String get startWhereTitle => 'Where is your ledger?';

  @override
  String get startWhereFolder => 'In a folder, such as Google Drive';

  @override
  String get startWhereFolderNote =>
      'This computer shares the ledger that is there.';

  @override
  String get startWhereBackup => 'In a backup';

  @override
  String get startWhereBackupNote =>
      'A copy you saved with Back up to… in Settings.';

  @override
  String ledgerFolderWrongKey(String folder) {
    return 'Your recovery key doesn’t open the ledger in $folder';
  }

  @override
  String ledgerFolderNoLedger(String folder) {
    return 'There’s no ledger in $folder · choose the folder that holds Ledger.betterbudget. If it is still copying to this computer, try again in a minute.';
  }

  @override
  String get startHowTitle => 'How do you want to start?';

  @override
  String get startFresh => 'Start fresh';

  @override
  String get startFreshNote => 'My household is new to BetterBudget.';

  @override
  String get startRestore => 'Restore from backup';

  @override
  String get startRestoreNote =>
      'I have a backup file, saved with Back up to… in Settings. This computer gets its own copy.';

  @override
  String get startOpen => 'Open ledger';

  @override
  String get startOpenNote =>
      'My household already uses BetterBudget on another computer, and the ledger is in a folder, such as Google Drive. This computer shares it.';

  @override
  String get startKeyLabel => 'Recovery key';

  @override
  String get startChooseFolder => 'Choose the folder…';

  @override
  String get startChooseBackup => 'Choose the backup…';

  @override
  String get startKeyHint =>
      'It was shown when BetterBudget was first set up, and is in “BetterBudget recovery key.txt” if it was saved.';

  @override
  String startKeyWrongFolder(String folder) {
    return 'That key doesn’t open the ledger in $folder. If the folder is still copying to this computer, try again in a minute.';
  }

  @override
  String get ledgerSectionPayees => 'Payees';

  @override
  String get payeesColumnPayee => 'Payee';

  @override
  String get payeesColumnAccounts => 'Accounts';

  @override
  String get payeesDelete => 'Delete';

  @override
  String payeesDeletedMessage(String category) {
    return 'Deleted · $category no longer remembered for next time';
  }

  @override
  String get payeesAdd => 'Add a payee';

  @override
  String payeesStartsWith(String name) {
    return 'starts with «$name»';
  }

  @override
  String payeesHasAnywhere(String name) {
    return 'contains «$name»';
  }

  @override
  String payeesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count still in Not categorized',
      one: '1 still in Not categorized',
    );
    return '$_temp0';
  }

  @override
  String payeesElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count in another category',
      one: '1 in another category',
    );
    return '$_temp0';
  }

  @override
  String payeesShowElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show the $count in another category',
      one: 'Show the 1 in another category',
    );
    return '$_temp0';
  }

  @override
  String get payeesNeedsName => 'Type a name';

  @override
  String get payeesNeedsWords => 'Type how the bank writes it';

  @override
  String get payeesNeedsCategory => 'Pick a category';

  @override
  String get payeesNeedsAccount => 'Pick an account';

  @override
  String get payeesEmpty =>
      'Nothing remembered yet. When you pick a row\'s category in the Ledger, tick “Remember this category for this payee” under it, or add a payee here.';

  @override
  String get payeesColumnFiled => 'Category';

  @override
  String get payeesDeleted => 'Deleted';

  @override
  String payeesFiled(int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows filed under $category',
      one: '1 row filed under $category',
    );
    return '$_temp0';
  }

  @override
  String payeesTransferRemembered(String account) {
    return 'Transfers with $account remembered for next time';
  }

  @override
  String get countButton => 'Count the cash…';

  @override
  String get countTitle => 'Count the cash';

  @override
  String get countDate => 'Counted on';

  @override
  String get countInWallet => 'Cash counted';

  @override
  String get countTheDifference => 'The difference';

  @override
  String get countMatches => 'Matches the rows';

  @override
  String get countSave => 'Save the count';

  @override
  String get countNeedsAmount => 'Type how much cash you counted';

  @override
  String get countRowPayee => 'Cash count';

  @override
  String countRowsSay(String held, String counted) {
    return 'The rows say $held. You counted $counted.';
  }

  @override
  String countRowsSayOnly(String held) {
    return 'The rows say $held.';
  }

  @override
  String countLess(String amount) {
    return '$amount less than the rows';
  }

  @override
  String countMore(String amount) {
    return '$amount more than the rows';
  }

  @override
  String countSaveWith(String amount, String category) {
    return 'Put $amount in $category and save the count';
  }

  @override
  String countHeaderCounted(String date) {
    return 'Counted on $date';
  }

  @override
  String countRowCounted(String amount) {
    return 'counted $amount';
  }

  @override
  String countSaved(String account, String amount, String category) {
    return '$account counted · $amount to $category';
  }

  @override
  String countSavedMatch(String account) {
    return '$account counted · it matches the rows';
  }

  @override
  String countBecomesOpening(String amount) {
    return '$amount more than the rows: with no opening balance yet, this becomes it';
  }

  @override
  String countSaveOpening(String amount) {
    return 'Make $amount the opening balance and save the count';
  }

  @override
  String countSavedOpening(String account, String amount) {
    return '$account counted · $amount is its opening balance';
  }

  @override
  String get phoneCountRechecked =>
      'Your computer works the difference out again from its own rows when it takes the count in.';

  @override
  String get phoneCountCantGoIn =>
      'This account isn’t a cash account on your computer now, so this count can’t go in.';

  @override
  String phoneCountedTitle(String account) {
    return '$account counted';
  }

  @override
  String ledgerKeptBankRow(String account) {
    return '$account’s row from its bank file stays there, in Not categorized';
  }

  @override
  String ledgerJoinedSide(String account) {
    return 'It’s the other side of the row $account already had';
  }

  @override
  String importJoined(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count are the other side of rows $account already had',
      one: '1 is the other side of a row $account already had',
    );
    return '$_temp0';
  }

  @override
  String importTransferDoubt(
    String account,
    String amount,
    String date,
    String category,
  ) {
    return '$account already has $amount on $date under $category: it may be the same money';
  }

  @override
  String importTransferDoubts(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows in $account may be the same money as transfers',
      one: '1 row in $account may be the same money as a transfer',
    );
    return '$_temp0';
  }

  @override
  String payeesFiledTransfer(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows are now transfers with $account',
      one: '1 row is now a transfer with $account',
    );
    return '$_temp0';
  }

  @override
  String payeesDeletedTransfer(String account) {
    return 'Deleted · transfers with $account no longer remembered for next time';
  }

  @override
  String payeesFileWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'File the $count still in Not categorized',
      one: 'File the 1 still in Not categorized',
    );
    return '$_temp0';
  }

  @override
  String payeesAlreadyListed(String payee, String category) {
    return '«$payee» is already in the list, with $category';
  }

  @override
  String payeesAlreadyIn(int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count already in $category',
      one: '1 already in $category',
    );
    return '$_temp0';
  }

  @override
  String payeesCategoryArchived(String category) {
    return '$category (archived: rows wait in Not categorized)';
  }

  @override
  String get payeesNoAccount => 'No account';

  @override
  String payeesWaitingStay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more in Not categorized stay there',
      one: '1 more in Not categorized stays there',
    );
    return '$_temp0';
  }

  @override
  String get payeesWhatLinesDo =>
      'A payee here fills its category when a row is typed with it, and files rows of it brought in from a bank file. Rows already in the ledger stay where they are.';

  @override
  String get payeesCategoryGone => 'A deleted category';

  @override
  String get payeesNameLabel => 'Name';

  @override
  String get payeesNameHint => 'Give it a name';

  @override
  String get payeesSpellingsLabel => 'How it\'s written';

  @override
  String get payeesSpellingFirstHint => 'What the bank writes, or a word in it';

  @override
  String get payeesSpellingHint => 'Or how you type it';

  @override
  String get payeesHowContains => 'contains';

  @override
  String get payeesHowStarts => 'starts with';

  @override
  String get payeesHowExactly => 'is exactly';

  @override
  String get payeesHowContainsSays => 'anywhere in the payee or memo';

  @override
  String get payeesHowStartsSays => 'the payee begins with it, not the memo';

  @override
  String get payeesHowExactlySays => 'the payee is this, nothing more';

  @override
  String payeesSpellingWays(int count, String ways) {
    return 'Its rows are written $count ways: $ways';
  }

  @override
  String payeesSpellingWaysMore(int count, String ways, int more) {
    return 'Its rows are written $count ways: $ways and $more more';
  }

  @override
  String payeesSpellingFurther(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No row is written this way, but $count have «$words» further in. Contains would take them.',
      one:
          'No row is written this way, but 1 has «$words» further in. Contains would take it.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingFurtherMore(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more have «$words» further in. Contains would take them.',
      one: '1 more has «$words» further in. Contains would take it.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingStartsAll(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'No row is just «$words», but $count start with it. Starts with would take them.',
      one:
          'No row is just «$words», but 1 starts with it. Starts with would take it.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingStartsMore(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more start with «$words». Starts with would take them.',
      one: '1 more starts with «$words». Starts with would take it.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows',
      one: '1 row',
      zero: 'no row yet',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingTaken(String category) {
    return 'already in the list, with $category';
  }

  @override
  String get payeesRemoveSpelling => 'Remove this spelling';

  @override
  String get payeesNextFromBank => 'The next one from the bank';

  @override
  String get payeesAsBankSends => 'As the bank sends it';

  @override
  String get payeesAsLedgerShows => 'As your ledger shows it';

  @override
  String payeesFitsTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows so far are written this way',
      one: '1 row so far is written this way',
      zero: 'No row is written this way yet',
    );
    return '$_temp0';
  }

  @override
  String payeesIsExactly(String name) {
    return 'is exactly «$name»';
  }

  @override
  String payeesShowName(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show «$name» on the $count rows already in',
      one: 'Show «$name» on the 1 row already in',
    );
    return '$_temp0';
  }

  @override
  String payeesNameShown(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows now show «$name»',
      one: '1 row now shows «$name»',
    );
    return '$_temp0';
  }

  @override
  String get ledgerRowsThisComputer => 'This computer';

  @override
  String get ledgerRowsOtherComputer => 'The other computer';

  @override
  String get ledgerRowsOtherComputerInSentence => 'the other computer';

  @override
  String get ledgerRowsKeepHere => 'Keep this computer’s';

  @override
  String ledgerRowsKeepTheirs(String computer) {
    return 'Keep $computer’s';
  }

  @override
  String ledgerRowsKeepDeletedTheirs(String computer) {
    return 'Keep it deleted ($computer’s)';
  }

  @override
  String get ledgerRowsKeepNeither => 'Neither: as it was';

  @override
  String ledgerRowsAssigned(String category, String date) {
    return '$category · Assigned, period starting $date';
  }

  @override
  String get ledgerRowsDeleted => 'Deleted';

  @override
  String get ledgerRowsNoPayee => 'No payee';

  @override
  String ledgerRowsAsItWas(String what) {
    return 'As it was: $what';
  }

  @override
  String get ledgerBothDeleteAnyway => 'Delete it anyway';

  @override
  String ledgerRowsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things were changed on both computers',
      one: 'One thing was changed on both computers',
    );
    return '$_temp0';
  }

  @override
  String get ledgerRowsBody =>
      'Choose which to keep for each. Everything else comes in with your choices. The one you don’t keep is saved in Backups. Until you choose, this computer’s changes and your phone’s entries stay out of the folder.';

  @override
  String get ledgerRowsSave => 'Save my choices';

  @override
  String ledgerCombinedPayeeFrom(String payee, String computer) {
    return '$payee from $computer';
  }

  @override
  String ledgerCombinedPayeeMoreFrom(String payee, int count, String computer) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$payee and $count changes from $computer',
      one: '$payee and 1 change from $computer',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedPayee(String payee) {
    return '$payee from the other computer';
  }

  @override
  String ledgerCombinedPayeeMore(String payee, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$payee and $count changes from the other computer',
      one: '$payee and 1 change from the other computer',
    );
    return '$_temp0';
  }

  @override
  String get rowsColumnSource => 'Source';

  @override
  String sourceTypedOn(String computer) {
    return 'Entered on $computer';
  }

  @override
  String get sourceTyped => 'Entered';

  @override
  String sourceImportedOn(String computer) {
    return 'Imported on $computer';
  }

  @override
  String get sourceImported => 'Imported';

  @override
  String sourcePhone(String phone) {
    return 'From $phone';
  }

  @override
  String get sourceYourPhone => 'From your phone';

  @override
  String sourcePhoneId(String id) {
    return 'From phone $id';
  }

  @override
  String get sourceScheduled => 'Scheduled';

  @override
  String get settingsRegisterTitle => 'Register';

  @override
  String get settingsSourceColumn => 'Show where each transaction came from';

  @override
  String get settingsPhonesTitle => 'Your phones';

  @override
  String settingsPhoneName(String id) {
    return 'Name for phone $id';
  }

  @override
  String get settingsPhoneNameHint => 'For example, Pixel';

  @override
  String get sourceTypedHere => 'Entered locally';

  @override
  String get sourceImportedHere => 'Imported locally';

  @override
  String get sourceTypedElsewhere => 'Entered on another computer';

  @override
  String get sourceImportedElsewhere => 'Imported on another computer';

  @override
  String get settingsComputersTitle => 'Your computers';

  @override
  String get settingsComputerThis => 'Name for this computer';

  @override
  String settingsComputerName(String id) {
    return 'Name for computer $id';
  }

  @override
  String rowsPaidOnAsk(String date, String payee, String amount) {
    return 'Paid on $date? $payee, $amount';
  }

  @override
  String rowsPaidOnAskFrom(
    String date,
    String payee,
    String amount,
    String account,
  ) {
    return 'Paid on $date? $payee, $amount, from $account';
  }

  @override
  String get rowsPaidYes => 'Yes';

  @override
  String get rowsPaidNo => 'No';

  @override
  String get rowsBetweenBudgetsIncome => 'Income';

  @override
  String get rowsBetweenBudgetsNotCategorized => 'Not categorized';

  @override
  String get rowsExchangeNoCategory => 'Not from a category';

  @override
  String get ledgerExchangedNoCategory => 'Counted as Exchanged';

  @override
  String get rowsNotThisBill => 'Not this payment';

  @override
  String rowsNotThePayment(String name) {
    return 'Not the $name payment';
  }

  @override
  String get rowsNoBillThisTime => 'No payment this time';

  @override
  String billAskTitle(String name) {
    return 'Was this the $name payment?';
  }

  @override
  String billAskPaidFrom(
    String payee,
    String amount,
    String account,
    String date,
  ) {
    return 'You paid $payee $amount from $account on $date.';
  }

  @override
  String billAskPaid(String payee, String amount, String date) {
    return 'You paid $payee $amount on $date.';
  }

  @override
  String billAskBill(String amount, String date) {
    return 'The payment is $amount, due $date.';
  }

  @override
  String billAskMore(String more, String category) {
    return 'That\'s $more more than the payment. All of it comes out of $category.';
  }

  @override
  String get billAskYes => 'Yes, it\'s paid';

  @override
  String get billAskNo => 'No, something else';

  @override
  String billRestTitle(String rest) {
    return 'Is $rest still to pay?';
  }

  @override
  String billRestPaid(String amount, String bill, String name) {
    return 'You paid $amount of the $bill $name payment.';
  }

  @override
  String billRestYes(String date) {
    return 'Yes, pay the rest by $date';
  }

  @override
  String get billRestNo => 'No, it\'s all paid';

  @override
  String billSeveralTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Did this cover $count $name payments?',
    );
    return '$_temp0';
  }

  @override
  String billSeveralPaid(String amount, String date) {
    return 'You paid $amount on $date.';
  }

  @override
  String billSeveralBills2(String first, String second, String each) {
    return 'The payments due $first and $second are $each each.';
  }

  @override
  String billSeveralBills3(
    String first,
    String second,
    String third,
    String each,
  ) {
    return 'The payments due $first, $second and $third are $each each.';
  }

  @override
  String billSeveralYes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Yes, all $count payments',
      two: 'Yes, both payments',
    );
    return '$_temp0';
  }

  @override
  String get billSeveralOne => 'Only one payment';

  @override
  String ledgerBillPaidNext(String name, String date) {
    return '$name paid. Next due $date.';
  }

  @override
  String ledgerBillPaidOnly(String name) {
    return '$name paid.';
  }

  @override
  String ledgerBillsPaidNext(int count, String name, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count $name payments made. Next due $date.',
    );
    return '$_temp0';
  }

  @override
  String ledgerTwoBillsPaid(String first, String second) {
    return '$first and $second payments made.';
  }

  @override
  String ledgerBillRest(String name, String rest, String date) {
    return '$name: $rest still to pay, due $date.';
  }

  @override
  String ledgerNotTheBill(String name, String date) {
    return 'Not the $name payment. It\'s still due $date.';
  }

  @override
  String ledgerNotTheBillOnly(String name) {
    return 'Not the $name payment.';
  }

  @override
  String ledgerNoBill(String name, String date, String amount, String next) {
    return 'No $name payment on $date. Its $amount stays for the one due $next.';
  }

  @override
  String ledgerNoBillLast(String name, String date) {
    return 'No $name payment on $date.';
  }

  @override
  String ledgerNoBillNext(String name, String date, String next) {
    return 'No $name payment on $date. The next one is due $next.';
  }

  @override
  String ledgerBillBack(String name, String date) {
    return 'The $name payment on $date is back.';
  }

  @override
  String planNoBillOn(String date) {
    return 'No payment on $date';
  }

  @override
  String planNoPaymentOn(String date) {
    return 'No payment on $date. The balance is still owed';
  }

  @override
  String ledgerNoPaymentNext(String name, String date, String next) {
    return 'No $name payment on $date. The balance is still owed. The next one is due $next.';
  }

  @override
  String ledgerNoPaymentLast(String name, String date) {
    return 'No $name payment on $date. The balance is still owed.';
  }

  @override
  String get planBillLate => 'Late';

  @override
  String get planBillSkipped => 'Skipped';

  @override
  String get planBillsHere => 'Payments in this period';

  @override
  String get planPaymentsHere => 'Payments in this period';

  @override
  String planBillComes(String date) {
    return 'Payment on $date';
  }

  @override
  String planPaymentComes(String date) {
    return 'Payment on $date';
  }

  @override
  String ledgerBillsStillDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments are still due.',
      one: '1 payment is still due.',
    );
    return '$_temp0';
  }

  @override
  String get ledgerEarlierStayPaid => 'Earlier payments stay paid.';

  @override
  String ledgerBillsPaidCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments made.',
      one: '1 payment made.',
    );
    return '$_temp0';
  }

  @override
  String ledgerBillsToCheck(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count payments to check.',
      one: '1 payment to check.',
    );
    return '$_temp0';
  }

  @override
  String forecastMaybePaid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count payments may already be made. They\'re counted until you say yes.',
      one: 'A payment may already be made. It\'s counted until you say yes.',
    );
    return '$_temp0';
  }

  @override
  String get planMoveFrom => 'From';

  @override
  String get planMoveTo => 'To';

  @override
  String get planMoveAmount => 'Amount';

  @override
  String planMoveLeft(String amount) {
    return '$amount left';
  }

  @override
  String planMoveOverspent(String amount) {
    return '$amount overspent';
  }

  @override
  String get planMoveButton => 'Move';

  @override
  String get planMoveEnterAmount => 'Enter an amount';

  @override
  String planMoveWarn(String category, String left, String short) {
    return '$category has $left left. After this, it will be $short overspent.';
  }

  @override
  String planMoveWarnOver(String category, String over, String short) {
    return '$category is $over overspent. After this, it will be $short overspent.';
  }

  @override
  String planMoveWarnNotAssigned(String amount, String over) {
    return 'Only $amount is left to assign. After this, you will have assigned $over too much.';
  }

  @override
  String planMoved(String amount, String from, String to) {
    return 'Moved $amount from $from to $to';
  }

  @override
  String planMoveUndo(String amount, String from, String to) {
    return 'Move $amount from $from to $to';
  }

  @override
  String planMovedMore(String amount, String category) {
    return 'Assigned $amount more to $category';
  }

  @override
  String planMovedBack(String amount, String category) {
    return 'Moved $amount from $category back to Left to assign';
  }

  @override
  String planMoveBackUndo(String amount, String category) {
    return 'Move $amount from $category back to Left to assign';
  }

  @override
  String get planMoveOutTip => 'Click to move this money to another category';

  @override
  String get planMoveInTip => 'Click to move money in from another category';

  @override
  String planMoveInto(String category) {
    return 'Into $category';
  }

  @override
  String planMoveOutOf(String category) {
    return 'Out of $category';
  }

  @override
  String planMoveThenLeft(String amount) {
    return 'then $amount left';
  }

  @override
  String planMoveThenOverspent(String amount) {
    return 'then $amount overspent';
  }

  @override
  String planMoveThenNotAssigned(String amount) {
    return 'then $amount left to assign';
  }

  @override
  String planMoveThenTooMuch(String amount) {
    return 'then $amount assigned too much';
  }

  @override
  String planMoveNeeds(String amount) {
    return 'needs $amount';
  }

  @override
  String planMoveNeedsGets(String need, String amount) {
    return 'needs $need, a click moves $amount';
  }

  @override
  String planMoveThenReady(String ready, String amount) {
    return 'then $ready of $amount set aside';
  }

  @override
  String planMoveWarnReady(String category, String ready, String amount) {
    return 'After this, $category will have $ready of $amount set aside.';
  }

  @override
  String get planNotPaidYet => 'not paid yet';

  @override
  String planMoveStaysNotAssigned(String amount, String covered) {
    return 'stays $amount: this $covered came off when it was spent';
  }

  @override
  String planMoveThenNotAssignedPart(String amount, String covered) {
    return 'then $amount left to assign: $covered of it came off when it was spent';
  }

  @override
  String get planMoveNeedsHeading => 'Needs money';

  @override
  String get planMoveMoney => 'Move money';

  @override
  String get planMoveSwap => 'Swap';

  @override
  String planOnceMonth(String month) {
    return 'Just for $month';
  }

  @override
  String planOncePay(String date) {
    return 'Just for the pay period from $date';
  }

  @override
  String planSkipMonth(String month) {
    return 'Skip $month';
  }

  @override
  String get planSkipPay => 'Skip this pay period';

  @override
  String planOnceBackMonth(String amount, String next) {
    return 'Back to $amount in $next.';
  }

  @override
  String planOnceSkippedMonth(String month, String amount, String next) {
    return 'Nothing set aside in $month. Back to $amount in $next.';
  }

  @override
  String planOnceBackPay(String amount, String date) {
    return 'Back to $amount from $date.';
  }

  @override
  String planOnceSkippedPay(String amount, String date) {
    return 'Nothing set aside that pay period. Back to $amount from $date.';
  }

  @override
  String planOnceMonthLine(String amount, String month, String usual) {
    return '$amount in $month only, then $usual a month';
  }

  @override
  String planOncePayLine(String amount, String usual) {
    return '$amount this pay period only, then $usual each pay period';
  }

  @override
  String planSkippedMonth(String month, String usual) {
    return 'Skipped in $month, then $usual a month';
  }

  @override
  String planSkippedPay(String usual) {
    return 'Skipped this pay period, then $usual each pay period';
  }

  @override
  String get planGroup => 'Group';

  @override
  String get planNewGroup => 'New group…';

  @override
  String get planNoGroup => 'No group';

  @override
  String get planGroupName => 'Group name';

  @override
  String get planNote => 'Note';

  @override
  String planClearMonth(String month) {
    return 'Clear $month’s Assigned…';
  }

  @override
  String get planClearPay => 'Clear this pay period’s Assigned…';

  @override
  String planClearMonthTitle(String month) {
    return 'Clear $month’s Assigned?';
  }

  @override
  String get planClearPayTitle => 'Clear this pay period’s Assigned?';

  @override
  String planClearBody(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$amount comes out of $count categories.',
      one: '$amount comes out of 1 category.',
    );
    return '$_temp0';
  }

  @override
  String planClearShortMonth(String month) {
    return 'What’s spent stays spent, so these end $month short:';
  }

  @override
  String get planClearShortPay =>
      'What’s spent stays spent, so these end this pay period short:';

  @override
  String planClearMore(int count) {
    return 'and $count more';
  }

  @override
  String get planClear => 'Clear';

  @override
  String planClearedMonth(String month, String amount) {
    return 'Cleared $month’s Assigned · $amount';
  }

  @override
  String planClearedPay(String amount) {
    return 'Cleared this pay period’s Assigned · $amount';
  }

  @override
  String planOnceCappedMonth(String cap, String month, String amount) {
    return 'Up to $cap holds $month to $amount.';
  }

  @override
  String planOnceCappedPay(String cap, String amount) {
    return 'Up to $cap holds that pay period to $amount.';
  }

  @override
  String planOnceUsual(String amount) {
    return 'Use $amount';
  }

  @override
  String get planClearBack => 'It all goes back to Left to assign.';

  @override
  String planClearPart(String freed, String covering) {
    return 'Left to assign goes up $freed; $covering was covering what was already spent.';
  }

  @override
  String planClearLaterMonth(String month, String amount) {
    return 'What carried into $month goes too: its categories end $month with $amount less.';
  }

  @override
  String planClearLaterPay(String amount) {
    return 'What carried into this pay period goes too: its categories end it with $amount less.';
  }

  @override
  String planClearFromTo(String before, String after) {
    return '$before → $after';
  }

  @override
  String get planClearBills =>
      'These recurring payments lose what was set aside for them:';

  @override
  String planClearSafetyNet(String amount) {
    return 'The Safety net keeps its $amount.';
  }

  @override
  String get phoneDemoNote =>
      'Made-up figures for a look around. Nothing here is saved.';

  @override
  String planDebtsPaidOff(int paid, int all, String left) {
    return '$paid of $all debts paid off · $left to go';
  }

  @override
  String planPaidOffOf(String paid, String most) {
    return '$paid of $most paid off';
  }

  @override
  String get planPayAdd => 'Add what you pay a month';

  @override
  String planPays(String amount) {
    return 'Pays $amount a month';
  }

  @override
  String planPaysFrom(String amount, String category) {
    return 'Pays $amount a month, from $category';
  }

  @override
  String planPayLately(String amount) {
    return 'Lately about $amount a month went into it.';
  }

  @override
  String planPayUse(String amount) {
    return 'Use $amount';
  }

  @override
  String get planPayEmptyToRemove => 'Leave it empty to remove it.';

  @override
  String get planPayWrong => 'Type an amount, like 150,000.';

  @override
  String planPaySet(String name, String amount) {
    return '$name pays $amount a month';
  }

  @override
  String planPayRemoved(String name) {
    return 'Monthly payment taken off $name';
  }

  @override
  String planPayOnlyInterest(String amount) {
    return '$amount a month only covers its interest.';
  }

  @override
  String get planExtraLabel => 'Extra each month, on top of the payments';

  @override
  String get planExtraNone => 'None';

  @override
  String get planExtraEmptyToRemove => 'Leave it empty for none.';

  @override
  String planExtraSet(String amount) {
    return 'Extra each month: $amount';
  }

  @override
  String get planExtraRemoved => 'No extra each month';

  @override
  String planPlanNeedsPay(String names) {
    return 'To see when it’s all paid off, add what you pay a month on $names.';
  }

  @override
  String get planMethodSmallest => 'Smallest first';

  @override
  String get planMethodRate => 'Highest rate first';

  @override
  String get planMethodSmallestUndo => 'Paying off smallest first';

  @override
  String get planMethodRateUndo => 'Paying off highest rate first';

  @override
  String planPlanDone(String month) {
    return 'Everything paid off in $month';
  }

  @override
  String planPlanInterest(String amount) {
    return 'About $amount in interest';
  }

  @override
  String planPlanFirst(String name, String month) {
    return 'First paid off: $name, $month';
  }

  @override
  String get planPlanNever => 'Not paid off within 30 years at these payments';

  @override
  String planPlanOne(String month, String amount) {
    return 'Everything paid off in $month, with about $amount in interest.';
  }

  @override
  String planPlanOneNoInterest(String month) {
    return 'Everything paid off in $month.';
  }

  @override
  String get planPlanNeedRates =>
      'Add each debt’s rate to compare paying the highest rate first.';

  @override
  String planPlanPicked(String name) {
    return 'You picked $name to pay extra on first, so neither way is marked. Click one to follow it instead.';
  }

  @override
  String get phoneCompareWays => 'Compare the two ways';

  @override
  String phonePlanPicked(String name) {
    return 'You picked $name to pay extra on first, so neither way is marked. Tap one to follow it instead.';
  }

  @override
  String planPlanNoRate(String names) {
    return 'No rate on $names, so the dates may come too early.';
  }

  @override
  String get planPlanAssume =>
      'If you keep paying these amounts and add nothing new to the cards.';

  @override
  String planRateSaves(String amount) {
    return 'Highest rate first saves about $amount in interest.';
  }

  @override
  String planSmallestSaves(String amount) {
    return 'Smallest first saves about $amount in interest.';
  }

  @override
  String get planBothEndSame => 'Both end the same month.';

  @override
  String planRateEndsSooner(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: 'a month',
    );
    return 'Highest rate first ends $_temp0 sooner.';
  }

  @override
  String planSmallestEndsSooner(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: 'a month',
    );
    return 'Smallest first ends $_temp0 sooner.';
  }

  @override
  String planSmallestFirstSooner(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: 'a month',
    );
    return 'Smallest first clears your first debt $_temp0 sooner.';
  }

  @override
  String planRateFirstSooner(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months',
      one: 'a month',
    );
    return 'Highest rate first clears your first debt $_temp0 sooner.';
  }

  @override
  String planPayOnlyInterestNext(String amount) {
    return '$amount a month only covers its interest. It goes down once another debt’s payment moves to it.';
  }

  @override
  String planPayBelowInterest(String amount) {
    return '$amount a month is less than its interest, so what it owes grows.';
  }

  @override
  String planPayBelowInterestNext(String amount) {
    return '$amount a month is less than its interest, so what it owes grows until another debt’s payment moves to it.';
  }

  @override
  String get planOnlyRateEnds =>
      'Only highest rate first pays it all off within 30 years.';

  @override
  String get planOnlySmallestEnds =>
      'Only smallest first pays it all off within 30 years.';

  @override
  String planPlanCharged(String amount, String name) {
    return '$amount went on $name in the last three months. These dates count none of it.';
  }

  @override
  String get planPlanNetFirst =>
      'Your safety net comes first. Until it’s full, the extra waits, so these dates come later than shown.';

  @override
  String planPlanExtraTo(String name) {
    return 'The extra goes to $name first.';
  }

  @override
  String get goalsShort => 'Goals';

  @override
  String get goalsTitle => 'Savings goals';

  @override
  String get goalsSubtitle =>
      'Things with a date: a wedding, school, a car, a home.';

  @override
  String goalsDebtNote(String amount) {
    return 'You still owe $amount on cards and loans. Money saved here now means those take longer to pay off.';
  }

  @override
  String get goalsNetNote =>
      'Your safety net isn\'t full yet. Money put here could go there first.';

  @override
  String goalBy(String date) {
    return 'by $date';
  }

  @override
  String get goalOnTrack => 'on track';

  @override
  String goalBehind(String amount) {
    return '$amount behind';
  }

  @override
  String goalAsks(String amount) {
    return '$amount a month on Budget';
  }

  @override
  String goalAsksThisMonth(String amount) {
    return '$amount this month on Budget';
  }

  @override
  String goalCatchUp(String date, String amount) {
    return 'To be ready by $date, put in $amount a month from now.';
  }

  @override
  String goalAtUsual(String amount, String month) {
    return 'At $amount a month it\'s ready in $month.';
  }

  @override
  String goalMoveDate(String month) {
    return 'Move the date to $month';
  }

  @override
  String goalMovedUndo(String name, String month) {
    return '$name\'s date moved to $month';
  }

  @override
  String goalLate(String date, String amount) {
    return '$date has passed with $amount still to go.';
  }

  @override
  String get goalAskRest => 'Ask for the rest this month';

  @override
  String goalKeepUsual(String amount) {
    return 'Keep $amount a month';
  }

  @override
  String goalAskRestUndo(String name) {
    return '$name: ask for the rest this month';
  }

  @override
  String goalKeepUsualUndo(String name) {
    return '$name: keep the usual amount a month';
  }

  @override
  String goalReady(String amount) {
    return 'Ready: $amount';
  }

  @override
  String get goalAdd => 'Add a goal';

  @override
  String get goalNew => 'New goal';

  @override
  String get goalWhatFor => 'What is it for?';

  @override
  String get goalExWedding => 'Wedding';

  @override
  String get goalExMission => 'Mission';

  @override
  String get goalExUniversity => 'University';

  @override
  String get goalExHome => 'Down payment on a home';

  @override
  String get goalExCar => 'Car';

  @override
  String get goalHowMuch => 'How much?';

  @override
  String get goalByWhen => 'By when?';

  @override
  String goalWillAsk(String amount, String date) {
    return 'That\'s $amount a month until $date.';
  }

  @override
  String goalWillAskNow(String amount) {
    return 'That\'s $amount this month.';
  }

  @override
  String goalGoesOnBudget(String name) {
    return 'It goes on Budget as a line called $name, and isn\'t counted in a month of expenses.';
  }

  @override
  String get goalAddButton => 'Add goal';

  @override
  String goalsFromExtraOne(String amount, String name) {
    return '$amount a month now goes to $name. If it comes out of the extra, these dates come later.';
  }

  @override
  String goalsFromExtraMany(String amount) {
    return '$amount a month now goes to your goals. If it comes out of the extra, these dates come later.';
  }

  @override
  String get planEmoji => 'Category Icon';

  @override
  String get planEmojiHint =>
      'A small icon to show before the name (optional).';

  @override
  String get planTypeQ => 'Choose a budget category type:';

  @override
  String get planTypeDay => 'As needed';

  @override
  String get planBuildingUp => 'building up';

  @override
  String get planTypeDayMeans =>
      'For things like groceries, gas and car repairs. Spent as you need it.';

  @override
  String get planTypeBill => 'Recurring payment';

  @override
  String get planTypeBillMeans =>
      'You pay it to someone all at once, on a set date.';

  @override
  String get planTypeBillFor => 'Rent, insurance, school fees';

  @override
  String get planTypeGoal => 'Savings goal';

  @override
  String get planTypeGoalMeans =>
      'You save it up by a date, then spend it yourself.';

  @override
  String get planTypeGoalFor => 'A laptop, Christmas every year';

  @override
  String get planReadyBy => 'Ready by';

  @override
  String get planAddToBudget => 'Add to the budget';

  @override
  String get planAddThenAnother => 'Add, then start another';

  @override
  String get goalEnterDate => 'Enter the date it\'s wanted by';

  @override
  String get goalDone => 'It\'s done';

  @override
  String goalDoneUndo(String name) {
    return '$name: done';
  }

  @override
  String get goalDoneStatus => 'Done';

  @override
  String goalDoneLeft(String amount, String name) {
    return '$amount is still in $name on Budget.';
  }

  @override
  String get goalDoneNote => 'Budget asks nothing more for it.';

  @override
  String goalsTotal(String amount) {
    return '$amount this month to your goals';
  }

  @override
  String get planFitAside => 'Saved';

  @override
  String get planFitIncome => 'Income';

  @override
  String planFitToCome(String amount) {
    return '$amount still to come';
  }

  @override
  String phoneCategoryTakenMeanwhile(String name) {
    return 'The computer took in $name while this was open, so these changes weren’t kept. Change it on the computer’s Budget page.';
  }

  @override
  String ledgerPhoneBill(String name, String amount, String date) {
    return '$name · $amount due $date';
  }

  @override
  String ledgerPhoneBillPassed(String name, String amount, String date) {
    return '$name · $amount due $date, already passed';
  }

  @override
  String ledgerPhoneBillPaid(String name, String amount) {
    return '$name · $amount paid';
  }

  @override
  String ledgerPhoneBillPayGone(String name, String amount) {
    return '$name came in without its $amount payment: the payday it was set on was deleted on this computer';
  }

  @override
  String ledgerPhoneAmountPayGone(String name, String amount) {
    return '$name came in without its amount of $amount: the payday it was set on was deleted on this computer';
  }

  @override
  String ledgerPhoneBillKept(String name, String amount) {
    return '$name was here already, so the phone’s $amount payment for it wasn’t used';
  }

  @override
  String ledgerPhoneAmountKept(String name, String amount) {
    return '$name was here already, so the phone’s amount of $amount for it wasn’t used';
  }

  @override
  String ledgerPhoneChangedBill(String name, String amount, String date) {
    return '$name was changed on the phone after it came in, to $amount due $date; this computer’s stays as it was';
  }

  @override
  String ledgerPhoneChangedAmount(String name, String amount) {
    return '$name was changed on the phone after it came in, to $amount; this computer’s stays as it was';
  }

  @override
  String ledgerPhoneChanged(String name) {
    return '$name was changed on the phone after it came in; this computer’s stays as it was';
  }

  @override
  String ledgerPhoneNotesMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more: see the Budget page',
      one: '1 more: see the Budget page',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingCategoryBill(String amount, String date) {
    return 'new category · $amount due $date';
  }

  @override
  String phoneWaitingCategoryAmount(String amount) {
    return 'new category · $amount';
  }

  @override
  String planBandStepOf(int n) {
    return 'Step $n of 4';
  }

  @override
  String get planBandNoMonth => 'It\'s a month of your expenses, kept apart.';

  @override
  String ledgerRestoreShared(String folder) {
    return 'The other computers and phones that share $folder get this backup too. What they changed since it was made, and this computer has already brought in, goes back to how the backup has it.';
  }

  @override
  String ledgerEraseShared(String folder) {
    return 'The other computers and phones that share $folder are erased too. What they changed and haven’t sent yet comes in afterwards.';
  }

  @override
  String get ledgerSinceBackup => 'Since this backup was made';

  @override
  String ledgerSinceAddedOn(int count, String device) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions added on $device go away.',
      one: '1 transaction added on $device goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions added on this computer go away.',
      one: '1 transaction added on this computer goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedThisPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions added on this phone go away.',
      one: '1 transaction added on this phone goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedYourPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions added on a phone go away.',
      one: '1 transaction added on a phone goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions added on another computer go away.',
      one: '1 transaction added on another computer goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions added since go away.',
      one: '1 transaction added since goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions changed since go back to how they were.',
      one: '1 transaction changed since goes back to how it was.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions deleted since come back.',
      one: '1 transaction deleted since comes back.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAccount(String account) {
    return '$account, added since, goes away.';
  }

  @override
  String ledgerSinceAccounts(int count) {
    return '$count accounts added since go away.';
  }

  @override
  String ledgerSinceReconcile(String account, String date) {
    return '$account was reconciled on $date. The restore undoes that reconciliation.';
  }

  @override
  String ledgerSinceReconcileShared(String account, String date) {
    return '$account was reconciled on $date. The restore undoes that reconciliation on every device.';
  }

  @override
  String ledgerSinceUnlocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count transactions it locked can be changed again.',
      one: 'The transaction it locked can be changed again.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceCategories(int count) {
    return '$count categories added since go away.';
  }

  @override
  String ledgerSinceCategoriesBack(int count) {
    return '$count categories deleted since come back.';
  }

  @override
  String ledgerSinceImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions imported from bank files since go away.',
      one: '1 transaction imported from a bank file since goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceCounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cash counts since go away.',
      one: '1 cash count since goes away.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceBroughtBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transactions deleted before this backup and brought back since are deleted again.',
      one: '1 transaction deleted before this backup and brought back since is deleted again.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceRenamed(int count, String payee) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transactions shown as $payee since go back to their old payees.',
      one: '1 transaction shown as $payee since goes back to its old payee.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceRenamedMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transactions given a payee’s name since go back to their old payees.',
      one: '1 transaction given a payee’s name since goes back to its old payee.',
    );
    return '$_temp0';
  }

  @override
  String get ledgerSinceNothing =>
      'Nothing has changed since this backup was made.';

  @override
  String ledgerRestoreSharedOne(String device, String folder) {
    return '$device gets this backup too, through $folder.';
  }

  @override
  String ledgerRestoreSharedTwo(String first, String second, String folder) {
    return '$first and $second get this backup too, through $folder.';
  }

  @override
  String ledgerRestoreSharedMany(
    int count,
    String first,
    String second,
    String folder,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$first, $second and $count more get this backup too, through $folder.',
      one: '$first, $second and 1 more get this backup too, through $folder.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceConfirmed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count paydays and bills confirmed since are no longer confirmed.',
      one: '1 payday or bill confirmed since is no longer confirmed.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The cleared marks of $count transactions go back to how they were.',
      one: '1 transaction’s cleared mark goes back to how it was.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAssigned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Assigned in $count categories goes back to how it was.',
      one: 'Assigned in 1 category goes back to how it was.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAccountBack(String account) {
    return '$account, deleted since, comes back.';
  }

  @override
  String ledgerSinceAccountsBack(int count) {
    return '$count accounts deleted since come back.';
  }

  @override
  String get ledgerSinceSettings => 'Other settings changed since go back too.';

  @override
  String get ledgerSinceSettingsOnly =>
      'Settings changed since go back to how they were.';

  @override
  String ledgerSinceDifference(String amount) {
    return 'Its difference of $amount goes too.';
  }

  @override
  String get ledgerRestoreSharedUnsent =>
      'What they’ve entered and haven’t sent yet comes in afterwards.';

  @override
  String phoneAskTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things were changed here and on a computer',
      one: '1 thing was changed here and on a computer',
    );
    return '$_temp0';
  }

  @override
  String get phoneAskBody =>
      'For these, this phone’s version is kept unless you change it. Everything else comes in when you save.';

  @override
  String get phoneAskThisPhone => 'This phone';

  @override
  String get phoneAskKeepingMine => 'Keeping this phone’s';

  @override
  String get phoneAskKeepingMineDeleted => 'Keeping it deleted (this phone’s)';

  @override
  String phoneAskKeepingTheirs(String computer) {
    return 'Keeping $computer’s';
  }

  @override
  String phoneAskKeepingTheirsDeleted(String computer) {
    return 'Keeping it deleted ($computer’s)';
  }

  @override
  String get phoneAskKeepingNeither => 'Keeping it as it was';

  @override
  String get phoneAskChange => 'Change';

  @override
  String get phoneAskKeepMine => 'Keep this phone’s';

  @override
  String get phoneAskKeepMineDeleted => 'Keep it deleted (this phone’s)';

  @override
  String get phoneAskSave => 'Save';

  @override
  String phoneAskLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count things were changed here and on a computer. Choose which to keep.',
      one: '1 thing was changed here and on a computer. Choose which to keep.',
    );
    return '$_temp0';
  }

  @override
  String get phoneApartTitle =>
      'This phone’s ledger and the one in the folder can’t be put together';

  @override
  String phoneApartBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The folder’s ledger can be kept. $count entries made on this phone aren’t on a computer yet and would be lost.',
      one: 'The folder’s ledger can be kept. 1 entry made on this phone isn’t on a computer yet and would be lost.',
      zero: 'The folder’s ledger can be kept. Nothing made on this phone is lost.',
    );
    return '$_temp0';
  }

  @override
  String get phoneApartKeepFolder => 'Keep the folder’s ledger';

  @override
  String get phoneProblemAnswer =>
      'Couldn’t save the choices about what was changed on two computers';

  @override
  String get phoneApartBodyOther =>
      'The folder’s ledger can be kept. Changes made on this phone that no computer has taken in yet, such as assigned amounts, would be lost.';

  @override
  String phoneApartBodyMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The folder’s ledger can be kept. $count entries and other changes made on this phone aren’t on a computer yet and would be lost.',
      one: 'The folder’s ledger can be kept. 1 entry and other changes made on this phone aren’t on a computer yet and would be lost.',
    );
    return '$_temp0';
  }

  @override
  String get phoneAskChoose => 'Choose one:';

  @override
  String phoneAskChanged(String when) {
    return 'Changed $when';
  }

  @override
  String phoneAskSummary(int mine, String computer, int theirs, int neither) {
    return 'This phone’s: $mine · $computer’s: $theirs · As it was: $neither';
  }

  @override
  String get phoneBudgetAddTransaction => 'Add a transaction';

  @override
  String get phoneClearAssigned => 'Clear Assigned';

  @override
  String phoneAssignedCleared(String category) {
    return 'Cleared $category’s Assigned';
  }

  @override
  String phoneIncomeIn(String month) {
    return 'Income in $month';
  }

  @override
  String phoneIncomeUntil(String date) {
    return 'Income until $date';
  }

  @override
  String get phonePaydayCame => 'came';

  @override
  String get phonePaydayAhead => 'still to come';

  @override
  String get phonePaydayMissed => 'didn’t come';

  @override
  String phonePaydayInto(String account) {
    return 'into $account';
  }

  @override
  String get phoneNoPaydays => 'No paydays in this period.';

  @override
  String get phoneOpenIncome => 'Show the paydays';

  @override
  String get phoneIncomeRules => 'Each payday above comes from one of these.';

  @override
  String get phoneLeaveAsk => 'Leave without saving?';

  @override
  String get phoneKeepEditing => 'Keep editing';

  @override
  String get phoneLeaveIt => 'Leave';

  @override
  String phoneStopPayNext(String name, String amount, String date) {
    return '$name stops. $amount still to come on $date won’t be expected. Paydays that came stay.';
  }

  @override
  String phoneStopPayNoNext(String name) {
    return '$name stops. Paydays that came stay.';
  }

  @override
  String get phoneStopPayMonth =>
      'They will be budgeted by the month from now.';

  @override
  String get phoneShowAgain => 'Show again';

  @override
  String phoneAccountShown(String name) {
    return '$name is back';
  }

  @override
  String get accountEditMenu => 'Edit…';

  @override
  String accountEditTitle(String name) {
    return 'Edit $name';
  }

  @override
  String accountEdited(String name) {
    return 'Changes to $name saved';
  }

  @override
  String get accountKindBankOrCash => 'Bank account or cash';

  @override
  String accountToOwedFlips(
    String name,
    String amount,
    String before,
    String after,
  ) {
    return '$name becomes a credit card or loan. Its starting balance of $amount becomes $amount owed, so Net worth goes from $before to $after.';
  }

  @override
  String accountToBankFlips(
    String name,
    String amount,
    String before,
    String after,
  ) {
    return '$name becomes a bank account. The $amount it owed at the start becomes $amount in it, so Net worth goes from $before to $after.';
  }

  @override
  String accountToOwed(String name, String before) {
    return '$name becomes a credit card or loan. Its rows keep their amounts, and Net worth stays $before.';
  }

  @override
  String accountToBank(String name, String before) {
    return '$name becomes a bank account. Its rows keep their amounts, and Net worth stays $before.';
  }

  @override
  String reconcileStayUncleared(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transactions through $date aren’t cleared, and stay that way.',
      one: '1 transaction through $date isn’t cleared, and stays that way.',
    );
    return '$_temp0';
  }

  @override
  String reconcileWorkingWillBe(String amount) {
    return 'Working Balance will be $amount.';
  }

  @override
  String reconcileOwedWillBe(String amount) {
    return 'Owed will be $amount.';
  }

  @override
  String phonePayeesFit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rows in Not categorized this period fit a payee here',
      one: '1 row in Not categorized this period fits a payee here',
    );
    return '$_temp0';
  }

  @override
  String phonePayeesFileLine(
    int count,
    String payee,
    String amount,
    String category,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$payee: $count rows, $amount, to $category',
      one: '$payee: 1 row, $amount, to $category',
    );
    return '$_temp0';
  }

  @override
  String get phonePayeesFind => 'Find a payee';

  @override
  String phonePayeesFiled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Filed $count rows',
      one: 'Filed 1 row',
    );
    return '$_temp0';
  }

  @override
  String get setupStepMoney => 'Money you have';

  @override
  String get setupMoneyHeading => 'The money in your accounts today';

  @override
  String get setupMoneyLine =>
      'Your budget uses the income that comes in from today on. To use the money you already have too, add it here.';

  @override
  String setupHadAll(String amount) {
    return 'All of it: $amount';
  }

  @override
  String get setupHadPart => 'Some of it';

  @override
  String get setupHadNone => 'None of it';

  @override
  String setupHadUses(String amount) {
    return 'Your budget will use this $amount as well. You can change it later in Settings, under Had before the budget.';
  }

  @override
  String get setupHadNoneLine =>
      'Your budget will use only the income that comes in from today on.';

  @override
  String get setupFromAccounts => 'From your accounts';

  @override
  String get setupOwedNote =>
      'What your credit cards and loans owe isn’t taken off here. Each one’s payment becomes a category on the Budget page.';

  @override
  String get setupEmergencyQ => 'Is any of this money kept for emergencies?';

  @override
  String setupEmergencyHint(String name) {
    return 'It goes into your $name, so the budget won’t offer it for spending.';
  }

  @override
  String setupEmergencyMore(String amount) {
    return 'That’s more than your budget will use, so it would start $amount short.';
  }

  @override
  String setupFinishAssign(String amount, String name) {
    return 'Assign $amount to $name and finish setup';
  }

  @override
  String get walkStepBills => 'Recurring payments';

  @override
  String get walkStepDebts => 'Credit cards and loans';

  @override
  String get walkStepAssign => 'Assign';

  @override
  String get walkBills =>
      'Start with the payments you make on a set date, such as Rent, СӨХ or a Storepay instalment.';

  @override
  String get walkBillsWhy =>
      'Each one is a category with its date, so the forecast plans for it.';

  @override
  String get walkBillsWhyCards =>
      'Each one is a category with its date, so the forecast plans for it. Credit card and loan payments come next.';

  @override
  String walkBillsSome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'You have $count recurring payments. Add each one you make on a set date.',
      one: 'You have 1 recurring payment. Add each one you make on a set date.',
    );
    return '$_temp0';
  }

  @override
  String get walkAddBill => 'Add a recurring payment';

  @override
  String get walkAllBills => 'That’s all my recurring payments';

  @override
  String get walkNotNow => 'Not now';

  @override
  String walkDebt(String account, String amount) {
    return '$account owes $amount. Add the payment that pays it off, so your budget plans for it.';
  }

  @override
  String walkAddDebtBill(String account) {
    return 'Add the payment for $account';
  }

  @override
  String get walkDay =>
      'Then everyday spending, such as groceries and bus fare.';

  @override
  String get walkDayWhy =>
      'Each one gets an amount to spend, and this page shows what’s left of it.';

  @override
  String get walkAddDay => 'Add an As needed category';

  @override
  String get walkAllDay => 'That’s all my everyday spending';

  @override
  String get walkAssign =>
      'Now give each category its money: Fill categories, below, gives each one its plan’s amount.';

  @override
  String walkAssignWait(String date) {
    return 'Your regular income is due $date. Then Fill categories, below, gives each category its money.';
  }

  @override
  String get walkAssignNoPay =>
      'When money comes in, Fill categories, below, gives each category its money.';

  @override
  String setupHadMore(String amount) {
    return 'That’s $amount more than your accounts hold today, so your budget would start with money that isn’t there.';
  }

  @override
  String get phoneWalkAssign =>
      'Now give each category its money: tap one, then Fill category gives it its plan’s amount.';

  @override
  String phoneWalkAssignWait(String date) {
    return 'Your regular income is due $date. Then tap a category, and Fill category gives it its money.';
  }

  @override
  String get phoneWalkAssignNoPay =>
      'When money comes in, tap a category, and Fill category gives it its money.';

  @override
  String phoneWalkDone(String step) {
    return '“$step” done';
  }

  @override
  String get walkAssignShort =>
      'You’ve assigned more than you have. Reduce a category’s amount, or wait for more money to come in.';

  @override
  String get phoneStartRestoreNote =>
      'I have a backup file, saved with Back up to… in Settings. This phone gets its own copy.';

  @override
  String get phoneStartOpenNote =>
      'My household already uses BetterBudget on a computer or another phone, and the ledger is in a folder, such as Google Drive. This phone shares it.';

  @override
  String get phoneNewKeyIntro =>
      'BetterBudget encrypts your ledger and its backups. This key opens them on a computer or another phone, and on a new phone if this one is lost. This is the only time it’s shown: BetterBudget doesn’t keep a copy, and it can’t be replaced.';

  @override
  String get phoneNewKeyWhere =>
      'Keep it away from this phone, somewhere you, and anyone who manages the money with you, can find it: printed with your important papers, or in a password manager.';

  @override
  String get phoneNewKeyCopiedWarning =>
      'Copied · paste it somewhere off this phone before you continue. The clipboard is cleared in a minute.';

  @override
  String get phoneNewKeyNotKeptWarning =>
      'If you continue without copying it, it’s gone: BetterBudget can’t show it again, and if this phone is lost, your ledger and its backups can’t be opened.';

  @override
  String get phoneNewLedgerFailed => 'Couldn’t make a ledger on this phone';

  @override
  String get phoneRestoreFailed => 'Couldn’t restore that backup on this phone';

  @override
  String get phoneOwnCantOpen => 'The ledger on this phone couldn’t be opened';

  @override
  String get phoneNewerLedger =>
      'This ledger was saved by a newer BetterBudget';

  @override
  String get phoneNewerLedgerBody =>
      'Nothing in it was changed. Update BetterBudget on this phone to open it.';

  @override
  String get phoneOtherWays => 'Other ways to start';

  @override
  String get phoneSetupHadType => 'Type how much of it your budget uses.';

  @override
  String get phoneNoRegularPayToast =>
      'No regular income: the app won’t ask for it. Tap Income on Budget to change this.';

  @override
  String get setupSaveInQ => 'Which currency do you save in?';

  @override
  String get setupSaveInHint =>
      'Your Safety net is kept in it, and your budget counts in it first.';

  @override
  String setupMoneyHeadingOn(String date) {
    return 'The money in your accounts on $date';
  }

  @override
  String setupHadFollows(String start, String from, String end) {
    return 'Your budget uses what was in your accounts on $start. Rows you add from $from to $end change it.';
  }

  @override
  String get planSumOverdrawn => 'Overdrawn when the budget began';

  @override
  String get planKeyOverOverdrawn => 'Overdrawn when the budget began';

  @override
  String planKeyOverOverdrawnPart(String amount) {
    return '$amount overdrawn when the budget began';
  }

  @override
  String phoneWaitingOwn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries aren’t in your ledger yet',
      one: '1 entry isn’t in your ledger yet',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingCategoriesOwn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new categories aren’t in your ledger yet',
      one: '1 new category isn’t in your ledger yet',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingBothOwn(int entries, int categories) {
    String _temp0 = intl.Intl.pluralLogic(
      entries,
      locale: localeName,
      other: '$entries entries',
      one: '1 entry',
    );
    String _temp1 = intl.Intl.pluralLogic(
      categories,
      locale: localeName,
      other: '$categories new categories',
      one: '1 new category',
    );
    return '$_temp0 and $_temp1 aren’t in your ledger yet';
  }

  @override
  String get phoneWaitingTitleOwn => 'Not in your ledger yet';

  @override
  String get phoneCountCantGoInOwn =>
      'This account isn’t a cash account any more, so this count can’t go in.';

  @override
  String phoneDailyCopyWhen(String when) {
    return '$when · on this phone';
  }

  @override
  String phoneDailyCopyFailingSince(String when) {
    return 'Failing · the last one is from $when. Check the phone has room, and back up off it.';
  }

  @override
  String get phoneDailyCopyFailingNone =>
      'Failing. Check the phone has room, and back up off it.';

  @override
  String get phoneCopiedElsewhereNever =>
      'Not yet · Back up to… saves a copy off this phone';

  @override
  String get phoneBackupsNote =>
      'The daily copies are on this phone, so they won’t help if it’s lost or breaks: back up to Google Drive now and then. A backup opens only with your recovery key, so keep that off this phone too. Restoring saves what you have first, and Undo brings it back.';

  @override
  String get phoneBackedUp => 'Backed up';

  @override
  String get phoneCouldntBackUp => 'Couldn’t back up · try again';

  @override
  String phoneRestoredFrom(String date) {
    return 'Restored the copy from $date · what you had is saved';
  }

  @override
  String get phoneBackupsNoteIos =>
      'The daily copies are on this phone, so they won’t help if it’s lost or breaks: back up to iCloud Drive or Google Drive now and then. A backup opens only with your recovery key, so keep that off this phone too. Restoring saves what you have first, and Undo brings it back.';

  @override
  String get phoneCopiesHere => 'Copies on this phone';

  @override
  String phoneCopyBeforeRestore(String when) {
    return '$when · saved before a restore';
  }

  @override
  String get phoneSavedOnPhone =>
      'Saved on this phone · it won’t help if the phone is lost. Back up to Google Drive instead.';

  @override
  String get phoneShareRow => 'Use it on another phone or computer';

  @override
  String get phoneShareRowAlone => 'Only this phone has your ledger';

  @override
  String phoneShareRowStored(String folder) {
    return 'Stored in $folder · nothing else has opened it yet';
  }

  @override
  String get phoneShareRowStoredNoName =>
      'Stored in the folder you chose · nothing else has opened it yet';

  @override
  String phoneShareRowAlso(String name) {
    return 'Also on $name';
  }

  @override
  String get phoneShareTitle => 'Another phone or computer';

  @override
  String get phoneShareIntro =>
      'Your ledger is only on this phone. To use it on a second phone or a computer too, it moves to a folder, and each of them opens it from there.';

  @override
  String get phoneShareIntroIos =>
      'Your ledger is only on this phone. To use it on a second phone or a computer too, it moves to a folder, and each of them opens it from there.';

  @override
  String get phoneShareStepHere => 'On this phone';

  @override
  String get phoneShareStepHereBody =>
      'Choose a folder in Google Drive that the other phone or computer can open too: in the same Google account, or one shared with theirs. Your ledger is stored there, encrypted, and kept up after each change. It keeps working without a signal.';

  @override
  String get phoneShareStepHereBodyIos =>
      'Choose a folder in iCloud Drive or Google Drive that the other phone or computer can open too: in the same account, or one shared with theirs. For an Android phone or a Windows computer, choose Google Drive. Your ledger is stored there, encrypted, and kept up after each change. It keeps working without a signal.';

  @override
  String phoneShareStoredIn(String folder) {
    return 'Stored in $folder';
  }

  @override
  String get phoneShareStoredInNoName => 'Stored in the folder you chose';

  @override
  String get phoneShareMoveBack => 'Move it back to this phone';

  @override
  String get phoneShareStepThere => 'On the other phone or computer';

  @override
  String get phoneShareStepThereBody =>
      'Install BetterBudget, tap Open ledger, type your recovery key, and choose the same folder. On a computer, the folder shows once Google Drive or iCloud Drive is installed there.';

  @override
  String get phoneShareKeyNote =>
      'Your recovery key is the one shown when you started, which you kept off this phone. Without it the other can’t open your ledger.';

  @override
  String get phoneShareNoneYet =>
      'Nothing has opened it yet. When one does, it is named here.';

  @override
  String phoneShareOpenedOn(String name) {
    return 'Opened on $name';
  }

  @override
  String get phoneShareOpenedUnnamed => 'Opened on another phone or computer';

  @override
  String phoneShareMoved(String folder) {
    return 'Your ledger was moved to $folder';
  }

  @override
  String get phoneShareMovedNoName =>
      'Your ledger was moved to the folder you chose';

  @override
  String phoneShareBack(String folder) {
    return 'Your ledger is back on this phone · the file in $folder stays there';
  }

  @override
  String get phoneShareBackNoName =>
      'Your ledger is back on this phone · the file in the folder stays there';

  @override
  String get phoneShareHasLedgerTitle => 'This folder already holds a ledger';

  @override
  String get phoneShareHasLedgerBody =>
      'If you replace it, that ledger is saved on this phone first, in Backups, and it opens only with its own recovery key. Anyone who opens it from this folder will have yours instead. To keep it, tap Cancel and choose another folder.';

  @override
  String phoneCopyFromFolder(String when) {
    return '$when · the ledger that was in the folder';
  }

  @override
  String get phoneShareBackAskTitle => 'Move your ledger back to this phone?';

  @override
  String phoneShareBackAskOne(String name) {
    return '$name will stop getting this phone’s changes, and what is entered on it won’t reach this phone. Each will have its own ledger from then on. The file in the folder stays there.';
  }

  @override
  String get phoneShareBackAskOthers =>
      'The other phones and computers that opened it will stop getting this phone’s changes, and what is entered on them won’t reach this phone. Each will have its own ledger from then on. The file in the folder stays there.';

  @override
  String get languageSameAsPhone => 'Same as this phone';

  @override
  String get thePhone => 'the phone';

  @override
  String get phoneSettingsThisPhone => 'This phone';

  @override
  String get phoneSettingsName => 'Name for this phone';

  @override
  String get phoneSettingsNameNote =>
      'Shown beside what you enter on this phone, wherever your ledger is opened.';

  @override
  String get phoneSecurityNote =>
      'Your ledger and backups are encrypted. Your recovery key opens them on another phone or computer. BetterBudget doesn’t keep a copy of the key.';

  @override
  String get phoneShowInAccounts => 'Show in Accounts';

  @override
  String phoneBackInAccounts(String name) {
    return '$name back in Accounts';
  }

  @override
  String settingsHadBeforeSetLeft(String amount, String left) {
    return 'Had before the budget: $amount · Left to assign is now $left';
  }

  @override
  String settingsHadBeforeIn(String currency) {
    return 'Had before the budget, in $currency';
  }

  @override
  String phoneCopyBeforeStartOver(String when) {
    return '$when · saved before Start over';
  }

  @override
  String get budgetsFirstName => 'Household';

  @override
  String get budgetsSwitcherLabel => 'Budget';

  @override
  String get settingsBudgetsTitle => 'Budgets';

  @override
  String get settingsBudgetsHint =>
      'Each account and category belongs to one budget. A new one goes into the budget that\'s open.';

  @override
  String get budgetsNew => 'New budget…';

  @override
  String get budgetsNewTitle => 'New budget';

  @override
  String get budgetsName => 'Name';

  @override
  String get budgetsAdd => 'Add';

  @override
  String get budgetsDelete => 'Delete…';

  @override
  String budgetsDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String budgetsDeleteAccounts(String name, String names, String held) {
    return '$name accounts: $names, holding $held.';
  }

  @override
  String budgetsDeleteNoAccounts(String name) {
    return '$name has no accounts.';
  }

  @override
  String budgetsDeleteCounts(String name, int categories, int rows) {
    String _temp0 = intl.Intl.pluralLogic(
      categories,
      locale: localeName,
      other: '$categories categories',
      one: '1 category',
      zero: 'no categories',
    );
    String _temp1 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other: '$rows rows',
      one: '1 row',
      zero: 'no rows',
    );
    return '$name has $_temp0 and $_temp1.';
  }

  @override
  String budgetsDeleteMove(String name, String first) {
    return 'Move $name accounts and categories into $first';
  }

  @override
  String budgetsDeleteMoveLine(String first) {
    return 'Every row stays, counted on the $first Budget page from then on.';
  }

  @override
  String budgetsDeleteTwins(String first, String names) {
    return '$first already has $names, so $first will have two of each, which can be merged.';
  }

  @override
  String budgetsDeleteAll(String name) {
    return 'Delete $name accounts, categories and rows';
  }

  @override
  String budgetsDeleteAllLine(String name, int rows) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other:
          'All $rows rows in $name accounts are deleted, reconciled ones included.',
      one: 'The 1 row in $name accounts is deleted, reconciled or not.',
      zero: '$name accounts have no rows to delete.',
    );
    return '$_temp0';
  }

  @override
  String budgetsDeleteTransfers(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transfers between $name and another budget stay on the other budget\'s side.',
      one:
          '1 transfer between $name and another budget stays on the other budget\'s side.',
    );
    return '$_temp0';
  }

  @override
  String budgetsDeleteUndo(String name) {
    return 'Undo brings $name back with everything in it.';
  }

  @override
  String budgetsDeleteTypeName(String name) {
    return 'To confirm, type “$name” in the box below.';
  }

  @override
  String budgetsDeleteButton(String name) {
    return 'Delete $name';
  }

  @override
  String budgetsDeleted(String name) {
    return '$name deleted';
  }

  @override
  String get budgetsCancel => 'Cancel';

  @override
  String get budgetsOpen => 'Open';

  @override
  String get budgetsIsOpen => 'Open now';

  @override
  String budgetsMade(String name) {
    return 'New budget $name';
  }

  @override
  String settingsBudgetTitleNamed(String name) {
    return 'Budget: $name';
  }

  @override
  String get ledgerSectionSpending => 'Reports';

  @override
  String get monthShortNames =>
      'Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec';

  @override
  String get spendingMonth => 'Month';

  @override
  String get spendingQuarter => '3 months';

  @override
  String get spendingYear => 'Year';

  @override
  String get spendingCustom => 'Custom…';

  @override
  String get spendingEarlier => 'Earlier';

  @override
  String get spendingLater => 'Later';

  @override
  String spendingMonthsSpan(String from, String to, String year) {
    return '$from – $to $year';
  }

  @override
  String spendingMonthsSpanYears(
    String from,
    String fromYear,
    String to,
    String toYear,
  ) {
    return '$from $fromYear – $to $toYear';
  }

  @override
  String spendingDatesSpan(String from, String to) {
    return '$from – $to';
  }

  @override
  String get spendingFrom => 'From';

  @override
  String get spendingTo => 'To';

  @override
  String spendingSpentIn(String span) {
    return 'Spent in $span';
  }

  @override
  String spendingNothing(String span) {
    return 'Nothing was spent in $span.';
  }

  @override
  String get spendingLoose => 'Not yet in a category';

  @override
  String get spendingAll => 'All spending';

  @override
  String spendingOnIn(String category, String span) {
    return 'Spent on $category in $span';
  }

  @override
  String spendingAssigned(String amount, String span) {
    return '$amount was assigned to it in $span.';
  }

  @override
  String spendingShowRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show the $count rows',
      one: 'Show the row',
    );
    return '$_temp0';
  }

  @override
  String get spendingWhere => 'Where it went';

  @override
  String get spendingNoPayee => 'No payee';

  @override
  String spendingBeganNote(String date) {
    return 'The budget began on $date. Spending before then isn\'t counted here.';
  }

  @override
  String get spendingCardPayments => 'Payments on cards and loans';

  @override
  String get spendingFromSavings => 'Spent from savings';

  @override
  String get spendingViewBars => 'Bars';

  @override
  String get spendingViewPie => 'Pie';

  @override
  String spendingEverythingElse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Everything else: $count more',
      one: 'Everything else: 1 more',
    );
    return '$_temp0';
  }

  @override
  String spendingEveryoneElse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Everyone else: $count more',
      one: 'Everyone else: 1 more',
    );
    return '$_temp0';
  }

  @override
  String get spendingViewTime => 'Over time';

  @override
  String spendingAverageMonth(String amount) {
    return '$amount a month on average';
  }

  @override
  String spendingAverageWeek(String amount) {
    return '$amount a week on average';
  }

  @override
  String planRecurringToSetAsidePay(String amount, String date) {
    return '$amount still to set aside before your $date paycheck';
  }

  @override
  String planRecurringToSetAsideMonth(String amount, String month) {
    return '$amount still to set aside in $month';
  }

  @override
  String get accountMoveMenu => 'Move to budget…';

  @override
  String accountMoveTitle(String account, String budget) {
    return 'Move $account to $budget?';
  }

  @override
  String accountMoveRows(int rows, String budget, String from) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other:
          'Its $rows rows go with it: from now on they count in $budget\'s Budget, each in the month it was spent, and no longer in $from\'s.',
      one:
          'Its 1 row goes with it: from now on it counts in $budget\'s Budget, in the month it was spent, and no longer in $from\'s.',
      zero:
          'It has no rows yet. From now on it is $budget\'s, and its spending counts there.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveFiled(String budget, String names) {
    return 'In $budget they go under its own $names.';
  }

  @override
  String accountMoveMade(String budget, String names, String from) {
    return '$budget gets new categories for them: $names. What $from assigned to its own stays there.';
  }

  @override
  String accountMoveRepaid(
    int count,
    String names,
    String account,
    String payer,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names are paid from $account. From now on $payer pays them.',
      one: '$names is paid from $account. From now on $payer pays it.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveRepaidNone(
    int count,
    String names,
    String account,
    String from,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$names are paid from $account. $from has no other account in their currency, so they are paid from none until you pick one in their Edit.',
      one:
          '$names is paid from $account. $from has no other account in its currency, so it is paid from none until you pick one in its Edit.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveAction(String budget) {
    return 'Move to $budget';
  }

  @override
  String accountMoved(String account, String budget) {
    return '$account moved to $budget';
  }

  @override
  String accountMoveCategoryAmount(String name, String amount) {
    return '$name ($amount)';
  }

  @override
  String accountMoveBefore(
    int rows,
    String amount,
    String budget,
    String date,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other:
          '$rows of its rows, $amount, are from before $budget began on $date, so they count in neither budget.',
      one:
          '1 of its rows, $amount, is from before $budget began on $date, so it counts in neither budget.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveStartEarlier(String budget, String date) {
    return 'Start $budget on $date instead, so they count there';
  }

  @override
  String accountMoveIncome(String amount, String budget, String from) {
    return '$amount it received as Income counts in $budget from now on, not in $from.';
  }

  @override
  String accountMovePay(int count, String account, String budget, String from) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'The $count paychecks set up to come into $account go with it: from now on they are $budget\'s income, not $from\'s.',
      one:
          'The paycheck set up to come into $account goes with it: from now on it is $budget\'s income, not $from\'s.',
    );
    return '$_temp0';
  }

  @override
  String accountMovePayNoneLeft(String from) {
    return '$from will have no paychecks left to budget by.';
  }

  @override
  String accountMovePayFollowers(int count, String names, String budget) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$names are set to come on that payday, which will be $budget\'s.',
      one: '$names is set to come on that payday, which will be $budget\'s.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveHadDown(String budget, String amount) {
    return '$budget\'s Had before the budget goes down by $amount, which this account held when $budget began.';
  }

  @override
  String accountMoveHadUp(String budget, String amount) {
    return '$budget\'s Had before the budget goes up by $amount, which this account held when $budget began.';
  }

  @override
  String accountMoveHadTyped(String budget, String had, String amount) {
    return '$budget\'s Had before the budget stays $had, as typed in Settings, though this account held $amount when $budget began. Change it in Settings, under Budget, if it should.';
  }

  @override
  String accountMovePaymentsUnder(
    int count,
    String amount,
    String from,
    String category,
    String budget,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count payments into it from $from\'s accounts, $amount, are spent under $category in $from, and are money in for $budget.',
      one:
          '1 payment into it from $from\'s accounts, $amount, is spent under $category in $from, and is money in for $budget.',
    );
    return '$_temp0';
  }

  @override
  String accountMovePaymentsLoose(
    int count,
    String amount,
    String from,
    String budget,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count payments into it from $from\'s accounts, $amount, become money $from spent, with no category until you pick one on each row, and money in for $budget.',
      one:
          '1 payment into it from $from\'s accounts, $amount, becomes money $from spent, with no category until you pick one on its row, and money in for $budget.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveBetween(
    int count,
    String amount,
    String budget,
    String from,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count transfers from it into $from\'s accounts, $amount, become money $budget spent, with no category until you pick one, and Income in $from.',
      one:
          '1 transfer from it into $from\'s accounts, $amount, becomes money $budget spent, with no category until you pick one, and Income in $from.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveRecurringWith(
    String category,
    String budget,
    String account,
  ) {
    return 'Move $category\'s recurring payment to $budget too, still paid from $account';
  }

  @override
  String get rowsBulkActions => 'Bulk actions';

  @override
  String rowsBulkActionsCount(int count) {
    return 'Bulk actions ($count)';
  }

  @override
  String rowsBulkMarkCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mark $count transactions cleared',
      one: 'Mark 1 transaction cleared',
    );
    return '$_temp0';
  }

  @override
  String rowsBulkMarkUncleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mark $count transactions uncleared',
      one: 'Mark 1 transaction uncleared',
    );
    return '$_temp0';
  }

  @override
  String rowsBulkCategorize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Categorize $count transactions…',
      one: 'Categorize 1 transaction…',
    );
    return '$_temp0';
  }

  @override
  String rowsBulkMoveTo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move $count transactions to…',
      one: 'Move 1 transaction to…',
    );
    return '$_temp0';
  }

  @override
  String rowsBulkDelete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count transactions',
      one: 'Delete 1 transaction',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions deleted',
      one: '1 transaction deleted',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions marked cleared',
      one: '1 transaction marked cleared',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkUncleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions marked uncleared',
      one: '1 transaction marked uncleared',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkFiled(int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions filed under $category',
      one: '1 transaction filed under $category',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkMoved(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions moved to $account',
      one: '1 transaction moved to $account',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkKeptReconciled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reconciled transactions kept',
      one: '1 reconciled transaction kept',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkKeptSplits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count splits and transfers left as they were',
      one: '1 split or transfer left as it was',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkCouldntMove(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count couldn’t move',
      one: '1 couldn’t move',
    );
    return '$_temp0';
  }

  @override
  String ledgerBulkKeptOpening(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count taken out of an opening balance kept: delete each on its own',
      one: '1 taken out of an opening balance kept: delete it on its own',
    );
    return '$_temp0';
  }

  @override
  String get rowsDeleteLocked => 'Delete…';

  @override
  String ledgerDeleteLockedTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String ledgerDeleteTakesBack(
    int count,
    String name,
    String first,
    String dates,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$name is part of the statement you reconciled on $first. Deleting it undoes the reconciliations of $dates, since each later one builds on it, and you’ll need to reconcile those $count statements again.',
      one:
          '$name is part of the statement you reconciled on $first. Deleting it undoes that reconciliation, and you’ll need to reconcile the statement again.',
    );
    return '$_temp0';
  }

  @override
  String ledgerDeleteLockedAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete and undo $count reconciliations',
      one: 'Delete and undo the reconciliation',
    );
    return '$_temp0';
  }

  @override
  String get entryMoneyOut => 'Money out';

  @override
  String get entryMoneyIn => 'Money in';

  @override
  String planRailSpendAtOnce(String amount) {
    return 'Spending −$amount, all at once';
  }

  @override
  String planRailFunds(String amount) {
    return 'Money put aside −$amount, all at once';
  }

  @override
  String get planWorstAtOnce => 'Spend what\'s left today';

  @override
  String planWorstAtOnceMonth(String names, String amount) {
    return '$names: $amount today, then each month\'s whole amount on its 1st.';
  }

  @override
  String planWorstAtOncePay(String names, String amount) {
    return '$names: $amount today, then each pay period\'s whole amount on its first day.';
  }

  @override
  String forecastPutAside(String amount, String names) {
    return '$amount of the money in this forecast is put aside for later: $names.';
  }

  @override
  String forecastPutAsideMore(String amount, String names, String account) {
    return '$amount is put aside for later in $names, more than $account holds today. If the money is in another account, change “Account paid from”.';
  }

  @override
  String forecastPutAsideNoAccount(String amount, String name) {
    return '$amount is put aside in $name. To show which account holds that money, choose “Account paid from” in $name.';
  }

  @override
  String get planWorstFunds => 'Count the money put aside as spent today';

  @override
  String planWorstFundsSay(String names, String amount) {
    return '$names: $amount.';
  }

  @override
  String planNamesMore(String names, int count) {
    return '$names and $count more';
  }

  @override
  String planWorstShort(String amount, String date) {
    return 'Short $amount on $date if you spend it all today.';
  }

  @override
  String get planBandName => 'Spending';

  @override
  String get planForecastWhatBandAtOnce =>
      'The shaded band is the budget’s money that is spent each month, all of what’s left going out at once.';

  @override
  String planBandCardTitle(String date) {
    return 'Spending, before $date';
  }

  @override
  String get planWorstDone => 'Done';

  @override
  String planRunsOutIfSpent(String date) {
    return 'Runs out on $date if spent now';
  }

  @override
  String get planRunsOutTodayIfSpent => 'Runs out today if spent now';

  @override
  String planWorstShortFunds(String amount, String date) {
    return 'Short $amount on $date if the money put aside is spent today.';
  }

  @override
  String phoneMoveNeedsGets(String need, String amount) {
    return 'needs $need, a tap moves $amount';
  }

  @override
  String phoneMoveTapFrom(String amount) {
    return 'Tap where the $amount comes from';
  }

  @override
  String phoneMoveTapTo(String amount) {
    return 'Tap where the $amount goes';
  }

  @override
  String goalLeftToSpend(String form, String amount, String name, String last) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': '$amount left to spend on $name this year',
      'years': '$amount left to spend on $name $last',
      'other': '$amount left to spend on $name for $last',
    });
    return '$_temp0';
  }

  @override
  String goalDoneSpending(String form, String name, String last) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': 'I\'m done spending on $name this year',
      'years': 'I\'m done spending on $name $last',
      'other': 'I\'m done spending on $name for $last',
    });
    return '$_temp0';
  }

  @override
  String goalStillExpected(
    String form,
    String account,
    String amount,
    String name,
    String last,
  ) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year':
          '$account’s forecast still expects you to spend $amount more on $name this year.',
      'years':
          '$account’s forecast still expects you to spend $amount more on $name $last.',
      'other':
          '$account’s forecast still expects you to spend $amount more on $name for $last.',
    });
    return '$_temp0';
  }

  @override
  String goalDoneSpendingUndo(
    String form,
    String account,
    String amount,
    String name,
    String last,
  ) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year':
          '$account’s forecast stopped expecting you to spend $amount more on $name this year',
      'years':
          '$account’s forecast stopped expecting you to spend $amount more on $name $last',
      'other':
          '$account’s forecast stopped expecting you to spend $amount more on $name for $last',
    });
    return '$_temp0';
  }

  @override
  String goalMoveTitle(String form, String name, String last, String next) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': 'Move what\'s left from $name this year to $name next year?',
      'years': 'Move what\'s left from $name $last to $name $next?',
      'other': 'Move what\'s left from $name for $last to $name for $next?',
    });
    return '$_temp0';
  }

  @override
  String goalMoveBody(
    String form,
    String amount,
    String name,
    String last,
    String next,
    String ready,
    String whole,
  ) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year':
          'The $amount left from $name this year will count toward $name next year, which will then have $ready of $whole ready.',
      'years':
          'The $amount left from $name $last will count toward $name $next, which will then have $ready of $whole ready.',
      'other':
          'The $amount left from $name for $last will count toward $name for $next, which will then have $ready of $whole ready.',
    });
    return '$_temp0';
  }

  @override
  String goalMoveNeedsMonth(
    String form,
    String name,
    String next,
    String now,
    String was,
  ) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': '$name next year will need $now a month instead of $was.',
      'years': '$name $next will need $now a month instead of $was.',
      'other': '$name for $next will need $now a month instead of $was.',
    });
    return '$_temp0';
  }

  @override
  String goalMoveNeedsPay(
    String form,
    String name,
    String next,
    String now,
    String was,
  ) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': '$name next year will need $now a paycheck instead of $was.',
      'years': '$name $next will need $now a paycheck instead of $was.',
      'other': '$name for $next will need $now a paycheck instead of $was.',
    });
    return '$_temp0';
  }

  @override
  String goalMoveButton(String form, String amount, String name, String next) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': 'Move $amount to $name next year',
      'years': 'Move $amount to $name $next',
      'other': 'Move $amount to $name for $next',
    });
    return '$_temp0';
  }

  @override
  String goalLeftMovedUndo(
    String form,
    String amount,
    String name,
    String next,
  ) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': 'Moved $amount to $name next year',
      'years': 'Moved $amount to $name $next',
      'other': 'Moved $amount to $name for $next',
    });
    return '$_temp0';
  }

  @override
  String goalRanOver(
    String form,
    String name,
    String amount,
    String last,
    String next,
  ) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year':
          '$name this year ran $amount over, so $amount came out of $name next year.',
      'years':
          '$name $last ran $amount over, so $amount came out of $name $next.',
      'other':
          '$name for $last ran $amount over, so $amount came out of $name for $next.',
    });
    return '$_temp0';
  }

  @override
  String goalWasMonth(String now, String was) {
    return '$now a month · was $was';
  }

  @override
  String goalWasPay(String now, String was) {
    return '$now a paycheck · was $was';
  }

  @override
  String get settingsProgramsTitle => 'Programs on this computer';

  @override
  String get settingsProgramsSwitch =>
      'Take in changes from programs on this computer';

  @override
  String get settingsProgramsNote =>
      'A program that has your recovery key can ask BetterBudget to make a change, such as adding a category or skipping a bill. Each change comes in with Undo, and nothing leaves this computer.';

  @override
  String programChangesIn(String program) {
    return 'Changes from $program are in.';
  }

  @override
  String programChangesUndo(String program) {
    return 'Changes from $program';
  }

  @override
  String programChangesFailed(String program) {
    return 'Changes from $program didn’t go in, so nothing changed.';
  }

  @override
  String get programWrongKey =>
      'A program’s changes don’t open with this ledger’s key, so nothing changed.';

  @override
  String programNothingNew(String program) {
    return 'Changes from $program were in the budget already, so nothing changed.';
  }

  @override
  String get programClosedHalfway =>
      'BetterBudget closed while it was taking in a program’s changes, so some of them may be in the budget. Check the budget before sending them again.';

  @override
  String programPartlyIn(String program) {
    return 'Changes from $program didn’t all go in, and some couldn’t be taken back. Undo takes back the ones that are in.';
  }

  @override
  String planRailGoals(String amount) {
    return 'Savings goals −$amount';
  }

  @override
  String planGoalToSpend(String date) {
    return 'savings goal, to spend from $date';
  }

  @override
  String get planGoalStill => 'savings goal, still to spend';

  @override
  String planGoalToSpendCard(String date) {
    return 'Savings goal, to spend from $date';
  }

  @override
  String get planGoalStillCard => 'Savings goal, still to spend';

  @override
  String planReadyByNote(String name) {
    return 'The day you start spending on $name.';
  }

  @override
  String get planReadyByNoteNoName => 'The day you start spending this money.';

  @override
  String planGoalPaidFromHint(
    String account,
    String amount,
    String date,
    String name,
  ) {
    return '$account’s forecast takes $amount out on $date, less each purchase you enter in $name.';
  }

  @override
  String planGoalPaidFromHintNoName(
    String account,
    String amount,
    String date,
  ) {
    return '$account’s forecast takes $amount out on $date, less each purchase you enter in this category.';
  }

  @override
  String planGoalPaidFromHintNone(String account) {
    return 'Enter the amount and the date, and $account’s forecast takes the amount out on that date.';
  }

  @override
  String planGoalPaidFromHintOwed(
    String account,
    String amount,
    String date,
    String name,
  ) {
    return '$account’s forecast adds $amount to what is owed on $date, less each purchase you enter in $name.';
  }

  @override
  String planGoalPaidFromHintOwedNoName(
    String account,
    String amount,
    String date,
  ) {
    return '$account’s forecast adds $amount to what is owed on $date, less each purchase you enter in this category.';
  }

  @override
  String forecastRunsOutTag(String date) {
    return 'Runs out $date';
  }

  @override
  String get barsToday => 'Working Balance today';

  @override
  String barsLeftOn(String date) {
    return 'Left on $date';
  }

  @override
  String barsSpending(String names) {
    return 'Spending: $names';
  }

  @override
  String barsLate(String name, String amount, String date) {
    return '$name, $amount, was due on $date. It isn’t counted until you confirm that it arrived.';
  }

  @override
  String get barsAddPay => 'Add your regular income';

  @override
  String get barsWarnHow =>
      'A bar below this amount turns amber, and the sidebar names the day.';

  @override
  String barsWallet(String name) {
    return 'Cash for $name';
  }

  @override
  String barsCard(String name) {
    return 'Spending on $name';
  }

  @override
  String barsNeedsPay(String name, String date) {
    return '$name on $date can only be paid after that day’s income arrives.';
  }

  @override
  String get budgetAvailable => 'Available';

  @override
  String get budgetSetAsideSoFar => 'Set aside so far';

  @override
  String get budgetSavedSoFar => 'Saved so far';

  @override
  String budgetOverspentBy(String amount) {
    return '$amount overspent';
  }

  @override
  String budgetAssignMore(String amount) {
    return 'Assign an additional $amount to be on track';
  }

  @override
  String budgetAssignButton(String amount) {
    return 'Assign $amount';
  }

  @override
  String budgetAssignOnly(String amount) {
    return 'Only $amount is left to assign';
  }

  @override
  String get budgetAssignNone => 'Nothing is left to assign';

  @override
  String budgetAssignUpTo(String amount) {
    return 'You can assign $amount of it without over-allocating';
  }

  @override
  String budgetCoverSays(String zero) {
    return 'Covers what was overspent. $zero is still left to assign.';
  }

  @override
  String get budgetCoverSaysOver => 'Covers what was overspent.';

  @override
  String budgetAssignAfterSpent(String amount) {
    return 'Only $amount is left to assign after what was already spent';
  }

  @override
  String get budgetAssignNoneAfterSpent =>
      'Nothing is left to assign after what was already spent';

  @override
  String budgetCarriedIn(String amount, String date) {
    return 'Includes $amount from before $date';
  }

  @override
  String budgetCarriedShort(String amount, String date) {
    return '$amount of overspending from before $date is taken off';
  }

  @override
  String budgetStarted(String amount) {
    return 'started $amount';
  }

  @override
  String phoneAssignedOf(String amount, String asked) {
    return '$amount of $asked assigned';
  }

  @override
  String phoneAssignedAmount(String amount) {
    return '$amount assigned';
  }

  @override
  String phoneGoalBy(String date) {
    return 'By $date';
  }

  @override
  String get barsTitle => 'Projected Balance*';

  @override
  String get barsNote =>
      '*Based on budgeted spending. Assumes all “As needed” money is spent.';

  @override
  String barsAheadMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String get barsAheadYear => '1 year';

  @override
  String get barsAheadCustom => 'Custom date…';

  @override
  String barsAheadUntil(String date) {
    return 'Until $date';
  }

  @override
  String barsLeftOnAmount(String date, String amount) {
    return 'Left on $date: $amount';
  }

  @override
  String barsLowestIn(String month, String amount) {
    return 'Lowest in $month: $amount';
  }

  @override
  String get barsBack => 'Back to transactions';

  @override
  String barsOwed(String name) {
    return 'Owed on $name';
  }

  @override
  String barsPutAside(String names) {
    return 'Put aside for later: $names';
  }

  @override
  String barsFromPutAside(String names) {
    return 'From money put aside: $names';
  }
}
