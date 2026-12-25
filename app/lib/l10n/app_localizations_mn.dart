// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Mongolian (`mn`).
class WordsMn extends Words {
  WordsMn([String locale = 'mn']) : super(locale);

  @override
  String get languageTitle => 'Хэл';

  @override
  String get languageSameAsMac => 'Энэ Mac-тай адил';

  @override
  String get languageSameAsWindows => 'Windows-той адил';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageMongolian => 'Монгол';

  @override
  String languageShowingNow(String language, String system) {
    return 'Одоо $language · $system солигдоход дагаж солигдоно';
  }

  @override
  String languageUndoLabel(String choice) {
    return 'Хэл: $choice';
  }

  @override
  String get dateFormatTitle => 'Огнооны хэлбэр';

  @override
  String dateFormatUndoLabel(String choice) {
    return 'Огнооны хэлбэр: $choice';
  }

  @override
  String get theMac => 'Mac';

  @override
  String get windowsName => 'Windows';

  @override
  String dayMonth(String date, int monthNumber, int dayNumber) {
    return '$monthNumber-р сарын $dayNumber';
  }

  @override
  String dayMonthYear(
    String date,
    String year,
    int monthNumber,
    int dayNumber,
  ) {
    return '$year оны $monthNumber-р сарын $dayNumber';
  }

  @override
  String dayNamedMonth(
    String month,
    String year,
    int monthNumber,
    int dayNumber,
  ) {
    return '$year оны $monthNumber-р сарын $dayNumber';
  }

  @override
  String calendarMonth(String month, String year, int monthNumber) {
    return '$year оны $monthNumber-р сар';
  }

  @override
  String get monthNames =>
      '1-р сар|2-р сар|3-р сар|4-р сар|5-р сар|6-р сар|7-р сар|8-р сар|9-р сар|10-р сар|11-р сар|12-р сар';

  @override
  String get today => 'Өнөөдөр';

  @override
  String get yesterday => 'Өчигдөр';

  @override
  String get ledgerStartEmpty => 'Хоосноос эхлэх';

  @override
  String ledgerAdded(String name) {
    return '$name нэмэгдлээ';
  }

  @override
  String ledgerOpeningCountsIt(String amount, String date) {
    return 'эхний үлдэгдлийн өдөр эсвэл түүнээс өмнөх огноотой тул эхний үлдэгдэлд ($date, $amount) аль хэдийн орсон';
  }

  @override
  String ledgerOpeningOfCountsIt(String account, String amount, String date) {
    return '$account дансны эхний үлдэгдлийн өдөр эсвэл түүнээс өмнөх огноотой тул тэр үлдэгдэлд ($date, $amount) аль хэдийн орсон';
  }

  @override
  String get ledgerTakeOutOfBothOpenings =>
      'Хоёр дансны эхний үлдэгдлээс хасах';

  @override
  String ledgerOpeningOfNow(String account, String amount, String date) {
    return '$account дансны эхний үлдэгдэл одоо $amount, огноо: $date';
  }

  @override
  String get ledgerOpeningTookIt => 'энэ нь эхний үлдэгдлээс хасагдсан байсан';

  @override
  String ledgerOpeningOfTookIt(String account) {
    return 'энэ нь $account дансны эхний үлдэгдлээс хасагдсан байсан';
  }

  @override
  String get ledgerCorrectBothOpenings => 'Хоёр дансны эхний үлдэгдлийг засах';

  @override
  String ledgerOpeningBackTo(String amount) {
    return 'Эхний үлдэгдлийг буцааж $amount болгох';
  }

  @override
  String ledgerMakeOpening(String amount) {
    return 'Эхний үлдэгдлийг $amount болгох';
  }

  @override
  String ledgerMoreRowsFiled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'өөр $count мөр ангиллаа',
    );
    return '$_temp0';
  }

  @override
  String rowsAdjustOwedUpAndLock(String amount) {
    return 'Өрөнд $amount нэмээд түгжих';
  }

  @override
  String rowsAdjustOwedDownAndLock(String amount) {
    return 'Өрөөс $amount хасаад түгжих';
  }

  @override
  String get ledgerTakeOutOfOpening => 'Эхний үлдэгдлээс хасах';

  @override
  String ledgerOpeningNow(String amount, String date) {
    return 'Эхний үлдэгдэл одоо $amount, огноо: $date';
  }

  @override
  String ledgerAddedTo(String name, String account) {
    return '$account дансанд $name нэмэгдлээ';
  }

  @override
  String ledgerNewCategory(String name) {
    return 'шинэ ангилал “$name”';
  }

  @override
  String ledgerScheduledFor(String date) {
    return 'товлосон огноо: $date';
  }

  @override
  String get ledgerNotInThisView => 'энэ жагсаалтад харагдахгүй';

  @override
  String ledgerScheduledToast(String date) {
    return 'Товлосон огноо: $date · бүртгэх хүртэл үлдэгдэлд орохгүй';
  }

  @override
  String get ledgerCouldntSave => 'Тэр өөрчлөлтийг хадгалж чадсангүй';

  @override
  String ledgerCouldntSaveBecause(String reason) {
    return 'Хадгалж чадсангүй: $reason';
  }

  @override
  String get ledgerShowDetails => 'Дэлгэрэнгүйг харуулах';

  @override
  String get ledgerHideDetails => 'Дэлгэрэнгүйг нуух';

  @override
  String ledgerUndoNewerFirst(String shortcut) {
    return 'Эхлээд сүүлийн өөрчлөлтүүдийг буцаана уу · $shortcut';
  }

  @override
  String get ledgerNothingToUndo => 'Буцаах зүйл алга';

  @override
  String get ledgerNothingToRedo => 'Дахин хийх зүйл алга';

  @override
  String ledgerCouldntUndo(String action) {
    return 'Буцааж чадсангүй: “$action” · дараа нь өөрчлөгдсөн';
  }

  @override
  String ledgerCouldntRedo(String action) {
    return 'Дахин хийж чадсангүй: “$action” · дараа нь өөрчлөгдсөн';
  }

  @override
  String ledgerUndone(String action) {
    return 'Буцаалаа · $action';
  }

  @override
  String ledgerRedone(String action) {
    return 'Дахин хийлээ · $action';
  }

  @override
  String get ledgerUndo => 'Буцаах';

  @override
  String get ledgerSaveOrDiscard =>
      'Эхлээд нээлттэй мөрөө хадгалах эсвэл болиулна уу';

  @override
  String ledgerConfirmed(String name) {
    return '$name бүртгэгдлээ';
  }

  @override
  String ledgerConfirmedAmount(String when, String name, String amount) {
    String _temp0 = intl.Intl.selectLogic(when, {
      'early': '$name эрт бүртгэгдлээ · $amount',
      'other': '$name бүртгэгдлээ · $amount',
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
      'early': '$name эрт бүртгэгдлээ · $amount, төлөвлөсөн $planned',
      'other': '$name бүртгэгдлээ · $amount, төлөвлөсөн $planned',
    });
    return '$_temp0';
  }

  @override
  String ledgerStillOwed(String amount, String date) {
    return 'үлдсэн $amount орох ёстой · $date';
  }

  @override
  String ledgerPostedToday(String date) {
    return 'өнөөдрийн огноогоор оруулсан, $date';
  }

  @override
  String ledgerPostedOn(String date) {
    return 'оруулсан огноо: $date';
  }

  @override
  String ledgerUnderEstimate(String amount) {
    return 'тооцоолсноос $amount бага · Төсөв хуудсанд бууруулж болно';
  }

  @override
  String ledgerEdited(String name) {
    return '$name засагдлаа';
  }

  @override
  String ledgerMovedToFuture(String date) {
    return 'Огноо $date болсон · одоо товлосон, бүртгэх хүртэл үлдэгдэлд орохгүй';
  }

  @override
  String get ledgerChangesSaved => 'Өөрчлөлт хадгалагдлаа';

  @override
  String ledgerTypeADate(String example) {
    return 'Огноог $example хэлбэрээр бичнэ үү';
  }

  @override
  String get ledgerStatementAfterToday =>
      'Хуулгын огноо өнөөдрөөс хойш байж болохгүй';

  @override
  String ledgerAlreadyReconciled(String date) {
    return '$date хүртэл аль хэдийн тулгасан';
  }

  @override
  String get ledgerClearedRowsChanged =>
      'Баталгаажсан мөрүүд өөрчлөгдсөн · зөрүүг дахин шалгана уу';

  @override
  String ledgerReconciledThrough(String account, String date) {
    return '$account: $date хүртэл тулгалаа';
  }

  @override
  String ledgerLocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр түгжигдлээ',
    );
    return '$_temp0';
  }

  @override
  String ledgerAdjustmentAdded(String amount) {
    return '$amount залруулга нэмэгдлээ';
  }

  @override
  String ledgerReconcileUndone(String date) {
    return '$date өдрийн тулгалтыг буцаалаа';
  }

  @override
  String ledgerBackToCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр баталгаажсан төлөвт буцлаа',
    );
    return '$_temp0';
  }

  @override
  String ledgerMarkedCleared(String name) {
    return '$name баталгаажсан гэж тэмдэглэлээ';
  }

  @override
  String ledgerMarkedUncleared(String name) {
    return '$name хүлээгдэж буй гэж тэмдэглэлээ';
  }

  @override
  String ledgerCantDeleteTransfer(String account) {
    return 'Устгах боломжгүй · энэ шилжүүлгийг $account дансанд тулгасан';
  }

  @override
  String get ledgerCantUnclearReconciled =>
      'Хүлээгдэж буй болгох боломжгүй · банкны хуулгатай тулгасан';

  @override
  String get ledgerCantDeleteReconciled =>
      'Устгах боломжгүй · банкны хуулгатай тулгасан';

  @override
  String ledgerDeleted(String name) {
    return '$name устгагдлаа';
  }

  @override
  String ledgerCantMove(String reason) {
    return 'Зөөх боломжгүй · $reason';
  }

  @override
  String get ledgerCouldntMove => 'Зөөж чадсангүй';

  @override
  String ledgerMovedTo(String name, String account) {
    return '$name $account данс руу зөөгдлөө';
  }

  @override
  String get ledgerShowMoved => 'Харах';

  @override
  String ledgerTransferToMovedTo(String payee, String account) {
    return '$payee данс руу хийсэн шилжүүлэг $account данс руу зөөгдлөө';
  }

  @override
  String ledgerTransferFromMovedTo(String payee, String account) {
    return '$payee данснаас ирсэн шилжүүлэг $account данс руу зөөгдлөө';
  }

  @override
  String get ledgerUnclearedThere => 'тэнд баталгаажих хүртэл хүлээгдэж буй';

  @override
  String get ledgerAddBankAccountFirst => 'Эхлээд банкны данс нэмнэ үү';

  @override
  String get ledgerPayStopped => 'Тогтмол орлого зогслоо';

  @override
  String get ledgerPayStoppedToast =>
      'Энэ орлогыг тооцохоо больсон · өнгөрсөн орлого орох өдрүүд хэвээр үлдэнэ';

  @override
  String ledgerPayStoppedMoved(int count, String how) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Энэ орлогыг тооцохоо больсон · $count ангилал одоо $how',
      one: 'Энэ орлогыг тооцохоо больсон · 1 ангилал одоо $how',
    );
    return '$_temp0';
  }

  @override
  String get ledgerPaySaved => 'Тогтмол орлого хадгалагдлаа';

  @override
  String ledgerPaySavedNext(String date) {
    return 'Тогтмол орлого хадгалагдлаа · дараагийн орлого орох өдөр $date';
  }

  @override
  String get ledgerNoRegularPay => 'Тогтмол орлогогүй';

  @override
  String get ledgerAskingForPayAgain => 'Тогтмол орлогыг дахин асууна';

  @override
  String get ledgerNoRegularPayToast =>
      'Тогтмол орлогогүй · апп үүнийг асуухгүй · Төсөв хуудасны Орлого хэсгээс өөрчилнө';

  @override
  String get ledgerAskForPayAgainToast =>
      'Төсөөлөл таны тогтмол орлогыг дахин асууна';

  @override
  String get ledgerBudgetByMonth => 'Төсвийг сараар харуулав';

  @override
  String ledgerBudgetByPayPeriod(String name) {
    return 'Төсвийг орлогын үеэр харуулав · $name';
  }

  @override
  String get ledgerAppearanceTitle => 'Харагдах байдал';

  @override
  String get ledgerAppearanceLight => 'Цайвар';

  @override
  String get ledgerAppearanceDark => 'Бараан';

  @override
  String ledgerAppearanceUndoLabel(String choice) {
    return 'Харагдах байдал: $choice';
  }

  @override
  String ledgerShowingLightNow(String system) {
    return 'Одоо цайвар · $system солигдоход дагаж солигдоно';
  }

  @override
  String ledgerShowingDarkNow(String system) {
    return 'Одоо бараан · $system солигдоход дагаж солигдоно';
  }

  @override
  String get ledgerAllAccounts => 'Бүх данс';

  @override
  String ledgerCategoryChip(String name) {
    return 'Ангилал: $name';
  }

  @override
  String ledgerPayeeRowsChip(String payee, String category) {
    return '«$payee»: $category биш ангилалтай мөрүүд';
  }

  @override
  String get ledgerAdd => 'Гүйлгээ гараар нэмэх';

  @override
  String ledgerFilterRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр',
    );
    return '$_temp0';
  }

  @override
  String ledgerFilterTotal(String kind, String amount) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'received': '$amount орсон',
      'paidBack': '$amount буцааж төлсөн',
      'refunded': '$amount буцаан авсан',
      'other': '$amount зарцуулсан',
    });
    return '$_temp0';
  }

  @override
  String ledgerFilterTotalSince(String kind, String amount, String date) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'received': '$date өдрөөс хойш $amount орсон',
      'paidBack': '$date өдрөөс хойш $amount буцааж төлсөн',
      'refunded': '$date өдрөөс хойш $amount буцаан авсан',
      'other': '$date өдрөөс хойш $amount зарцуулсан',
    });
    return '$_temp0';
  }

  @override
  String ledgerFilterScheduled(int count) {
    return '$count товлосон';
  }

  @override
  String get ledgerCouldntAddAccount => 'Данс нэмж чадсангүй';

  @override
  String get ledgerCouldntKeepRate =>
      'Хүүг хадгалж чадсангүй. Данс нэмэгдсэн; хүүг Хуримтлалын 2-р алхамд оруулна уу.';

  @override
  String get ledgerCouldntSaveBalance => 'Үлдэгдлийг хадгалж чадсангүй';

  @override
  String get ledgerCouldntChangeAccount => 'Дансыг өөрчилж чадсангүй';

  @override
  String get ledgerCouldntChangePay => 'Тогтмол орлогыг өөрчилж чадсангүй';

  @override
  String get ledgerCouldntChangeBudgetPeriod =>
      'Төсвийн үеийг өөрчилж чадсангүй';

  @override
  String get ledgerCouldntChangeCategory => 'Ангиллыг өөрчилж чадсангүй';

  @override
  String ledgerRenamed(String old, String name) {
    return 'Нэр солилоо: $old → $name';
  }

  @override
  String ledgerIsNowCardOrLoan(String name) {
    return '$name одоо карт эсвэл зээл';
  }

  @override
  String ledgerIsNowBankAccount(String name) {
    return '$name одоо банкны данс';
  }

  @override
  String get ledgerOpeningBalanceFlipped =>
      'эхний үлдэгдэл нь мөн эсрэгээр солигдлоо';

  @override
  String ledgerArchiveTitle(String name) {
    return '$name дансыг архивлах уу?';
  }

  @override
  String ledgerArchiveAction(String name) {
    return '$name дансыг архивлах';
  }

  @override
  String ledgerArchived(String name) {
    return '$name архивлагдлаа';
  }

  @override
  String ledgerBackInSidebar(String name) {
    return '$name хажуугийн цэсэнд буцаж орлоо';
  }

  @override
  String ledgerAccountArchivedToast(String name) {
    return '$name архивлагдлаа · Тохиргооноос буцааж болно';
  }

  @override
  String ledgerDeleteTitle(String name) {
    return '$name дансыг устгах уу?';
  }

  @override
  String ledgerDeleteAction(String name) {
    return '$name дансыг устгах';
  }

  @override
  String ledgerAlreadyCategory(String name) {
    return '$name нэртэй ангилал аль хэдийн байна';
  }

  @override
  String ledgerBackInMenus(String name) {
    return '$name цэсэнд буцаж орлоо';
  }

  @override
  String ledgerCategoryArchivedToast(String name) {
    return '$name архивлагдлаа · мөрүүд нь хэвээр; шинэ мөрөнд сонгох боломжгүй';
  }

  @override
  String ledgerMergedInto(String name, String target) {
    return '$name ангиллыг $target ангилал руу нэгтгэлээ';
  }

  @override
  String ledgerRowsMoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр зөөгдлөө',
    );
    return '$_temp0';
  }

  @override
  String ledgerDeletedRowsMovedTo(String name, int count, String target) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр',
    );
    return '$name устгагдлаа · $_temp0 $target ангилал руу зөөгдлөө';
  }

  @override
  String get ledgerBackUpButton => 'Нөөцлөх';

  @override
  String get ledgerCouldntOpenSaveDialog => 'Хадгалах цонхыг нээж чадсангүй';

  @override
  String get ledgerCouldntBackUp =>
      'Нөөцөлж чадсангүй · дискэнд зай байгаа эсэхийг шалгаад дахин оролдоно уу';

  @override
  String ledgerBackedUp(String file) {
    return 'Нөөцөллөө · $file';
  }

  @override
  String get ledgerBackupFileType => 'BetterBudget нөөц хуулбар';

  @override
  String get ledgerChoose => 'Сонгох';

  @override
  String get ledgerCouldntOpenFileDialog => 'Файл сонгох цонхыг нээж чадсангүй';

  @override
  String get ledgerCouldntReadBackup => 'Тэр нөөц хуулбарыг уншиж чадсангүй';

  @override
  String get ledgerCouldntRestore => 'Сэргээж чадсангүй · юу ч өөрчлөгдөөгүй';

  @override
  String ledgerRestoredFrom(String date) {
    return '$date өдрийн хуулбарыг сэргээлээ';
  }

  @override
  String get ledgerWhatYouHadIsSaved => 'өмнөх өгөгдөл тань хадгалагдсан';

  @override
  String ledgerArchivedName(String name) {
    return '$name (архивласан)';
  }

  @override
  String get ledgerCouldntStartNewLedger =>
      'Шинэ дэвтэр эхлүүлж чадсангүй · юу ч өөрчлөгдөөгүй';

  @override
  String get ledgerNewLedgerStarted => 'Шинэ дэвтэр эхэллээ';

  @override
  String get ledgerEverythingErased =>
      'Бүгдийг устгалаа · өмнөх өгөгдөл тань нөөц хуулбарт хадгалагдсан';

  @override
  String ledgerCouldntOpenLedger(String error) {
    return 'Дэвтрийг нээж чадсангүй: $error';
  }

  @override
  String get ledgerGroupAccounts => 'Данс';

  @override
  String get ledgerGroupCashBank => 'Бэлэн мөнгө ба банк';

  @override
  String get ledgerGroupBank => 'Банк';

  @override
  String get ledgerGroupCash => 'Бэлэн мөнгө';

  @override
  String get ledgerGroupCredit => 'Карт, зээл';

  @override
  String get ledgerSectionLedger => 'Дэвтэр';

  @override
  String get ledgerSectionBudget => 'Төсөв';

  @override
  String get ledgerSectionSavings => 'Хуримтлал';

  @override
  String get ledgerNetWorth => 'Цэвэр хөрөнгө';

  @override
  String ledgerInclArchived(String amount) {
    return 'үүнээс $amount архивласан дансанд';
  }

  @override
  String ledgerLastCopiedElsewhere(int days) {
    return 'Сүүлд $days хоногийн өмнө нөөцөлсөн';
  }

  @override
  String get ledgerNeverCopiedElsewhere => 'Хараахан нөөцлөөгүй';

  @override
  String get ledgerCopiedElsewhere => 'Нөөцөлсөн';

  @override
  String get ledgerCopiedElsewhereNever =>
      'Хараахан үгүй · “Нөөцлөх…” өөр диск рүү хуулбар хадгална';

  @override
  String get ledgerDailyCopyFailing => 'Өдөр бүрийн хуулбар хийгдэхгүй байна';

  @override
  String get ledgerSettings => 'Тохиргоо';

  @override
  String get reportProblem => 'Санал хүсэлт илгээх…';

  @override
  String get reportProblemFailed =>
      'Хөтөч нээгдсэнгүй. Маягт lls.mn/mn/contact хаягт байна.';

  @override
  String get detailsCopy => 'Хуулах';

  @override
  String get detailsCopied => 'Хуулсан';

  @override
  String get recentProblemsTitle => 'Сүүлийн асуудлууд';

  @override
  String get recentProblemsNote =>
      'Зөвхөн энэ компьютерт хадгалагдана. Бидэнд мэдэгдэхийн тулд «Бүгдийг хуулах»-ыг дараад, «Санал хүсэлт илгээх…»-ийн нээх маягтад буулгана уу.';

  @override
  String get phoneRecentProblemsNote =>
      'Зөвхөн энэ утсанд хадгалагдана. Бидэнд илгээхийн тулд «Бүгдийг хуулах»-ыг дараад «Санал хүсэлт илгээх…»-ийг дарж, нээгдсэн маягтад буулгана уу.';

  @override
  String get recentProblemsCopyAll => 'Бүгдийг хуулах';

  @override
  String recentProblemsMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Өмнөх $count асуудал «Бүгдийг хуулах»-д багтсан.',
    );
    return '$_temp0';
  }

  @override
  String get phoneProblemFolderLost => 'Өмнө сонгосон хавтсыг олсонгүй';

  @override
  String phoneNotKeptFull(String what) {
    String _temp0 = intl.Intl.selectLogic(what, {
      'count': 'Утасны санах ой дүүрсэн тул энэ тооллогыг хадгалсангүй. Аппыг хаалгүйгээр утсандаа зай гаргаад дахин оролдоно уу.',
      'category': 'Утасны санах ой дүүрсэн тул энэ ангиллыг хадгалсангүй. Аппыг хаалгүйгээр утсандаа зай гаргаад дахин оролдоно уу.',
      'undo': 'Утасны санах ой дүүрсэн тул буцааж чадсангүй, гүйлгээ хадгалагдсан хэвээр байна. Аппыг хаалгүйгээр утсандаа зай гаргаад дахин оролдоно уу.',
      'removal': 'Утасны санах ой дүүрсэн тул устгаж чадсангүй. Аппыг хаалгүйгээр утсандаа зай гаргаад дахин оролдоно уу.',
      'other': 'Утасны санах ой дүүрсэн тул энэ гүйлгээг хадгалсангүй. Аппыг хаалгүйгээр утсандаа зай гаргаад «Хадгалах»-ыг дахин дарна уу.',
    });
    return '$_temp0';
  }

  @override
  String phoneNotKept(String what) {
    String _temp0 = intl.Intl.selectLogic(what, {
      'count': 'Утас өөрчлөлтийг бичиж чадаагүй тул энэ тооллогыг хадгалсангүй. Дахин оролдоно уу.',
      'category': 'Утас өөрчлөлтийг бичиж чадаагүй тул энэ ангиллыг хадгалсангүй. Дахин оролдоно уу.',
      'undo': 'Утас өөрчлөлтийг бичиж чадаагүй тул буцааж чадсангүй, гүйлгээ хадгалагдсан хэвээр байна. Дахин оролдоно уу.',
      'removal': 'Утас өөрчлөлтийг бичиж чадаагүй тул устгаж чадсангүй. Дахин оролдоно уу.',
      'other': 'Утас өөрчлөлтийг бичиж чадаагүй тул энэ гүйлгээг хадгалсангүй. «Хадгалах»-ыг дахин дарна уу.',
    });
    return '$_temp0';
  }

  @override
  String get phoneProblemNotKept =>
      'Энэ утасны гүйлгээнүүдийг утсанд хадгалж чадсангүй. Апп нээлттэй байх үед хагас минут тутам дахин оролдоно.';

  @override
  String get problemCouldntUndo => 'Өөрчлөлтийг буцааж чадсангүй';

  @override
  String get problemCouldntRedo => 'Өөрчлөлтийг дахин хийж чадсангүй';

  @override
  String get ledgerBackupsTitle => 'Нөөц хуулбар';

  @override
  String get ledgerDailyCopy => 'Өдрийн хуулбар';

  @override
  String ledgerTimeAt(String day, String time) {
    return '$day $time';
  }

  @override
  String ledgerDailyCopyFailingSince(String when) {
    return 'Хийгдэхгүй байна · сүүлийн хуулбар: $when. Дискэнд зай байгаа эсэхийг шалгаад өөр диск рүү нөөцлөнө үү.';
  }

  @override
  String get ledgerDailyCopyFailingNone =>
      'Хийгдэхгүй байна. Дискэнд зай байгаа эсэхийг шалгаад өөр диск рүү нөөцлөнө үү.';

  @override
  String get ledgerDailyCopyNone =>
      'Одоогоор алга · апп нээлттэй өдөр бүр нэгийг хийнэ';

  @override
  String ledgerDailyCopyWhen(String when) {
    return '$when · энэ компьютер дээр';
  }

  @override
  String get ledgerKept => 'Хадгалагдана';

  @override
  String get ledgerKeptWhich =>
      'Сүүлийн 14, мөн нэг жилийн турш сар бүрийн эхнийх';

  @override
  String get ledgerBackUpTo => 'Нөөцлөх…';

  @override
  String get ledgerRestoreFrom => 'Нөөцөөс сэргээх…';

  @override
  String get ledgerBackupsNote =>
      'Өдөр бүрийн хуулбарууд энэ компьютер дээр байдаг тул компьютер алга болох, эвдэрвэл тус болохгүй: үе үе өөр диск эсвэл USB флаш руу нөөцлөөрэй. Сэргээхээс өмнө одоо байгаа өгөгдлийг тань хадгалах ба Буцаах нь түүнийг эргүүлж авчирна.';

  @override
  String get ledgerSecurityTitle => 'Аюулгүй байдал';

  @override
  String get ledgerSecurityKeySaved =>
      'Таны дэвтэр болон нөөц хуулбаруудыг шифрлэсэн. Сэргээх түлхүүр тань тэдгээрийг өөр компьютер дээр нээнэ, гэхдээ энэ компьютерээ алдвал зөвхөн гадагш хадгалсан хуулбарууд (Нөөцлөх…) л үлдэнэ. BetterBudget түлхүүрийн хуулбарыг хадгалдаггүй.';

  @override
  String get ledgerSecurityKeyNotSaved =>
      'Таны дэвтэр болон нөөц хуулбаруудыг шифрлэсэн. Сэргээх түлхүүрийг харуулах үед хадгалаагүй, хуулаагүй бөгөөд BetterBudget түүний хуулбарыг хадгалдаггүй: энэ компьютер алга болбол тэдгээрийг нээх боломжгүй.';

  @override
  String get ledgerCheckRecoveryKey => 'Сэргээх түлхүүрээ шалгах…';

  @override
  String get ledgerStartOverTitle => 'Шинээр эхлэх';

  @override
  String get ledgerStartOverNote =>
      'Энэ нь дэвтрийн бүх данс, гүйлгээг устгаж, та хоосноос эхэлнэ. Ангиллууд үлдэх эсэхийг та сонгоно. Одоо байгаа өгөгдөл тань эхлээд нөөц хуулбарт хадгалагдах ба Буцаах нь түүнийг эргүүлж авчирна.';

  @override
  String settingsVersion(String version, String build) {
    return 'Хувилбар $version ($build)';
  }

  @override
  String get settingsCredit =>
      'Төсөв хуудсыг зохион байгуулахад Cynthia G. Loveland тусалсан.';

  @override
  String get ledgerEraseAndStartOverButton => 'Бүгдийг устгаж шинээр эхлэх…';

  @override
  String get ledgerRestoreTitle => 'Энэ нөөц хуулбарыг сэргээх үү?';

  @override
  String get ledgerBackupFrom => 'Хуулбарын огноо';

  @override
  String get ledgerItHolds => 'Агуулга';

  @override
  String get ledgerHereNow => 'Одоо энд';

  @override
  String ledgerCounts(int transactions, int accounts) {
    String _temp0 = intl.Intl.pluralLogic(
      transactions,
      locale: localeName,
      other: '$transactions гүйлгээ',
    );
    String _temp1 = intl.Intl.pluralLogic(
      accounts,
      locale: localeName,
      other: '$accounts данс',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get ledgerRestoreNote =>
      'Энд байгаа бүх зүйлийг нөөц хуулбараар солино. Одоо байгаа өгөгдөл тань эхлээд хадгалагдах ба Буцаах нь түүнийг эргүүлж авчирна.';

  @override
  String get ledgerCancel => 'Болих';

  @override
  String get ledgerRestore => 'Сэргээх';

  @override
  String ledgerOwed(String amount) {
    return '$amount өр';
  }

  @override
  String get ledgerYourPay => 'Таны тогтмол орлого';

  @override
  String ledgerReconciles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count тулгалт',
    );
    return '$_temp0';
  }

  @override
  String get ledgerPayees => 'Харилцагчид';

  @override
  String get ledgerBudgetSavingsSettings => 'Төсөв ба Хуримтлалын тохиргоо';

  @override
  String ledgerMoreAccounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'өөр $count данс',
    );
    return '+ $_temp0';
  }

  @override
  String ledgerTransactionCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count гүйлгээ',
    );
    return '$_temp0';
  }

  @override
  String get ledgerEraseTitle => 'Бүгдийг устгаж шинээр эхлэх үү?';

  @override
  String get ledgerAllOfThisErased => 'Эдгээр бүгд устна:';

  @override
  String get ledgerStartWithNothing =>
      'Та апп-д ямар ч данс, мөнгөгүйгээр эхэлнэ.';

  @override
  String ledgerYourCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангилал',
    );
    return 'Таны $_temp0';
  }

  @override
  String get ledgerKeepThemEmpty => 'Хоосон үлдээх';

  @override
  String get ledgerEraseThemToo => 'Тэдгээрийг мөн устгах';

  @override
  String get ledgerKeptNoRows =>
      'Мөргүйгээр үлдэж, жинхэнэ данснуудад тань бэлэн байна.';

  @override
  String get ledgerAddCategoriesAgain =>
      'Ангиллуудаа Төсөв хуудсанд дахин нэмнэ.';

  @override
  String get ledgerEraseNote =>
      'Одоо байгаа өгөгдөл тань эхлээд нөөц хуулбарт хадгалагдана. Буцаах эсвэл дараа нь «Нөөцөөс сэргээх…» түүнийг эргүүлж авчирна.';

  @override
  String get ledgerEraseEverything => 'Бүгдийг устгах';

  @override
  String get ledgerSearchHint => 'Харилцагч, тэмдэглэл, дүн';

  @override
  String ledgerPeriodChip(String period, String start, String end) {
    return '$period · $start–$end';
  }

  @override
  String get ledgerDbReconciled =>
      'Тулгасан · огноо, дүн нь банкны хуулгатай таарсан';

  @override
  String get ledgerDbOwnAccount =>
      'Данснаас яг тэр данс руу нь шилжүүлэх боломжгүй';

  @override
  String get ledgerDbFutureConfirm => 'Ирээдүйн огноогоор бүртгэх боломжгүй';

  @override
  String get ledgerDbOpeningStays =>
      'Эхний үлдэгдэл, залруулгыг зөөх боломжгүй';

  @override
  String get ledgerDbAlreadyThere => 'Энэ гүйлгээ тэр дансанд аль хэдийн бий';

  @override
  String get ledgerDbNotInAccount => 'Энэ дансанд байхгүй';

  @override
  String get ledgerDbNotAnAccount => 'Данс биш';

  @override
  String get ledgerDbSplitNotEditable =>
      'Хуваасан гүйлгээний ангиллуудыг өөрийнх нь хэсэгт засна';

  @override
  String get ledgerDbChangedSince => 'Дараа нь өөрчлөгдсөн';

  @override
  String get ledgerDbStillHasRows =>
      'Энэ ангилалд гүйлгээ байна · хаашаа шилжүүлэхийг сонгоно уу';

  @override
  String get ledgerDbNotSingleCategory => 'Нэг ангилалтай гүйлгээ биш';

  @override
  String get ledgerDbPayIsIn => 'Тогтмол орлого бол орж ирэх мөнгө';

  @override
  String get ledgerDbNotCategory => 'Ангилал биш';

  @override
  String get ledgerDbSameCategory => 'Ижил ангилал';

  @override
  String get ledgerDbAccountDeleted => 'Тэр дансыг устгасан';

  @override
  String get ledgerDbNeverReconciled => 'Тулгаж байгаагүй';

  @override
  String planNotClearedYet(int count) {
    return '$count хүлээгдэж буй';
  }

  @override
  String get planWorking => 'Үлдэгдэл';

  @override
  String get planWorkingBalance => 'Үлдэгдэл';

  @override
  String get planAccountBalance => 'Дансны үлдэгдэл';

  @override
  String get planUnclearedTransactions => 'Хүлээгдэж буй гүйлгээ';

  @override
  String get planOwed => 'Өр';

  @override
  String get planNeverReconciled => 'Тулгаж байгаагүй';

  @override
  String planLastReconciled(String date) {
    return 'Сүүлд тулгасан: $date';
  }

  @override
  String get planReconcile => 'Тулгах';

  @override
  String planLateSeveral(String amount, int count) {
    return '+$amount орлого, $count нь ирээгүй';
  }

  @override
  String planLateToday(String amount) {
    return '+$amount орлого, өнөөдөр орох ёстой';
  }

  @override
  String planLateDays(String amount, int days) {
    return '+$amount орлого, $days хоног хоцорсон';
  }

  @override
  String get planLateNotCounted => ' · тооцоогүй';

  @override
  String get planNotCounted =>
      'Тооцоогүй: төлбөрүүд гарсны дараа орж ирж болзошгүй.';

  @override
  String get planNothingScheduled => 'Товлосон зүйл алга';

  @override
  String planCreditAfter(String amount, String date) {
    return '$date гэхэд $amount илүү төлөлттэй';
  }

  @override
  String planOwedAfterDate(String amount, String date) {
    return '$date гэхэд $amount өртэй';
  }

  @override
  String planCardCharges(int charges, String chargeTotal, String date) {
    return '$date хүртэл $charges зарлага · $chargeTotal';
  }

  @override
  String planCardPayments(int payments, String paymentTotal, String date) {
    return '$date хүртэл $payments төлөлт · $paymentTotal';
  }

  @override
  String planCardChargesPayments(
    int charges,
    String chargeTotal,
    int payments,
    String paymentTotal,
    String date,
  ) {
    return '$date хүртэл $charges зарлага · $chargeTotal · $payments төлөлт · $paymentTotal';
  }

  @override
  String get planCardNothing => 'Дараагийн 30 хоногт зарлага, төлөлт алга';

  @override
  String get planBelowZeroNow => 'Одоо хасахад орсон';

  @override
  String planBelowZeroShort(String amount) {
    return 'Одоо хасахад орсон · $amount хүртэл дутна';
  }

  @override
  String planBelowZeroUnless(String amount) {
    return 'Өнөөдөр орох $amount ирэхгүй бол одоо хасахад орно';
  }

  @override
  String planRunsOutUnless(String date, String amount) {
    return 'Өнөөдөр орох $amount ирэхгүй бол $date гэхэд мөнгө дуусна';
  }

  @override
  String planRunsOut(String date, String amount) {
    return 'Мөнгө дуусах өдөр: $date · $amount хүртэл дутна';
  }

  @override
  String planRunsOutBy(String date, String amount) {
    return 'Мөнгө дуусах өдөр: $date · $amount дутна';
  }

  @override
  String get planExpected => 'хүлээгдэж буй';

  @override
  String planOfThemExpected(int count) {
    return '$count нь хүлээгдэж буй';
  }

  @override
  String get planRunsOutToday => 'Мөнгө өнөөдөр дуусна';

  @override
  String planRunsOutTodayBy(String amount) {
    return 'Мөнгө өнөөдөр дуусна · $amount дутна';
  }

  @override
  String planRunsOutZero(String date) {
    return 'Мөнгө дуусах өдөр: $date';
  }

  @override
  String planShortAhead(String end, String date, String amount) {
    return '$end өдрөөс хойш мөнгө дуусах өдөр: $date · $amount дутна';
  }

  @override
  String planShortAheadZero(String end, String date) {
    return '$end өдрөөс хойш мөнгө дуусах өдөр: $date';
  }

  @override
  String get planSpanNextPay => 'Дараагийн цалин';

  @override
  String get planSpanTwoPays => 'Хоёр цалин';

  @override
  String planSpanDays(int count) {
    return '$count хоног';
  }

  @override
  String planSpanMonths(int count) {
    return '$count сар';
  }

  @override
  String get planSpanYear => '1 жил';

  @override
  String get planSpanCustom => 'Өөрөө тохируулах…';

  @override
  String get planSpanCustomTip => 'Төсөөлөл дуусах өдрийг сонгоно уу.';

  @override
  String get planForecastWhatLabel => 'Төсөөлөл гэж юу вэ';

  @override
  String get planForecastWhatOne =>
      'Төсөөлөл нь төсвөө баримталбал ойрын хугацаанд таны санхүү ямар байхыг харуулна.';

  @override
  String get planForecastWhatTwo =>
      'Товлосон нэхэмжлэх, орлогыг цагийн шулуун дээр байрлуулна.';

  @override
  String get planForecastWhatThree => 'Өнөөдрийн ажлын үлдэгдлээс эхэлнэ.';

  @override
  String get planForecastWhatBand =>
      'Сүүдэрлэсэн хэсэг нь төсвийн сар бүр зарцуулах мөнгө бөгөөд өдрүүдэд хуваагдана.';

  @override
  String get planForecastWhatFour =>
      'Дээрх товчнуудаар хэр хол харахыг өөрчилж болно.';

  @override
  String get planForecastWhatZoom =>
      'Графикийн дээгүүр чирж, тэр өдрүүдийг ойроос харна.';

  @override
  String forecastZoomedDays(String from, String to) {
    return '$from–$to';
  }

  @override
  String get forecastZoomOut => 'Бүгдийг харах';

  @override
  String forecastWarnUnder(String amount) {
    return 'Доод хэмжээ: $amount';
  }

  @override
  String get forecastWarnUnderNone => 'Доод хэмжээ…';

  @override
  String forecastWarnUnderAsk(String account) {
    return '$account дансны үлдэгдэл доорх дүнгээс доош орохоос өмнө сануул:';
  }

  @override
  String get forecastWarnUnderHow =>
      'Энэ дүнгээс бага үлдэх багана шар өнгөтэй болж, Данс хуудас тэр өдрийг хэлнэ.';

  @override
  String get forecastWarnUnderWrong => 'Дүн бичнэ үү, жишээ нь 500,000.';

  @override
  String get forecastWarnUnderOff => 'Анхааруулгыг унтраах';

  @override
  String forecastWarnUnderSet(String account, String amount) {
    return 'Анхааруулга тавилаа: $account, $amount-аас доош';
  }

  @override
  String forecastWarnUnderCleared(String account) {
    return '$account: анхааруулгыг унтраалаа';
  }

  @override
  String forecastUnderOn(String amount, String date) {
    return '$amount-аас доош: $date';
  }

  @override
  String forecastUnderOnTip(String date, String balance, String amount) {
    return '$date өдөр үлдэгдэл таны тавьсан $amount-аас $balance-аар доош орно.';
  }

  @override
  String forecastUnderToday(String amount) {
    return 'Өнөөдөр $amount-аас доош орно';
  }

  @override
  String planRailOut(String amount) {
    return 'Зарлага −$amount';
  }

  @override
  String planRailMoveOut(String amount) {
    return 'Шилжүүлэг −$amount';
  }

  @override
  String planRailMoveIn(String amount) {
    return 'Шилжүүлэг +$amount';
  }

  @override
  String planRailBills(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нэхэмжлэх −$amount',
      one: '1 нэхэмжлэх −$amount',
    );
    return '$_temp0';
  }

  @override
  String planBandLabel(String amount) {
    return '$amount зарцуулах';
  }

  @override
  String planRailSpend(String amount) {
    return 'Зарцуулах −$amount';
  }

  @override
  String planRailIn(String amount) {
    return 'Орлого +$amount';
  }

  @override
  String planLowest(String amount, String date) {
    return 'Доод үлдэгдэл $amount · $date';
  }

  @override
  String get planLowestWord => 'Хамгийн бага';

  @override
  String get planMineName => 'Өнөөдөр байгаа мөнгө';

  @override
  String get planToComeName => 'Өнөөдрөөс хойш орох мөнгө';

  @override
  String get planMineGone => 'Өнөөдрийн мөнгө дуусна';

  @override
  String planMineGoneOn(String date) {
    return 'Өнөөдрийн мөнгө дуусна: $date';
  }

  @override
  String planMineLeft(String amount) {
    return 'Өнөөдөр байгаагаас $amount';
  }

  @override
  String planToComeLeft(String amount) {
    return 'Өнөөдрөөс хойш орохоос $amount';
  }

  @override
  String get planForecast => 'Төсөөлөл';

  @override
  String get planTodaysBalance => 'Өнөөдрийн үлдэгдэл';

  @override
  String get planExpectedIncome => 'Хүлээгдэж буй орлого';

  @override
  String get planNothingBudgeted => 'Төсвөө бөглөхөд төсөөлөл энд гарна.';

  @override
  String planUntilPaycheck(String date) {
    return 'Орлого орох өдөр $date хүртэл';
  }

  @override
  String planLowestToday(String amount) {
    return 'Доод үлдэгдэл $amount · өнөөдөр';
  }

  @override
  String planChartPay(String amount) {
    return '+$amount орлого';
  }

  @override
  String planLowestAfterPay(String amount, String date) {
    return 'Доод үлдэгдэл $amount · $date, орлого орсны дараа';
  }

  @override
  String get planNoBillsOrIncome => 'Дараагийн 30 хоногт төлбөр, орлого алга';

  @override
  String planNoBillsBefore(String date) {
    return '$date хүртэл төлбөр алга';
  }

  @override
  String planInBefore(String amount, String date) {
    return '$date хүртэл +$amount орно';
  }

  @override
  String planBillsBefore(int count, String amount, String date) {
    return '$date хүртэл $count төлбөр · $amount';
  }

  @override
  String planBillsBeforeIn(
    int count,
    String amount,
    String date,
    String inAmount,
  ) {
    return '$date хүртэл $count төлбөр · $amount · +$inAmount орно';
  }

  @override
  String get planNext30Days => 'Дараагийн 30 хоног';

  @override
  String planNextDays(int count) {
    return 'Дараагийн $count хоног';
  }

  @override
  String get planNext6Months => 'Дараагийн 6 сар';

  @override
  String get planNextYear => 'Дараагийн 12 сар';

  @override
  String get planSpanTip => 'Төсөөлөл хэр хол харахыг сонгоно';

  @override
  String get planAddPay => ' · орлого орох өдөр алга · Тогтмол орлогоо нэмэх →';

  @override
  String planUntilDate(String date) {
    return '$date хүртэл';
  }

  @override
  String get planBalanceAfter => 'Үлдэх дүн';

  @override
  String get planOwedAfter => 'Үлдэх өр';

  @override
  String planTransferTo(String account) {
    return '$account данс руу';
  }

  @override
  String planTransferFrom(String account) {
    return '$account данснаас';
  }

  @override
  String planAtLeastEstimate(String category) {
    return '$category · багадаа, ойролцоогоор';
  }

  @override
  String get planBudget => 'Төсөв';

  @override
  String get planAddCategory => 'Ангилал нэмэх';

  @override
  String get setupAddPayTip =>
      'Тогтмол орлогоо тохируулах: хэд, хэр давтамжтай, аль данс руу орохыг';

  @override
  String planIncomeToCome(String received, String toCome) {
    return 'Энэ үед $received орсон, цаашид орох: $toCome';
  }

  @override
  String planIncomeReceived(String received) {
    return 'Энэ үед $received орсон';
  }

  @override
  String get planIncomeTab => 'Орлого';

  @override
  String planPayInto(String amounts, String account) {
    return '$amounts · данс: $account';
  }

  @override
  String planPayIntoNext(String amounts, String account, String date) {
    return '$amounts · данс: $account · дараагийн $date';
  }

  @override
  String get planSpending => 'Зарлага';

  @override
  String planShowArchived(int count) {
    return 'Архивласныг харуулах ($count)';
  }

  @override
  String planHideArchived(int count) {
    return 'Архивласныг нуух ($count)';
  }

  @override
  String get phoneEditUnsaved =>
      'Архивлах эсвэл устгавал энэ хуудсанд хийсэн өөрчлөлт хадгалагдахгүй.';

  @override
  String get planShowInMenus => 'Цэсэнд харуулах';

  @override
  String get planPaydayNoRegular => 'Тогтмол орлогогүй';

  @override
  String get planPaydayNotSetUp => 'Тогтмол орлого тохируулаагүй';

  @override
  String planMorePay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'өөр $count',
    );
    return ' · $_temp0';
  }

  @override
  String get planRaiseSplit =>
      'Сүүлийн 6 удаа бүгд тооцоолсон дүнгээс 5%-иас их орсон · нэмэх үү?';

  @override
  String planRaiseLowest(String amount) {
    return 'Сүүлийн 6 удаагийн доод дүн $amount · тооцоолсон дүнг нэмэх үү?';
  }

  @override
  String planLastTwoLess(String amount) {
    return 'Сүүлийн 2 удаа $amount орсон, төлөвлөснөөс бага · шинэчлэх үү?';
  }

  @override
  String planLastTwoMore(String amount) {
    return 'Сүүлийн 2 удаа $amount орсон · дүнг шинэчлэх үү?';
  }

  @override
  String planPaydayPay(String pay) {
    return 'Тогтмол орлого: $pay';
  }

  @override
  String planPaydayPayNext(String pay, String date) {
    return 'Тогтмол орлого: $pay · дараагийн $date';
  }

  @override
  String get planNoRows => 'гүйлгээ алга';

  @override
  String planUsageRows(int count) {
    return '$count гүйлгээ';
  }

  @override
  String planUsageRowsLast(int count, String date) {
    return '$count гүйлгээ · сүүлд $date';
  }

  @override
  String planUsageScheduled(int count) {
    return '$count товлосон';
  }

  @override
  String get planShowTheseRows => 'Эдгээр гүйлгээг харуулах';

  @override
  String get planArchive => 'Архивлах';

  @override
  String get planDeleteMenu => 'Устгах…';

  @override
  String get planCategoryName => 'Ангиллын нэр';

  @override
  String get planCancel => 'Болих';

  @override
  String get planAdd => 'Нэмэх';

  @override
  String get planAddAnother => 'Өөр нэгийг нэмэх';

  @override
  String planNewAdded(String names) {
    return 'Нэмэгдсэн: $names';
  }

  @override
  String get planEnterName => 'Нэр бичнэ үү';

  @override
  String planNameIsCategory(String name) {
    return '$name ангилал аль хэдийн байна. Нэмэх дарахад түүнийг нээнэ.';
  }

  @override
  String planNameIsCategoryInRow(String name) {
    return '$name ангилал аль хэдийн байна. Нэмэх дарахад энэ мөрөнд оруулна.';
  }

  @override
  String planNameArchived(String name) {
    return '$name ангиллыг архивласан байна. Нэмэх дарахад буцааж гаргана.';
  }

  @override
  String planNameIsAccount(String name) {
    return '$name нэртэй данс аль хэдийн байна. Ангилалд өөр нэр өгнө үү.';
  }

  @override
  String get planNothingFiled => 'Энэ ангилалд одоогоор гүйлгээ алга.';

  @override
  String planRowsFiled(int count) {
    return 'Энэ ангилалд $count гүйлгээ бий. Тэдгээр нь дараах ангилал руу шилжинэ:';
  }

  @override
  String planRowsFiledScheduled(int count, int scheduled) {
    return 'Энэ ангилалд $count гүйлгээ бий, үүнээс $scheduled нь товлосон. Тэдгээр нь дараах ангилал руу шилжинэ:';
  }

  @override
  String planIntoIncome(String name) {
    return '$name бол орлого: эдгээр гүйлгээний орсон мөнгө орлогод тооцогдож, гарсан мөнгө түүнээс хасагдана.';
  }

  @override
  String planIntoIncomeScheduled(String name) {
    return '$name бол орлого: эдгээр гүйлгээний орсон мөнгө орлогод тооцогдож, гарсан мөнгө түүнээс хасагдана; товлосон орлого төсөөллийг дуусгаж болно.';
  }

  @override
  String planMergeTitle(String name, String into) {
    return '$name ангиллыг $into ангилалд нэгтгэх үү?';
  }

  @override
  String planDeleteTitle(String name) {
    return '$name ангиллыг устгах уу?';
  }

  @override
  String get planNoOtherCategory =>
      'Шилжүүлэх өөр ангилал алга. Эхлээд ангилал нэмэх хэрэгтэй.';

  @override
  String get planPickCategory => 'Ангилал сонгох';

  @override
  String planDeleteButton(String name) {
    return '$name ангиллыг устгах';
  }

  @override
  String planMergeButton(String into) {
    return '$into ангилалд нэгтгэх';
  }

  @override
  String planMoveAndDelete(String into) {
    return '$into ангилал руу шилжүүлээд устгах';
  }

  @override
  String get planSavings => 'Хуримтлал';

  @override
  String get planAllStepsDone => 'Бүх алхам биелсэн';

  @override
  String get planOneStepAtATime => 'Алхам алхмаар бэлтгэлээ хангах';

  @override
  String get planStepOneMonth => 'Аюулгүйн нөөц бүрдүүлэх';

  @override
  String get planStepConsumerDebt => 'Өрөө төлж дуусгах';

  @override
  String get planStepMoreMonths => 'Гурваас зургаан сарын хуримтлал бүрдүүлэх';

  @override
  String get planStepFuture => 'Ирээдүйдээ зориулж хуримтлуулах';

  @override
  String get planStepRetirement => 'Тэтгэврийн хуримтлал';

  @override
  String get planStepLongLoans => 'Орон сууцны зээлээ төлж дуусгах';

  @override
  String get planNow => 'Одоо';

  @override
  String get planSetAside => 'Хойшлуулсан';

  @override
  String get planSetAsideState => 'бүгд хуваарилсан';

  @override
  String planSetAsideUndo(String step) {
    return '«$step» хойшлуулсан';
  }

  @override
  String planBackInStepsUndo(String step) {
    return '«$step» алхмуудад буцаж орсон';
  }

  @override
  String get planMonthUnknown =>
      'Таны нэг сарын зардал одоохондоо тодорхойгүй. Төсвөө бөглөсний дараа тэндээс авна, эсвэл дүнгээ өөрөө оруулж болно.';

  @override
  String planMonthNoSpending(int days) {
    return 'Сүүлийн $days хоногт зарлага алга. Сард хэдийг зарцуулдгаа оруулаарай.';
  }

  @override
  String planMonthBudget(String amount) {
    return 'Нэг сарын зардал: $amount, төсвөөс тань';
  }

  @override
  String planMonthTyped(String amount) {
    return 'Нэг сарын зардал: $amount, таны оруулсан дүн';
  }

  @override
  String planMonthAverage3(String amount, String loans) {
    String _temp0 = intl.Intl.selectLogic(loans, {
      'yes': ', зээлийн төлөлт орсон',
      'other': '',
    });
    return 'Нэг сарын зардал: $amount, сүүлийн 3 сарын дундаж$_temp0';
  }

  @override
  String planMonthAverageDays(String amount, int days, String loans) {
    String _temp0 = intl.Intl.selectLogic(loans, {
      'yes': ', зээлийн төлөлт орсон',
      'other': '',
    });
    return 'Нэг сарын зардал: $amount, сүүлийн $days хоногийн дундаж$_temp0';
  }

  @override
  String planFundOf(String fund, String target) {
    return '$fund / $target';
  }

  @override
  String planFundOfToGo(String fund, String target, String left) {
    return '$fund / $target · дахиад $left хэрэгтэй';
  }

  @override
  String planWhichAccount(String category) {
    return 'Аюулгүйн нөөц бол төсөв дэх «$category» ангилал: түүнд хуваарилаад зарцуулдаггүй мөнгө. Тусдаа хадгаламжийн дансанд байлгах нь хамгийн зөв; ийм данс нээх хүртлээ өдөр тутам зарцуулдаг дансандаа байлгаж болно.';
  }

  @override
  String get planFundCategoryName => 'Аюулгүйн нөөц';

  @override
  String planFundWhere(String there, String names, String move) {
    return '$names: $there · $move шилжүүлэх үлдсэн';
  }

  @override
  String planFundAllIn(String names) {
    return 'Бүгд $names дансанд байна';
  }

  @override
  String planFundSetPaidFrom(String category) {
    return 'Хадгаламжийн дансанд байлгаж байна уу? Төсөв хуудсан дээр «$category» ангиллын «Засах»-ыг нээж, «Төлөх данс»-ыг тэр данс болгоорой. Тэгвэл энэ алхам тийш хэдийг шилжүүлснийг харуулна.';
  }

  @override
  String planFundNotAssigned(String amount) {
    return 'Төсөвт тань ангилалд хуваарилаагүй $amount байна.';
  }

  @override
  String get planSaved => 'Хуримтлал';

  @override
  String get planBillLeftTip =>
      'Энэ төлбөрийн дараагийн төлөлтөд хойш тавьсан мөнгө.';

  @override
  String get planKeepReachable =>
      'Хэрэгтэй үедээ авч болох газар хадгалаарай. Ашигласан бол юуны өмнө буцааж нөхөөрэй.';

  @override
  String planMinimumsOn(String names) {
    return 'Нөөц бүрдэх хүртэл зөвхөн хамгийн бага төлөх дүнг нь төлөөрэй: $names.';
  }

  @override
  String get planEnoughForJobLoss =>
      'Ажилгүй болох эсвэл удаан өвдөх үед хүрэлцэх хэмжээ.';

  @override
  String get planRetirementYes => 'Та мөнгө хийж байгаа';

  @override
  String get planRetirementWhat =>
      'Цалингаасаа эсвэл өөрөө тэтгэврийн санд мөнгө хийж байна уу?';

  @override
  String get planEmployerMatch =>
      'Таны хийсэн мөнгөтэй адил дүнг ажил олгогч нэмж хийдэг бол тэр нэмэлтийг бүтэн авахуйц хэмжээгээр хийгээрэй.';

  @override
  String get planIAm => 'Хийж байна';

  @override
  String planAnswerYesUndo(String step) {
    return '$step: тийм';
  }

  @override
  String planAnswerNotYetUndo(String step) {
    return '$step: одоохондоо үгүй';
  }

  @override
  String get planNoCardsOwing => 'Өртэй карт, зээл алга';

  @override
  String planAmountOwed(String amount) {
    return '$amount өр';
  }

  @override
  String get planPayExtraGuide =>
      'Өр бүрийн доод төлбөрийг төлж, илүү мөнгөө жагсаалтын эхнийх рүү бүгдийг нь төлөөрэй. Түүнийг төлж дуусмагц төлбөрийг нь дараагийнх руу шилжүүлээрэй.';

  @override
  String get planLongNone => 'Танд байхгүй';

  @override
  String get planLongAsk => 'Танд орон сууцны зээл байгаа юу?';

  @override
  String get planLongMarkThere =>
      '«Өрөө төлж дуусгах» алхмын доорх зээлүүдийн аль нэг нь орон сууцны зээл бол тэнд тэмдэглээрэй.';

  @override
  String get planIHaveNone => 'Надад байхгүй';

  @override
  String get planPayingExtraOnThem => 'Илүү төлж байна';

  @override
  String get planNotYet => 'Одоохондоо үгүй';

  @override
  String get planNoLongLoansUndo => 'Орон сууцны зээлгүй';

  @override
  String get planPayingExtraUndo => 'Орон сууцны зээлдээ илүү төлж байна';

  @override
  String get planLoansNotYetUndo =>
      'Орон сууцны зээл: одоохондоо илүү төлөхгүй';

  @override
  String get planNotPayingExtraUndo =>
      'Орон сууцны зээлдээ илүү төлөхгүй байна';

  @override
  String get planPaidOff => 'Төлж дууссан';

  @override
  String planAmountLeft(String amount) {
    return 'Үлдэх өр: $amount';
  }

  @override
  String get planPayingExtra => 'Илүү төлж байна';

  @override
  String planNamesAnd(String names, String last) {
    return '$names болон $last';
  }

  @override
  String get planMonthBackToAverage => 'Өөрөө оруулсан сарын зардлыг хассан';

  @override
  String planMonthSet(String amount) {
    return 'Нэг сарын зардал: $amount';
  }

  @override
  String get planTypeMonth => 'Сарын зардал оруулах';

  @override
  String get planChangeMonth => 'Сарын зардлыг өөрчлөх';

  @override
  String get planTypeOwnMonth => 'Өөрөө оруулах';

  @override
  String get planMonthHint => 'Нэг сарын зардал';

  @override
  String get planSave => 'Хадгалах';

  @override
  String get planEmptyToAverage =>
      'Хоосолбол төсөв эсвэл дундаж зарлагаар тооцно';

  @override
  String planMonthsChoice(int count) {
    return '$count сар';
  }

  @override
  String planAimingFor(int count) {
    return 'Зорилго: $count сар';
  }

  @override
  String get planRoleMortgage => 'Орон сууцны зээл';

  @override
  String get planRolePaidMonthly => 'Сар бүр бүрэн төлдөг';

  @override
  String get planRoleConsumer => 'Төлж дуусгах өр';

  @override
  String planCountsAsMortgage(String account) {
    return '$account: орон сууцны зээл гэж тооцно';
  }

  @override
  String planCountsAsPaidMonthly(String account) {
    return '$account: сар бүр бүрэн төлдөг гэж тооцно';
  }

  @override
  String planCountsAsConsumer(String account) {
    return '$account: төлж дуусгах өр гэж тооцно';
  }

  @override
  String get planNothingOwed => 'өр алга';

  @override
  String planPayingExtraOn(String account) {
    return 'Илүү төлж буй: $account';
  }

  @override
  String get planPayExtraOnThis => 'Үүнд илүү төлөх';

  @override
  String get planPayExtraHere => 'Энд илүү төлнө';

  @override
  String get planRateAdd => 'Хүү оруулах';

  @override
  String planRateMonthly(String rate) {
    return 'сарын $rate%';
  }

  @override
  String planRateYearly(String rate) {
    return 'жилийн $rate%';
  }

  @override
  String get planRateTip =>
      'Энэ алхам хүүг ашиглан өр бүрийн сарын хүү болон бүгдийг хэзээ төлж дуусахыг тооцно.';

  @override
  String get planRatePerMonth => 'сарын';

  @override
  String get planRatePerYear => 'жилийн';

  @override
  String planInterestAMonth(String amount) {
    return 'сард ойролцоогоор $amount хүү';
  }

  @override
  String planRateSet(String name, String rate) {
    return '$name · хүү: $rate';
  }

  @override
  String planRateRemoved(String name) {
    return '$name · хүүг хассан';
  }

  @override
  String get planRateEmptyToRemove => 'Хоосолбол хүүг хасна';

  @override
  String planRateLooksYearly(String rate, String year) {
    return 'Сарын $rate% нь жилийн $year% болно. Банкны тань $rate% жилийн хүү бол «жилийн» гэдгийг сонгоорой.';
  }

  @override
  String planRateLooksMonthly(String rate, String month) {
    return 'Жилийн $rate% нь сарын $month% болно. Банкны тань $rate% сарын хүү бол «сарын» гэдгийг сонгоорой.';
  }

  @override
  String get setupRate => 'Хүү';

  @override
  String get setupRateHint =>
      'Хуримтлалын 2-р алхам үүгээр энэ өрийн сарын хүү болон хэзээ төлж дуусахыг тооцно.';

  @override
  String planCarried(String date) {
    return 'Таван долоо хоногийн өмнөх өр нь төлөгдөөгүй: $date өдрөөс хойш үлдэгдэл шилжиж байна. Сар бүр бүрэн төлдөг гэж тэмдэглэсэн учраас л төлж дуусгах өрөнд ороогүй.';
  }

  @override
  String get planLooksPaidInFull =>
      'Таван долоо хоногийн өмнөх өр нь төлөгдсөн. Сар бүр бүрэн төлдөг бол «Сар бүр бүрэн төлдөг» гэж тэмдэглээрэй.';

  @override
  String get planBringBack => 'Буцааж оруулах';

  @override
  String get planSetStepAside => 'Энэ алхмыг хойшлуулах';

  @override
  String get rowsNothingScheduled => 'Товлосон гүйлгээ алга';

  @override
  String rowsNextOfScheduled(int count) {
    return '$count товлосны дараагийнх';
  }

  @override
  String rowsMoreOverdue(int count) {
    return 'өөр $count нь хугацаа хэтэрсэн';
  }

  @override
  String get rowsScheduledOnly => 'товлосон';

  @override
  String get rowsNoTransactions => 'Гүйлгээ алга';

  @override
  String rowsNothingMatches(String search) {
    return '“$search” олдсонгүй';
  }

  @override
  String rowsNotReconciledThrough(String date) {
    return '$date хүртэлх, тулгаагүй';
  }

  @override
  String get rowsColumnDate => 'Огноо';

  @override
  String get rowsColumnPayee => 'Харилцагч';

  @override
  String get rowsColumnCategory => 'Ангилал';

  @override
  String get rowsColumnAmount => 'Дүн';

  @override
  String get rowsColumnBalance => 'Үлдэгдэл';

  @override
  String get rowsColumnOwed => 'Өр';

  @override
  String get rowsColumnClearedBalance => 'Баталгаажсан үлдэгдэл';

  @override
  String get rowsColumnAccount => 'Данс';

  @override
  String get rowsTabAll => 'Бүгд';

  @override
  String get rowsTabUncleared => 'Хүлээгдэж буй';

  @override
  String get rowsTabInAccountBalance => 'Дансны үлдэгдэлд орсон';

  @override
  String get rowsTabScheduled => 'Товлосон';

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
    return '$category гэж ангиллаа';
  }

  @override
  String ledgerAlwaysFile(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Дараагийн удаад санаж, өөр $count мөрийг одоо ангилах',
      zero: 'Дараагийн удаад санах',
    );
    return '$_temp0';
  }

  @override
  String ledgerRememberedBefore(String category) {
    return 'өмнө нь ангилал: $category';
  }

  @override
  String ledgerAlwaysFiled(int count, Object category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Дараа нь $category гэж ангилахаар санаж авлаа · өөр $count мөр ангиллаа',
      zero: 'Дараа нь $category гэж ангилахаар санаж авлаа',
    );
    return '$_temp0';
  }

  @override
  String rowsIncomeFrom(Object pay) {
    return 'Орлого · $pay';
  }

  @override
  String get rowsIncomePaycheck => 'Орлого · тогтмол орлого';

  @override
  String get rowsTabUncategorized => 'Ангилаагүй';

  @override
  String get rowsEdit => 'Засах';

  @override
  String get rowsCategorize => 'Ангилах';

  @override
  String get rowsMarkCleared => 'Баталгаажсан болгох';

  @override
  String get rowsMarkUncleared => 'Хүлээгдэж буй болгох';

  @override
  String get rowsMoveTo => 'Өөр данс руу';

  @override
  String get rowsDelete => 'Устгах';

  @override
  String get rowsReconciledLocked => 'Тулгасан · огноо, дүн түгжээтэй';

  @override
  String rowsReconciledOnLocked(String date) {
    return 'Тулгасан: $date · огноо, дүн түгжээтэй';
  }

  @override
  String get rowsUndoThisReconcile => 'Энэ тулгалтыг буцаах';

  @override
  String rowsReconciledOnCanChange(String date) {
    return 'Тулгасан огноо: $date · ангилал, харилцагч, тэмдэглэлийг өөрчилж болно';
  }

  @override
  String rowsReconciledOnCanChangeTransfer(String date) {
    return 'Тулгасан огноо: $date · харилцагч, тэмдэглэлийг өөрчилж болно';
  }

  @override
  String get rowsChangeLockedAmount => 'Дүнг өөрчлөх…';

  @override
  String rowsTakesBackReconciles(int count, String dates) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Хадгалахад $count тулгалт буцна: $dates. Хуулга бүрийг дахин тулгана.',
    );
    return '$_temp0';
  }

  @override
  String ledgerReconcilesTakenBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count тулгалт буцсан',
    );
    return '$_temp0';
  }

  @override
  String rowsReconciledInLocked(String account) {
    return '$account дансанд тулгасан · огноо, дүн түгжээтэй';
  }

  @override
  String rowsStatusTip(String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'uncleared': 'Хүлээгдэж буй — банкинд хараахан ороогүй, тэнд хүлээгдэж буй гэж харагдаж болно. Банкинд орсны дараа дарна.',
      'cleared': 'Баталгаажсан — банкинд орсон. Дарвал хүлээгдэж буй болно.',
      'other': 'Тулгасан — хуулгатай таарсан тул огноо, дүн нь түгжээтэй.',
    });
    return '$_temp0';
  }

  @override
  String rowsStatusTipIn(String account, String status) {
    String _temp0 = intl.Intl.selectLogic(status, {
      'uncleared':
          '$account дансанд: Хүлээгдэж буй — банкинд хараахан ороогүй, тэнд хүлээгдэж буй гэж харагдаж болно. Банкинд орсны дараа дарна.',
      'cleared':
          '$account дансанд: Баталгаажсан — банкинд орсон. Дарвал хүлээгдэж буй болно.',
      'other':
          '$account дансанд: Тулгасан — хуулгатай таарсан тул огноо, дүн нь түгжээтэй.',
    });
    return '$_temp0';
  }

  @override
  String get rowsTransferToBefore => '';

  @override
  String get rowsTransferToAfter => 'данс руу';

  @override
  String get rowsTransferFromBefore => '';

  @override
  String get rowsTransferFromAfter => 'данснаас';

  @override
  String rowsScheduledTransferTo(String account) {
    return '$account данс руу';
  }

  @override
  String rowsScheduledTransferFrom(String account) {
    return '$account данснаас';
  }

  @override
  String get rowsBankTipImported => 'Банкны файлаас оруулсан.';

  @override
  String rowsBankTipMatched(String date) {
    return 'Банкны файлд энэ гүйлгээ $date-нд байна.';
  }

  @override
  String get rowsBankTipMatchedNoDay => 'Банкны файлд энэ гүйлгээ байна.';

  @override
  String rowsBankTipOtherAmount(String amount, String date) {
    return 'Банкны файлд энэ гүйлгээ $date-нд $amount гэж байна.';
  }

  @override
  String get rowsScheduledTip => 'Товлосон — бүртгэх хүртэл үлдэгдэлд орохгүй';

  @override
  String get rowsConfirm => 'Бүртгэх';

  @override
  String rowsNewCategoryOption(String name) {
    return '+ Шинэ ангилал “$name”';
  }

  @override
  String rowsDidYouMeanTransfer(String account) {
    return '“→ $account” гэсэн үү?';
  }

  @override
  String rowsNotACategoryPickOne(String typed, String first) {
    return '“$typed” ангилал алга · $first сонгох, эсвэл + Шинэ ангилал';
  }

  @override
  String rowsNotACategoryPickTwo(String typed, String first, String second) {
    return '“$typed” ангилал алга · $first эсвэл $second сонгох, эсвэл + Шинэ ангилал';
  }

  @override
  String get rowsNewCategoryNote => 'шинэ ангилал';

  @override
  String rowsTransferFromTo(String from, String to) {
    return '$from данснаас $to данс руу';
  }

  @override
  String rowsTransferAmountFromTo(String amount, String from, String to) {
    return '$from данснаас $to данс руу $amount';
  }

  @override
  String get rowsErrorSameAccount =>
      'Тэр данс руу нь шилжүүлэх боломжгүй · өөр данс сонгоно уу';

  @override
  String rowsErrorNoAccount(String name) {
    return '“$name” данс алга';
  }

  @override
  String rowsErrorAmount(String typed) {
    return '“$typed” гэснийг дүн гэж уншиж чадсангүй';
  }

  @override
  String get rowsRemember => 'Энэ харилцагчид энэ ангиллыг санах';

  @override
  String get rowsSave => 'Хадгалах';

  @override
  String get rowsAdd => 'Нэмэх';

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
      'when': 'огноо дутуу',
      'account': 'данс дутуу',
      'payee': 'харилцагч дутуу',
      'category': 'ангилал дутуу',
      'other': 'дүн дутуу',
    });
    return '$_temp0';
  }

  @override
  String rowsEnterMissing(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'when': 'Огноо оруулна уу',
      'account': 'Данс сонгоно уу',
      'payee': 'Харилцагч оруулна уу',
      'category': 'Ангилал сонгоно уу',
      'other': 'Дүн оруулна уу',
    });
    return '$_temp0';
  }

  @override
  String rowsNeedsMore(int count) {
    return '$count зүйл дутуу';
  }

  @override
  String get rowsCancelEdit => 'Болих';

  @override
  String get rowsNewCategoryBlank => 'Шинэ ангилал';

  @override
  String get rowsSplitOption => 'Хуваах';

  @override
  String rowsSplitLeft(String amount) {
    return '$amount үлдсэн';
  }

  @override
  String phoneSplitPutOn(String amount, String category) {
    return '$amount-г $category-д оруулах';
  }

  @override
  String rowsSplitPutHere(String amount) {
    return '$amount-г энд оруулах';
  }

  @override
  String rowsSplitWhichCategory(String amount) {
    return '$amount аль ангилалд орох вэ?';
  }

  @override
  String rowsSplitTooMuch(String amount) {
    return '$amount илүү';
  }

  @override
  String rowsSplitInAll(String amount) {
    return 'Нийт $amount';
  }

  @override
  String get rowsSplitIsOut => 'Нийт дүн зарлага.';

  @override
  String get rowsSplitIsIn => 'Нийт дүн орлого.';

  @override
  String get rowsSplitMakeIn => 'Орлого болгох';

  @override
  String get rowsSplitMakeOut => 'Зарлага болгох';

  @override
  String get rowsSplitEven =>
      'Мөрүүд хоорондоо тэнцэж байгаа тул дансны үлдэгдэл өөрчлөгдөхгүй.';

  @override
  String rowsSplitSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Хуваасан · $count ангилал',
    );
    return '$_temp0';
  }

  @override
  String get rowsSplitAnother => '+ Өөр ангилал';

  @override
  String get rowsSplitRemove => 'Энэ ангиллыг хасах';

  @override
  String get rowsSplitDone => 'Дуусгах';

  @override
  String rowsErrorSplitLeft(String amount) {
    return 'Үлдсэн дүн $amount: ангилалд оруулна уу';
  }

  @override
  String rowsErrorSplitTooMuch(String amount) {
    return 'Мөрүүдийн нийлбэр нийт дүнгээс $amount илүү байна';
  }

  @override
  String rowsErrorSplitNoCategory(String amount) {
    return 'Дүн $amount: ангилал сонгоно уу';
  }

  @override
  String rowsErrorSplitUnknown(String name) {
    return '“$name” гэсэн ангилал алга';
  }

  @override
  String rowsErrorSplitTwice(String name) {
    return '“$name” өөр мөрөнд аль хэдийн байна';
  }

  @override
  String get phoneSplitTitle => 'Хуваах';

  @override
  String phoneSplitToPlace(String amount) {
    return '$amount хуваарилах';
  }

  @override
  String phoneDeleteCategoryWhole(int count, String name, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$name ангилал болон түүнийг ашигласан $count гүйлгээг устгах уу? Нийт $amount, бусад ангиллын хэсэг орно.',
    );
    return '$_temp0';
  }

  @override
  String get phoneWaitingCategoryGone =>
      'Үүний нэг ангилал компьютер дээр устгагдсан. Тэр хэсэг нь Ангилаагүй болж орно.';

  @override
  String get phoneSplitReturned => 'Буцаасан';

  @override
  String get phoneSplitSpent => 'Зарцуулсан';

  @override
  String get phoneFixing => 'Хүлээгдэж буй гүйлгээг өөрчилж байна';

  @override
  String get phoneFixingTaken =>
      'Таны компьютер энэ гүйлгээг авчихсан байна. Хадгалахад шинэ гүйлгээ болж нэмэгдэнэ.';

  @override
  String get phoneSavedAsNew =>
      'Таны компьютер эхнийхийг нь аль хэдийн авсан тул үүнийг шинэ гүйлгээ болгож хадгаллаа. Эхнийхийг компьютер дээрээ засах эсвэл устгах боломжтой.';

  @override
  String get phoneOpenWaiting =>
      'Энэ гүйлгээг нээх үү? Оруулж буй гүйлгээ тань арилна.';

  @override
  String get phoneOpen => 'Нээх';

  @override
  String get ledgerDbSplitDoesntAddUp =>
      'Хуваасан мөрүүдийн нийлбэр гүйлгээний дүнтэй таарахгүй байна';

  @override
  String get rowsReconciledTip =>
      'Тулгасан · банкны хуулгатай таарсан тул өөрчлөгдөхгүй';

  @override
  String get rowsOpeningBalanceTip =>
      'Эхний үлдэгдэл нь өөрийн дансандаа хамаарна';

  @override
  String get rowsAdjustmentTip => 'Залруулга нь өөрийн дансандаа хамаарна';

  @override
  String get rowsOtherAccountDeleted => 'Нөгөө данс нь устгагдсан';

  @override
  String get rowsOtherAccountArchived => 'Нөгөө данс нь архивлагдсан';

  @override
  String get rowsHintPayee => 'Харилцагч';

  @override
  String get rowsHintNewPayee => 'Шинэ гүйлгээ — харилцагч';

  @override
  String get rowsHintMemo => 'Тэмдэглэл';

  @override
  String get rowsHintCategory => 'Ангилал';

  @override
  String get rowsHintDate => 'Огноо';

  @override
  String get rowsHintAccount => 'Данс';

  @override
  String rowsLessThanPlanned(String amount) {
    return 'Төлөвлөснөөс $amount дутуу:';
  }

  @override
  String rowsStillOwedDue(String date) {
    return 'Үлдсэнийг хүлээнэ · $date';
  }

  @override
  String get rowsPaidInFull => 'Бүтэн орсон';

  @override
  String get rowsTurnItAround => 'Чиглэлийг эргүүлэх';

  @override
  String get rowsSwap => 'Эргүүлэх';

  @override
  String get rowsPreviousMonth => 'Өмнөх сар';

  @override
  String get rowsNextMonth => 'Дараагийн сар';

  @override
  String get rowsWeekdayInitials => 'Да|Мя|Лх|Пү|Ба|Бя|Ня';

  @override
  String get rowsAfterTodayScheduled =>
      'Өнөөдрөөс хойш · товлосон гүйлгээ болно';

  @override
  String rowsOrPressKey(String key) {
    return 'Эсвэл аль ч талбарт $key дарна';
  }

  @override
  String get rowsReconcileTitle => 'Тулгах';

  @override
  String get rowsStatementDate => 'Хуулгын огноо';

  @override
  String get rowsBankSaysYouOwe => 'Банк дахь өр';

  @override
  String get rowsBankBalance => 'Банкны үлдэгдэл';

  @override
  String get rowsNotAvailableBalance => '“Боломжит үлдэгдэл” биш';

  @override
  String get rowsClearedHere => 'Энд баталгаажсан';

  @override
  String get rowsOffBy => 'Зөрүү';

  @override
  String get rowsMatches => 'Таарч байна';

  @override
  String get rowsBankIsLower => 'Банкных бага';

  @override
  String get rowsBankIsHigher => 'Банкных их';

  @override
  String get rowsBankSaysOweLess => 'Банкны мэдээгээр өр бага';

  @override
  String get rowsBankSaysOweMore => 'Банкны мэдээгээр өр их';

  @override
  String get rowsHintClearRows =>
      'Банкинд харагдаж буй гүйлгээг баталгаажуулна уу';

  @override
  String rowsHintNotCleared(String payee, String date, String amount) {
    return '$payee ($date) $amount, баталгаажаагүй';
  }

  @override
  String rowsHintDatedAfter(String payee, String date, String amount) {
    return '$payee $amount, огноо нь $date · хуулгаас хойш';
  }

  @override
  String rowsHintClearedEarly(String payee, String date, String amount) {
    return '$payee ($date) $amount, энд баталгаажсан · банкинд хараахан ороогүй юу?';
  }

  @override
  String get rowsCancel => 'Болих';

  @override
  String rowsAdjustUpAndLock(String amount) {
    return 'Үлдэгдэлд $amount нэмээд түгжих';
  }

  @override
  String rowsAdjustDownAndLock(String amount) {
    return 'Үлдэгдлээс $amount хасаад түгжих';
  }

  @override
  String get rowsMarkReconciled => 'Тулгасан болгох';

  @override
  String rowsLockTransactions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count гүйлгээ түгжих',
    );
    return '$_temp0';
  }

  @override
  String setupOwedStill(String amount) {
    return 'Энэ дансны өр $amount хэвээр байна.';
  }

  @override
  String setupInCredit(String amount) {
    return 'Илүү төлөлт $amount: банк танд өртэй.';
  }

  @override
  String setupStillIn(String amount) {
    return 'Дансанд $amount үлдсэн байна.';
  }

  @override
  String setupOverdrawn(String amount) {
    return 'Таны дансууд $amount-өөр хэтэрсэн тул төсөв $amount дутуу эхэлнэ.';
  }

  @override
  String get setupAddAccount => 'Данс нэмэх';

  @override
  String get setupNewAccount => 'Шинэ данс';

  @override
  String get setupName => 'Нэр';

  @override
  String get setupKind => 'Төрөл';

  @override
  String get setupKindBank => 'Банкны данс';

  @override
  String get setupKindCash => 'Бэлэн мөнгө';

  @override
  String get setupKindCashHint =>
      'Таны гарт байгаа бэлэн мөнгө: түрийвч, гэрт байгаа хайрцаг. Тулгах хуулга байхгүй тул өөрсдөө үнэн байлгах хэрэгтэй — зарцуулснаа бүртгээрэй.';

  @override
  String get setupKindOwed => 'Кредит карт эсвэл зээл';

  @override
  String get setupKindOwedHint =>
      'Кредит карт, зээл эсвэл Storepay: таны өрийг банк шиг эерэг дүнгээр харуулна.';

  @override
  String get setupKindBankHint => 'Банкны харилцах эсвэл хадгаламжийн данс.';

  @override
  String get setupCancel => 'Болих';

  @override
  String get setupStartOwedToday => 'Өнөөдөр энэ дансны өр хэд вэ?';

  @override
  String get setupStartInToday => 'Өнөөдөр энэ дансны үлдэгдэл хэд вэ?';

  @override
  String setupStartOwedOn(String date) {
    return '$date өдөр энэ дансны өр хэд байсан бэ?';
  }

  @override
  String setupStartInOn(String date) {
    return '$date өдөр энэ дансны үлдэгдэл хэд байсан бэ?';
  }

  @override
  String get setupYouOwe => 'Таны өр';

  @override
  String get setupBalance => 'Үлдэгдэл';

  @override
  String get setupOn => 'Огноо';

  @override
  String setupCantRead(String text) {
    return '“$text” гэснийг дүн гэж уншиж чадсангүй';
  }

  @override
  String setupDateShouldLook(String example) {
    return 'Огноог $example хэлбэрээр бичнэ үү';
  }

  @override
  String setupStartOwedHint(Object zero) {
    return 'Ашигласан дүн, боломжит лимит биш · хоосон бол $zero-ээс эхэлнэ';
  }

  @override
  String setupStartBankHint(Object zero) {
    return 'Банкны апп, хуулга эсвэл тоолсон бэлэн мөнгөнөөс; “Боломжит үлдэгдэл” биш · хоосон бол $zero-ээс эхэлнэ';
  }

  @override
  String get setupStartImport => 'Эсвэл банкнаасаа татсан файлаа оруулах';

  @override
  String get setupStartAccount => 'Данс эхлүүлэх';

  @override
  String get setupRename => 'Нэр солих';

  @override
  String get setupToBank => 'Банкны данс болгох';

  @override
  String get setupToOwed => 'Зээлийн карт эсвэл зээл болгох';

  @override
  String get setupArchiveMenu => 'Архивлах…';

  @override
  String get setupDeleteMenu => 'Устгах…';

  @override
  String get setupClickToRename => 'Дарж нэрийг солино';

  @override
  String setupArchiveBalance(String balance) {
    return '$balance Энэ нь цэвэр хөрөнгөд тооцогдсоор байх ч данс хажуугийн цэсэнд харагдахгүй.';
  }

  @override
  String setupArchiveScheduled(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Товлосон $count мөр ($list) ямар ч төсөөлөлд харагдахгүй.',
    );
    return '$_temp0';
  }

  @override
  String setupArchiveTransfers(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Товлосон $count шилжүүлэг нөгөө дансны төсөөлөлд үлдэнэ ($list). Цуцлагдсан бол тэндээс устгана уу.',
    );
    return '$_temp0';
  }

  @override
  String get setupDeleteNoRows => 'Данс устгагдана. Өөрийн гүйлгээ байхгүй.';

  @override
  String setupDeleteRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Данс болон түүний $count гүйлгээ устгагдана.',
    );
    return '$_temp0';
  }

  @override
  String setupDeleteRowsReconciled(int count, int reconciled) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Данс болон түүний $count гүйлгээ устгагдана, үүнээс $reconciled нь тулгасан.',
    );
    return '$_temp0';
  }

  @override
  String setupWorthDown(String amount) {
    return 'Цэвэр хөрөнгө $amount буурна.';
  }

  @override
  String setupWorthUp(String amount) {
    return 'Цэвэр хөрөнгө $amount өснө.';
  }

  @override
  String setupWorthUpOwed(String amount) {
    return 'Энэ дансны өр цаашид тооцогдохгүй тул цэвэр хөрөнгө $amount өснө.';
  }

  @override
  String setupDeletePending(int count, String list) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count нь товлосон хэвээр ($list). Дараа бүртгэвэл байхгүй болсон данснаас мөнгө шилжүүлнэ; цуцлагдсан бол тэндээс устгана уу.',
      one:
          'Нэг нь товлосон хэвээр ($list). Дараа бүртгэвэл байхгүй болсон данснаас мөнгө шилжүүлнэ; цуцлагдсан бол тэндээс устгана уу.',
    );
    return '$_temp0';
  }

  @override
  String setupKeptOne(int count, String other, String label) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$other дансны $count шилжүүлэг “$label” нэрээр тэндээ үлдэнэ.',
    );
    return '$_temp0';
  }

  @override
  String setupKeptMany(String label, String list) {
    return 'Шилжүүлгүүд нь бусад дансанд “$label” нэрээр үлдэнэ: $list.';
  }

  @override
  String setupKeptOn(int count, String account) {
    return '$account: $count';
  }

  @override
  String get setupArchived => 'Архивласан данс';

  @override
  String setupAmountOwed(String amount) {
    return 'Өр $amount';
  }

  @override
  String get setupShowInSidebar => 'Хажуугийн цэсэнд харуулах';

  @override
  String get setupAllAccounts => 'Бүх данс';

  @override
  String get setupShowEveryRow => 'Бүх мөрийг харуулах · Esc';

  @override
  String get setupAmountMissing => 'Орох дүнг оруулна уу';

  @override
  String setupAmountMissingOn(String day) {
    return 'Сарын $day орох дүнг оруулна уу';
  }

  @override
  String get setupAmountMissingFirst =>
      'Эхний орлого орох өдөр орох дүнг оруулна уу';

  @override
  String get setupAmountMissingSecond =>
      'Хоёр дахь орлого орох өдөр орох дүнг оруулна уу';

  @override
  String setupOnDay(String day) {
    return 'Сарын $day';
  }

  @override
  String setupAtLeastOnDay(String day) {
    return '$day багадаа';
  }

  @override
  String get setupOnFirst => 'Эхний өдөр';

  @override
  String get setupOnSecond => 'Хоёр дахь өдөр';

  @override
  String get setupAtLeastOnFirst => 'Эхний өдөр багадаа';

  @override
  String get setupAtLeastOnSecond => 'Хоёр дахь өдөр багадаа';

  @override
  String get setupWhichTwoDays => 'Сарын аль хоёр өдөр болохыг хэлнэ үү.';

  @override
  String get setupTwoDifferentDays => 'Сарын хоёр өөр өдөр ашиглана уу.';

  @override
  String setupWhenPayday(String example) {
    return 'Орлого хэзээ ордог вэ? ($example)';
  }

  @override
  String get setupAddYourPay => 'Тогтмол орлогоо нэмэх';

  @override
  String get setupYourPay => 'Таны тогтмол орлого';

  @override
  String get setupPaidInto => 'Орох данс';

  @override
  String get setupFrom => 'Хэнээс';

  @override
  String get setupEmployerHint => 'Хаанаас ордог (заавал биш)';

  @override
  String get setupNameHint => 'Жений ажил, эсвэл тэтгэвэр';

  @override
  String get setupPayIs => 'Дүн нь';

  @override
  String get setupPaySame => 'Ихэвчлэн ижил';

  @override
  String get setupPayVaries => 'Өөрчлөгддөг';

  @override
  String get setupExpectAtLeast => 'Багадаа';

  @override
  String get setupEachPayday => 'Удаа бүр';

  @override
  String get setupSameEachPaycheck => 'Хоёр өдөр ижил дүн ирнэ';

  @override
  String get setupDifferentEachPaycheck => 'Хоёр өдөр өөр өөр дүн ирнэ';

  @override
  String setupLastPaycheck(String amount) {
    return 'Сүүлд орсон нь: $amount';
  }

  @override
  String setupLastPaychecks(int count, String lowest, String highest) {
    return 'Сүүлийн $count орлого: хамгийн бага $lowest · хамгийн их $highest';
  }

  @override
  String setupHigherThan(int above, int count) {
    return 'Таны сүүлийн $count орлогын $above нь үүнээс бага: төсөөлөл бодит орж ирэхээс их харагдаж магадгүй.';
  }

  @override
  String setupOnDaysField(String first, String second) {
    return 'Сар бүрийн $first, $second-нд';
  }

  @override
  String get setupDaysMeet =>
      'Богино сард хоёр өдөр хоёулаа сарын сүүлийн өдөрт таарна: тэр сард орлого хоёр биш, нэг удаа орно.';

  @override
  String get setupOnWeekend => 'Амралтын өдөр';

  @override
  String get setupMonth => 'Сараар';

  @override
  String setupPaydaysAYear(int count) {
    return 'Жилд $count удаа орно, тиймээс зарим сард нэг нэмэлт орлого тооцогдоно.';
  }

  @override
  String setupNextPayday(String date, String amount) {
    return 'Дараагийн орлого $date · $amount';
  }

  @override
  String setupNextPaydayOrMore(String date, String amount) {
    return 'Дараагийн орлого $date · багадаа $amount';
  }

  @override
  String setupNextPaydayMonthly(String date, String amount, String perMonth) {
    return 'Дараагийн орлого $date · $amount · сард ойролцоогоор $perMonth';
  }

  @override
  String setupNextPaydayOrMoreMonthly(
    String date,
    String amount,
    String perMonth,
  ) {
    return 'Дараагийн орлого $date · багадаа $amount · сард ойролцоогоор $perMonth';
  }

  @override
  String get setupNameMissing => 'Нэрээ бичнэ үү.';

  @override
  String get setupFirstPayday => 'Анхны орлого орох өдөр';

  @override
  String get setupHowOftenMissing => 'Хэр олон удаа орохыг оруулна уу.';

  @override
  String get setupEndsMissing => 'Хэзээ дуусахыг оруулна уу.';

  @override
  String get setupNoSetDay => 'Тогтсон өдөргүй';

  @override
  String get setupEndsEarly => 'Анхны орлого орохоос өмнө дуусаж байна.';

  @override
  String get setupPaydays => 'Орлого орох өдрүүд';

  @override
  String get setupNoSetDayMeans =>
      'Тогтсон өдөргүй бол төсөөлөл үүнийг хүлээхгүй. Орж ирэхэд нь Орлого гэж тэмдэглэнэ үү.';

  @override
  String get setupNoRegularPay => 'Надад тогтмол орлого байхгүй';

  @override
  String get setupStopPay => 'Энэ орлогыг тооцохоо болих';

  @override
  String get payMenuEdit => 'Засах…';

  @override
  String get payMenuDelete => 'Устгах';

  @override
  String get payMenuDeleteAsks => 'Устгах…';

  @override
  String ledgerPayStoppedNext(String name, String amount, String date) {
    return '$name зогслоо. $date-нд орох $amount цаашид тооцогдохгүй. Орсон орлого хэвээр үлдэнэ.';
  }

  @override
  String ledgerPayStoppedNoNext(String name) {
    return '$name зогслоо. Орсон орлого хэвээр үлдэнэ.';
  }

  @override
  String ledgerPayStoppedMovedNow(int count, String how) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангилал одоо $how.',
      one: '1 ангилал одоо $how.',
    );
    return '$_temp0';
  }

  @override
  String get ledgerPayStoppedByMonth => 'Төсөв одооноос сараар явна.';

  @override
  String get stopPayTitle => 'Энэ орлогыг тооцохоо болих уу?';

  @override
  String stopPayPerIt(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангилал энэ орлогын хугацаагаар тогтоогдсон: $names',
      one: '1 ангилал энэ орлогын хугацаагаар тогтоогдсон: $names',
    );
    return '$_temp0';
  }

  @override
  String get stopPayFromNow => 'Одооноос тэдгээрийг дараахаар төсөвлөх:';

  @override
  String stopPayBillsMonthly(String names) {
    return 'Орлого орох бүрд ирдэг байсан төлбөрүүд дараагийн орлого орох өдрөөс эхлэн сар бүр ирнэ: $names.';
  }

  @override
  String get setupSavePay => 'Хадгалах';

  @override
  String setupNameArchived(String name) {
    return '$name (архивласан · буцаатал орлого орохгүй)';
  }

  @override
  String setupCategoryInto(String category, String account) {
    return '$category · $account';
  }

  @override
  String get setupPay => 'Тогтмол орлого';

  @override
  String setupPayLine(String category, String amounts, String account) {
    return '$category · $amounts · данс: $account';
  }

  @override
  String get setupEdit => 'Засах';

  @override
  String get setupSaidNoPay =>
      'Та тогтмол орлогогүй гэж хэлсэн тул төсөөлөл үүнийг асуухгүй.';

  @override
  String get setupAskAgain => 'Дахин асуух';

  @override
  String get setupAddOtherPay => 'Тогтмол орлого нэмэх';

  @override
  String get startKeyFileName => 'BetterBudget сэргээх түлхүүр.txt';

  @override
  String get startSave => 'Хадгалах';

  @override
  String startKeyFileText(String key, String date) {
    return 'BetterBudget сэргээх түлхүүр\n\n$key\n\nҮүсгэсэн огноо: $date.\n\nЭнэ түлхүүрээр таны BetterBudget дэвтэр болон түүний нөөц хуулбаруудыг өөр компьютер дээр, эсвэл зарлага бүртгэдэг утсан дээр нээнэ. BetterBudget хуулбарыг нь хадгалдаггүй бөгөөд өөр түлхүүрээр орлуулах боломжгүй: түлхүүргүйгээр дэвтрийг өөр хаана ч нээж чадахгүй.\n\nҮүнийг энэ компьютерээс тусад нь, мөнгөө хамт зохицуулдаг нөгөө хүн тань олж чадах аюулгүй газар хадгалаарай. Энэ файлыг нөөц хуулбаруудтайгаа нэг хавтсанд бүү хадгал.\n';
  }

  @override
  String get startKeyTitle => 'Таны сэргээх түлхүүр';

  @override
  String get startKeyIntro =>
      'BetterBudget таны дэвтэр болон нөөц хуулбаруудыг шифрлэдэг. Энэ түлхүүрээр тэдгээрийг өөр компьютер дээр, мөн зарлага бүртгэдэг утас бүр дээр нээнэ. Түлхүүрийг зөвхөн энэ удаа харуулна: BetterBudget хуулбарыг нь хадгалдаггүй бөгөөд өөр түлхүүрээр орлуулах боломжгүй.';

  @override
  String get startKeyWhere =>
      'Энэ компьютерээс тусад нь, мөнгөө хамт зохицуулдаг нөгөө хүн тань олж чадах газар хадгалаарай: хэвлээд чухал бичиг баримттайгаа хамт, эсвэл өөр диск дээр.';

  @override
  String get startSaveEllipsis => 'Хадгалах…';

  @override
  String get startSaved => 'Хадгалсан';

  @override
  String get startCopy => 'Хуулах';

  @override
  String get startCopied => 'Хуулсан';

  @override
  String get startOldCopies =>
      'Өнөөдрөөс өмнө «Нөөцлөх…»-ээр өөр газар хадгалсан хуулбарууд шифрлээгүй. Тэдгээрийг шинээр «Нөөцлөх…» хийж солиорой.';

  @override
  String get startCopiedWarning =>
      'Хуулсан · үргэлжлүүлэхээсээ өмнө энэ компьютерээс гадна хаа нэг газар буулгаж хадгалаарай. Хуулсан зүйл нэг минутын дараа арилна.';

  @override
  String get startNotKeptWarning =>
      'Хадгалах эсвэл хуулахгүйгээр үргэлжлүүлбэл түлхүүр үгүй болно: BetterBudget үүнийг дахин харуулж чадахгүй бөгөөд энэ компьютер алга болбол таны дэвтэр болон нөөц хуулбаруудыг нээх боломжгүй.';

  @override
  String get startContinue => 'Үргэлжлүүлэх';

  @override
  String get startEnterTitle => 'Сэргээх түлхүүрээ оруулна уу';

  @override
  String get startNewLedgerInstead => 'Оронд нь шинэ дэвтэр эхлүүлэх…';

  @override
  String get startSetAsideTitle => 'Шинэ дэвтэр эхлүүлэх үү?';

  @override
  String startSetAsideBodyNamed(String name) {
    return 'Энэ компьютер дээр байгаа дэвтрийг зөвхөн өөрийнх нь сэргээх түлхүүрээр нээнэ. Үүнийг устгахгүй: BetterBudget-ийн хавтсанд $name нэрээр тусад нь хадгална. Түлхүүрийг нь олбол дараа нь нээж болно.';
  }

  @override
  String get startSetAsideBody =>
      'Энэ компьютер дээр байгаа дэвтрийг зөвхөн өөрийнх нь сэргээх түлхүүрээр нээнэ. Үүнийг устгахгүй: BetterBudget-ийн хавтсанд тусад нь хадгална. Түлхүүрийг нь олбол дараа нь нээж болно.';

  @override
  String get startCancel => 'Болих';

  @override
  String get startSetAsideConfirm => 'Тусад нь хадгалаад шинээр эхлүүлэх';

  @override
  String get startCheckTitle => 'Сэргээх түлхүүрээ шалгах';

  @override
  String get startCheckBody =>
      'Хадгалсан түлхүүрээ бичнэ үү. BetterBudget түүгээр энэ дэвтэр нээгдэх эсэхийг шалгана. Түлхүүрийг хэзээ ч харуулахгүй.';

  @override
  String get startCheckAction => 'Шалгах';

  @override
  String get startCheckNo => 'Үгүй · энэ түлхүүрээр энэ дэвтэр нээгдэхгүй';

  @override
  String get startCheckYes => 'Тийм · энэ түлхүүрээр энэ дэвтэр нээгдэнэ';

  @override
  String get startBackupKeyTitle => 'Энэ нөөц хуулбар өөрийн түлхүүртэй';

  @override
  String get startBackupKeyBody =>
      'Энэ нь энэ дэвтрийн түлхүүрээр шифрлээгүй. Өөр дэвтрийнх байж магадгүй: сэргээхийн тулд тэр дэвтрийн сэргээх түлхүүрийг бичнэ үү. Таны өөрийн түлхүүр өөрчлөгдөхгүй.';

  @override
  String get startBackupKeyAction => 'Нөөцийг нээх';

  @override
  String get startClose => 'Хаах';

  @override
  String get startKeyCyrillic =>
      'Гар кирилл үсгээр бичиж байна · түлхүүрийг бичихийн тулд ABC руу шилжүүлнэ үү';

  @override
  String startKeyLength(int typed, int total) {
    return '$typed/$total тэмдэгт';
  }

  @override
  String get startKeyChecksum =>
      'Нэг тэмдэгт буруу байна · хадгалсан хуулбартайгаа харьцуулж шалгана уу';

  @override
  String get startEntryKeptKeyWrong =>
      'Энэ компьютер дээр хадгалсан түлхүүрээр энд байгаа дэвтэр нээгдэхгүй байна. Нээхийн тулд дэвтрийн сэргээх түлхүүрийг бичнэ үү.';

  @override
  String get startEntryLedgerHere =>
      'Энэ компьютер дээр дэвтэр байна. Нээхийн тулд түүний сэргээх түлхүүрийг бичнэ үү.';

  @override
  String get startEntryLedgerHereEveryLaunch =>
      'Энэ компьютерт BetterBudget ашиглаж болох түлхүүр хадгалах сан (keychain) алга тул нээх бүрдээ таны сэргээх түлхүүрийг асууна. Энэ компьютер дээр дэвтэр байна. Нээхийн тулд түүний сэргээх түлхүүрийг бичнэ үү.';

  @override
  String get startKeyWrongHere =>
      'Энэ түлхүүрээр энэ компьютер дээрх дэвтэр нээгдэхгүй';

  @override
  String startCouldntKeepKey(String error) {
    return 'Түлхүүрийг энэ компьютер дээр хадгалж чадсангүй · $error';
  }

  @override
  String get startCouldntKeepKeyNothingEncrypted =>
      'Түлхүүрийг энэ компьютер дээр хадгалж чадсангүй';

  @override
  String get startNothingEncrypted => 'Юу ч шифрлээгүй.';

  @override
  String get startCouldntOpen => 'Дэвтрийг тань нээж чадсангүй';

  @override
  String get startCouldntReadKey =>
      'Энэ компьютер дээр хадгалсан түлхүүрийг уншиж чадсангүй';

  @override
  String get startLedgerNotTouched => 'Дэвтэрт тань гар хүрээгүй.';

  @override
  String get startNewerLedger =>
      'Таны дэвтрийг BetterBudget-ийн шинэ хувилбар хадгалсан байна';

  @override
  String get startNewerLedgerNote =>
      'Үүнд юу ч өөрчлөгдөөгүй. Энэ компьютер дээрх BetterBudget-ийг шинэчлэх эсвэл танд байгаа шинэ хувилбарыг нээнэ үү.';

  @override
  String get startTryAgain => 'Дахин оролдох';

  @override
  String get startShowDetails => 'Дэлгэрэнгүйг харуулах';

  @override
  String startCopiesFailed(int count, String names) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count хуучин хуулбарыг шифрлэж чадсангүй, шифргүй хэвээр байна: $names',
    );
    return '$_temp0';
  }

  @override
  String startCopiesEncrypted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Дэвтрийн $count хуучин хуулбарыг шифрлэлээ',
    );
    return '$_temp0';
  }

  @override
  String startEncryptedCopyFailed(String name) {
    return 'Шифрлэсэн хуулбар шалгалтад тэнцсэнгүй: $name';
  }

  @override
  String get startRestoreNothingInto => 'Сэргээх дэвтэр алга';

  @override
  String get startRestoreNewer =>
      'Энэ нөөц хуулбарыг BetterBudget-ийн шинэ хувилбараар хийсэн · эхлээд аппаа шинэчилнэ үү';

  @override
  String get startRestoreNotABackup =>
      'Энэ файл BetterBudget-ийн нөөц хуулбар биш';

  @override
  String get startRestoreNeedsKey =>
      'Энэ нөөц хуулбарыг энэ дэвтрийн түлхүүрээр нээх боломжгүй · өөр дэвтрийнх эсвэл гэмтсэн байж магадгүй';

  @override
  String get startRestoreWrongKey =>
      'Энэ түлхүүрээр энэ нөөц хуулбар нээгдэхгүй · өөр дэвтрийнх эсвэл гэмтсэн байж магадгүй';

  @override
  String get startRestoreDamaged => 'Энэ нөөц хуулбар гэмтсэн байна';

  @override
  String get startRestoreNoAccounts => 'Энэ нөөц хуулбарт данс алга';

  @override
  String get startUncleared => 'Хүлээгдэж буй';

  @override
  String get startCleared => 'Баталгаажсан';

  @override
  String get startReconciled => 'Тулгасан';

  @override
  String get startOpeningBalance => 'Эхний үлдэгдэл';

  @override
  String get startOpeningBalances => 'Эхний үлдэгдэл';

  @override
  String get startBalanceAdjustments => 'Залруулга';

  @override
  String get startReconcileAdjustment => 'Тулгалтын залруулга';

  @override
  String get startTransfer => 'Данс хооронд';

  @override
  String startSplitCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангилал',
    );
    return '$_temp0';
  }

  @override
  String startDeletedAccount(String name) {
    return '$name (устгасан)';
  }

  @override
  String startStaleNote(int days) {
    return '$days хоног баталгаажаагүй';
  }

  @override
  String startNotOnStatement(String date) {
    return '$date-ны хуулганд байхгүй';
  }

  @override
  String get startDueYesterday => 'өчигдөр хугацаа нь болсон';

  @override
  String startDueDaysAgo(int days) {
    return 'хугацаа нь $days хоногийн өмнө болсон';
  }

  @override
  String get rowsDueYesterdayNotInWorking =>
      'өчигдөр хугацаа нь болсон · үлдэгдэлд хараахан ороогүй';

  @override
  String rowsDueDaysAgoNotInWorking(int days) {
    return 'хугацаа нь $days хоногийн өмнө болсон · үлдэгдэлд хараахан ороогүй';
  }

  @override
  String startDayOn(String ordinal, int day, String isTwo) {
    String _temp0 = intl.Intl.selectLogic(isTwo, {
      'yes': '$day-т',
      'other': '$day-нд',
    });
    return '$_temp0';
  }

  @override
  String startPayMonthly(String day) {
    return 'сар бүрийн $day';
  }

  @override
  String startPayTwiceMonthly(String first, String second, int firstDay) {
    return 'сар бүрийн $firstDay, $second';
  }

  @override
  String get startPayEveryWeek => 'долоо хоног бүр';

  @override
  String startPayEveryWeeks(int weeks) {
    return '$weeks долоо хоног тутам';
  }

  @override
  String startPayAmountWhen(String amount, String when) {
    return '$when $amount';
  }

  @override
  String startPayAmountOrMoreWhen(String amount, String when) {
    return '$when $amount буюу түүнээс дээш';
  }

  @override
  String startPayAmountDotWhen(String amount, String when) {
    return '$amount · $when';
  }

  @override
  String startPayAmountOrMoreDotWhen(String amount, String when) {
    return '$amount буюу түүнээс дээш · $when';
  }

  @override
  String startPaySplit(
    String first,
    String firstDay,
    String second,
    String secondDay,
  ) {
    return '$firstDay $first, $secondDay $second';
  }

  @override
  String startPaySplitAtLeast(
    String first,
    String firstDay,
    String second,
    String secondDay,
  ) {
    return 'багадаа: $firstDay $first, $secondDay $second';
  }

  @override
  String get startThisPayPeriod => 'Энэ орлогын үе';

  @override
  String get startThisMonth => 'Энэ сар';

  @override
  String get importButton => 'Гүйлгээ оруулах…';

  @override
  String importTitle(Object account) {
    return '$account дансанд оруулах';
  }

  @override
  String get importExcelFiles => 'Excel файл';

  @override
  String get importTextFiles => 'Текст файл (CSV)';

  @override
  String get importOfxFiles => 'Банкны татсан файл (OFX, QFX, QBO)';

  @override
  String importCouldntRead(Object file) {
    return '$file файлыг уншиж чадсангүй. BetterBudget нь Excel (.xls, .xlsx), CSV болон OFX файл уншдаг.';
  }

  @override
  String get importWhichAccount => 'Энэ файл аль дансных вэ?';

  @override
  String importSentNoAccount(Object file) {
    return '$file файлыг оруулахын тулд эхлээд түүний банкны данс эсвэл картыг Данс хуудсанд нэмнэ үү.';
  }

  @override
  String importFileDays(Object from, Object to) {
    return 'Мөрүүд: $from – $to';
  }

  @override
  String importFileOneDay(Object day) {
    return 'Мөрүүд: $day';
  }

  @override
  String importLocked(Object file) {
    return '$file файл түгжээтэй байна. Түүнийг Excel эсвэл Numbers-д нээж (нууц үг асуувал оруулаад), нууц үггүй хуулбар хадгалж, тэр хуулбарыг оруулна уу.';
  }

  @override
  String importCouldntReadDamaged(Object file) {
    return '$file файлыг уншиж чадсангүй. Файл гэмтсэн байж магадгүй; банкнаасаа дахин татаж авна уу.';
  }

  @override
  String importNoDates(Object file) {
    return '$file файлд огноотой мөр алга.';
  }

  @override
  String get importSavedColumns =>
      'Энэ дансанд өмнө тохируулсан баганаар уншлаа.';

  @override
  String get importChangeColumns => 'Багана өөрчлөх';

  @override
  String get importColumnsHint =>
      'Багана бүрт юу байгааг сонгоно уу. Програм урьдчилан бөглөсөн тул огноо, дүнг шалгана уу.';

  @override
  String get importRoleIgnore => 'Ашиглахгүй';

  @override
  String get importRoleDate => 'Огноо';

  @override
  String get importRoleAmount => 'Дүн (+ орлого, − зарлага)';

  @override
  String get importRoleIn => 'Орлого';

  @override
  String get importRoleOut => 'Зарлага';

  @override
  String get importRolePayee => 'Харилцагч';

  @override
  String get importRoleMemo => 'Тэмдэглэл';

  @override
  String get importRoleBalance => 'Банкны үлдэгдэл';

  @override
  String get importNeedDateAmount =>
      'Огноо болон дүнгийн (эсвэл орлого, зарлагын) баганыг сонгоно уу.';

  @override
  String get importDateOrder => 'Энэ файлын огноо:';

  @override
  String importDayFirst(Object date) {
    return 'Өдөр нь эхэндээ: $date';
  }

  @override
  String importMonthFirst(Object date) {
    return 'Сар нь эхэндээ: $date';
  }

  @override
  String get importSignLabel => 'Дүнгийн баганад:';

  @override
  String get importMinusOut => 'хасах тэмдэг нь зарлага';

  @override
  String get importPlusOut => 'нэмэх тэмдэг нь зарлага';

  @override
  String importCountToImport(int count) {
    return '$count мөр оруулна';
  }

  @override
  String importCountSkipped(int count) {
    return '$count мөр алгасна';
  }

  @override
  String importHeldCome(int count, Object amount) {
    return 'Эхний үлдэгдэлд аль хэдийн орсон $count мөрийн нийт дүн $amount.';
  }

  @override
  String importBalanceOff(int row, Object found, Object expected) {
    return 'Файлын $row-р мөр: банкны үлдэгдэл $found, харин өмнөх дүнгүүдээр $expected гарч байна. Аль нэг багана буруу сонгогдсон байж магадгүй. Гэсэн ч оруулж болно.';
  }

  @override
  String importBalanceOffCount(int count) {
    return 'Нийт $count мөр таарахгүй байна.';
  }

  @override
  String importClearedMatches(Object amount) {
    return 'Үүний дараа баталгаажсан үлдэгдэл банкныхтай таарна: $amount.';
  }

  @override
  String importClearedDiffers(Object ours, Object bank, Object diff) {
    return 'Банкнаас $diff зөрүүтэй. Үүний дараа баталгаажсан үлдэгдэл $ours, банкны файл $bank-аар дуусна. Энэ файлаас өмнөх эсвэл баталгаажаагүй мөрүүдээс зөрүү гарч болно.';
  }

  @override
  String importClearedMatchesOn(Object amount, Object date) {
    return 'Үүний дараа баталгаажсан үлдэгдэл банкны үлдэгдэлтэй ($date) таарна: $amount.';
  }

  @override
  String importClearedDiffersOn(
    Object ours,
    Object bank,
    Object date,
    Object diff,
  ) {
    return 'Банкнаас $diff зөрүүтэй. Үүний дараа баталгаажсан үлдэгдэл $ours, банкны үлдэгдэл ($date) $bank байсан. Тэр өдрөөс хойших, энэ файлаас өмнөх эсвэл баталгаажаагүй мөрүүдээс зөрүү гарч болно.';
  }

  @override
  String importStartsEnds(Object start, Object from, Object end, Object to) {
    return 'Энэ файл $start-аар эхэлж ($from), $end-аар дуусна ($to). Данс үүнээс эхэлнэ.';
  }

  @override
  String importStartsEndsOwed(
    Object start,
    Object from,
    Object end,
    Object to,
  ) {
    return 'Энэ файл $start өртэй эхэлж ($from), $end өртэй дуусна ($to). Данс үүнээс эхэлнэ.';
  }

  @override
  String get importStartFrom => 'Эхлэх өдөр';

  @override
  String get importWholeFile => 'Файлыг бүхэлд нь';

  @override
  String importEarlierLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Энэ файлын өмнөх $count мөрийг орхино',
    );
    return '$_temp0';
  }

  @override
  String importStartsOn(Object from, Object start, Object end, Object to) {
    return 'Данс $start-аар эхэлнэ ($from). Файл $end-аар дуусна ($to).';
  }

  @override
  String importStartsOnOwed(Object from, Object start, Object end, Object to) {
    return 'Данс $start өртэй эхэлнэ ($from). Файл $end өртэй дуусна ($to).';
  }

  @override
  String importNoBalance(Object question) {
    return 'Энэ файлд үлдэгдэл алга. $question';
  }

  @override
  String importNoBalanceHint(Object zero) {
    return 'Хоосон орхивол данс файлын эхний мөрөөс өмнө $zero-оос эхэлнэ';
  }

  @override
  String importBillPaid(
    String name,
    String amount,
    String due,
    String paid,
    String bank,
  ) {
    return '$due-нд төлөх $name $amount-г $paid-нд “$bank” төлсөн: бүртгэгдэж баталгаажсан.';
  }

  @override
  String importBillsPaidMore(int count) {
    return 'Бүртгэхийг хүлээж буй өөр $count төлбөр мөн ийм байдлаар төлөгдсөн.';
  }

  @override
  String importBillsPaidLabel(int count) {
    return '$count төлбөр төлөгдсөн';
  }

  @override
  String importDoOnlyClearRows(int count) {
    return '$count мөр баталгаажуулах';
  }

  @override
  String importDo(int count) {
    return '$count мөр оруулах';
  }

  @override
  String get importNothingNew => 'Энэ файлд шинэ зүйл алга';

  @override
  String get importCancel => 'Болих';

  @override
  String importDone(int count) {
    return '$count мөр орууллаа';
  }

  @override
  String importMatchedToast(int count) {
    return 'таны бичсэн $count мөр баталгаажлаа';
  }

  @override
  String importUncategorizedToast(int count, Object name) {
    return '$count нь “$name” ангилалд';
  }

  @override
  String get importUncategorized => 'Ангилаагүй';

  @override
  String get importCouldntImportRows => 'Тэр мөрүүдийг оруулж чадсангүй';

  @override
  String importCouldntImport(Object problem) {
    return 'Оруулж чадсангүй: $problem';
  }

  @override
  String importDoClear(int count, int cleared) {
    return '$count мөр оруулах · $cleared баталгаажуулах';
  }

  @override
  String importDoOnlyClear(int count) {
    return 'Бичсэн $count мөрийг баталгаажуулах';
  }

  @override
  String importNoAmountRows(int count, Object rows) {
    return 'Файлын $count мөрөнд ($rows-р мөр) огноо байгаа ч уншигдах дүн алга тул орхисон.';
  }

  @override
  String importOverlap(Object from, Object to, int count) {
    return 'Шинэ мөрүүд $from-$to хооронд байгаа бөгөөд энэ дансанд тэр хугацаанд аль хэдийн $count оруулсан мөр бий. Энэ файл өмнөхийг өөр хэлбэрээр давтаж байвал тэдгээр нь давхардал болно.';
  }

  @override
  String get importLeaveNewOut => 'Шинэ мөрүүдийг орхих';

  @override
  String importMaybeSame(
    String payee,
    String typed,
    String typedDate,
    String bank,
    String bankDate,
  ) {
    return 'Та $payee $typed гэж бичсэн, огноо: $typedDate. Банкинд $bank, огноо: $bankDate.';
  }

  @override
  String importSamePurchase(String amount) {
    return 'Нэг худалдан авалт: банкны дүнг авах ($amount)';
  }

  @override
  String importUnmatched(int count, Object from, Object to, Object list) {
    return '$from-$to хооронд таны бичсэн $count мөр энэ файлд алга: $list. Хүлээгдэж буй хэвээр үлдэнэ.';
  }

  @override
  String importUnmatchedItem(Object payee, Object amount, Object date) {
    return '$payee $amount, $date';
  }

  @override
  String importUnmatchedMore(int count) {
    return 'бусад $count';
  }

  @override
  String rowsLeftOther(Object account) {
    return '$account данснаас илгээсэн:';
  }

  @override
  String rowsArrivesOther(Object account) {
    return '$account дансанд орох:';
  }

  @override
  String rowsErrorLeftOther(Object account) {
    return '$account данснаас илгээсэн дүнг бичнэ үү';
  }

  @override
  String rowsErrorArrivesOther(Object account) {
    return '$account дансанд орох дүнг бичнэ үү';
  }

  @override
  String rowsRatePer(String rate, String one) {
    return '$one = $rate';
  }

  @override
  String get ledgerDbOtherCurrency => 'Тэр данс өөр валюттай';

  @override
  String get ledgerDbNeedsOtherAmount =>
      'Хоёр валютын данс хооронд хоёр дүнтэй шилжүүлэг хийнэ үү';

  @override
  String get setupCurrency => 'Валют';

  @override
  String get setupCurrencyHint =>
      'Энэ дансны бүх дүн энэ валютаар бөгөөд одоогоор дараа нь солих боломжгүй. Цэвэр хөрөнгө валют бүрийг тусад нь харуулна.';

  @override
  String rowsExchangeNote(
    Object account,
    Object amount,
    Object rate,
    String one,
  ) {
    return '$account: $amount · $one = $rate';
  }

  @override
  String savingsOtherHeld(String account, String amount) {
    return '$account $amount';
  }

  @override
  String savingsOtherOwed(String account, String amount) {
    return '$account: $amount өр';
  }

  @override
  String savingsOnlyOne(String accounts, String currency) {
    return 'Одоогоор энд тооцоогүй: $accounts. Хуримтлал одоогоор зөвхөн нэг валютаар тооцно: $currency.';
  }

  @override
  String importFileIn(
    String fileCurrency,
    String account,
    String accountCurrency,
    String example,
    String asIs,
  ) {
    return 'Энэ файл $fileCurrency валютаар бичигдсэн бололтой, харин $account данс $accountCurrency валюттай. Дүн хэвээрээ орно: $example нь $asIs болно.';
  }

  @override
  String get ledgerNewerLedger =>
      'үүнийг BetterBudget-ийн шинэ хувилбар хадгалсан байна. Тэр хувилбараар нээнэ үү; энд юу ч өөрчлөгдөөгүй.';

  @override
  String importBeforeOpening(int count, Object amount, Object date) {
    return '$count мөр энэ дансны эхний үлдэгдлийн ($date, $amount) өдөр эсвэл түүнээс өмнөх огноотой бөгөөд эхний үлдэгдэлд аль хэдийн орсон.';
  }

  @override
  String importMoveOpening(Object date, Object amount) {
    return 'Эхний үлдэгдлийг $date-нд $amount болгох';
  }

  @override
  String get importKeepOpening =>
      'Хэвээр үлдээх (тэдгээр мөр давхар тооцогдоно)';

  @override
  String importEndsEarly(
    Object fileEnd,
    Object amount,
    Object date,
    Object bankEnd,
    Object missing,
  ) {
    return 'Энэ файл $fileEnd-нд дуусдаг нь энэ дансны эхний үлдэгдлээс ($date, $amount) өмнө байна. Файл $bankEnd-ээр дуусдаг тул тэр хоёр өдрийн хоорондох $missing-ийн мөр үүнд алга.';
  }

  @override
  String importStartAsFile(Object amount, Object date) {
    return 'Дансыг файлд байгаагаар $date-нд $amount-аас эхлүүлэх';
  }

  @override
  String importKeepStated(Object amount, Object date, Object start) {
    return '$date-ны $amount-ийг хэвээр үлдээх: данс $start-аас эхэлнэ';
  }

  @override
  String importExportThrough(Object date) {
    return 'Дараа нь банкнаасаа $date хүртэлх хуулгыг татаж аваад үүнийг бас импортлоорой.';
  }

  @override
  String ledgerStatedApart(
    Object given,
    Object date,
    Object here,
    Object last,
  ) {
    return 'Та $date-нд $given гэж өгсөн, харин энд байгаа мөрүүд тэр өдөр гэхэд $here болж байна. $last-ээс хойших мөрүүд хараахан ороогүй байна.';
  }

  @override
  String ledgerStatedApartNoBank(Object given, Object date, Object here) {
    return 'Та $date-нд $given гэж өгсөн, харин энд байгаа мөрүүд тэр өдөр гэхэд $here болж байна. Тэр өдөр хүртэлх зарим мөр ороогүй байна.';
  }

  @override
  String ledgerStatedApartReached(Object given, Object date, Object here) {
    return 'Та $date-нд $given гэж өгсөн ч энд байгаа мөрүүд тэр өдөр гэхэд $here болж байгаа бөгөөд банкны мөрүүд тэр өдөр хүрсэн. Таны өгсөн үлдэгдэл буруу байж магадгүй.';
  }

  @override
  String get ledgerStatedHide => 'Үүнийг харуулахаа болих';

  @override
  String ledgerStatedHidden(Object amount, Object date) {
    return 'Энэ дансыг $date-ны $amount-аас хэр зөрүүтэйг харуулахаа больсон';
  }

  @override
  String importOpeningMovedToast(Object date, Object amount) {
    return 'эхний үлдэгдэл одоо $date-нд $amount';
  }

  @override
  String get planAssigned => 'Хуваарилсан';

  @override
  String get planSpent => 'Зарцуулсан';

  @override
  String get planPayPeriod => 'Орлогын үе';

  @override
  String get planViewMonth => 'Сар';

  @override
  String get planViewTip => 'Сараар, эсвэл нэг тогтмол орлогын үеэр харах';

  @override
  String planPeriodTitle(String name, String start, String end) {
    return '$name · $start–$end';
  }

  @override
  String get planPeriodPrev => 'Өмнөх үе';

  @override
  String get planPeriodNext => 'Дараагийн үе';

  @override
  String get planBackToToday => 'Өнөөдөр рүү буцах';

  @override
  String get planAssignTip => 'Дарж хуваарилах дүнгээ бичих · Tab дараагийнх';

  @override
  String planAssignUndo(String amount, String category) {
    return '$category: $amount хуваарилсан';
  }

  @override
  String planShowAllRows(String usage) {
    return '$usage · харуулах';
  }

  @override
  String planStartOffer(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Юу ч хуваарилахаас өмнө $count ангилалд $amount зарцуулсан байна. Энэ үед тэдгээрээс хасагдана.',
    );
    return '$_temp0';
  }

  @override
  String planStartLater(String date) {
    return 'Оронд нь төсөв эхлэх өдрийг $date болгох';
  }

  @override
  String get planStartKeep => 'Хэвээр үлдээх';

  @override
  String planStartLaterUndo(String date) {
    return 'Төсөв эхлэх өдөр: $date';
  }

  @override
  String planMoneyBack(String amount, String category) {
    return '$category ангилалд хуваарилсан $amount хуваарилаагүй мөнгө рүү буцна';
  }

  @override
  String get setupLoanPaidFrom => 'Төлбөр аль ангиллаас гарах';

  @override
  String get setupLoanNoCategory => 'Ангилалгүй';

  @override
  String setupLoanPaidFromUndo(String loan, String category) {
    return '$loan-ийг $category-оос төлнө';
  }

  @override
  String setupLoanNoCategoryUndo(String loan) {
    return '$loan-ийг ангилалгүй төлнө';
  }

  @override
  String get appearanceColorsTitle => 'Өнгө';

  @override
  String appearanceColorsUndoLabel(String name) {
    return 'Өнгө: $name';
  }

  @override
  String get schemeBetterBudget => 'BetterBudget';

  @override
  String get schemeGroupMonochromatic => 'Нэг өнгийн';

  @override
  String get schemeGroupRomantic => 'Романтик';

  @override
  String get schemeGroupPlayful => 'Хөгжилтэй';

  @override
  String get schemeGroupVibrant => 'Тод';

  @override
  String get schemeGroupNeutral => 'Саармаг';

  @override
  String get schemeGroupTranquil => 'Тайван';

  @override
  String get schemeGroupSeasonal => 'Улирлын';

  @override
  String get schemeStormyMorning => 'Шуургатай өглөө';

  @override
  String get schemeMossyHollow => 'Хөвдтэй хонхор';

  @override
  String get schemeBlueEclipse => 'Цэнхэр хиртэлт';

  @override
  String get schemeLushForest => 'Өтгөн ой';

  @override
  String get schemeGreenJuice => 'Ногоон жүүс';

  @override
  String get schemeChiliSpice => 'Чинжүү';

  @override
  String get schemeChocolateTruffle => 'Шоколадан трюфель';

  @override
  String get schemeInkWash => 'Бэхэн будаг';

  @override
  String get schemeGoldenTaupe => 'Алтлаг бор саарал';

  @override
  String get schemeWisteriaBloom => 'Глицинийн цэцэг';

  @override
  String get schemeBurntSienna => 'Шатсан шавар';

  @override
  String get schemeBloomingRomance => 'Цэцэглэх хайр';

  @override
  String get schemeDesertDusk => 'Цөлийн бүрэнхий';

  @override
  String get schemeLavenderFields => 'Лавандын талбай';

  @override
  String get schemeHydrangea => 'Гортензи';

  @override
  String get schemeCactusFlower => 'Кактусын цэцэг';

  @override
  String get schemeWildflowers => 'Хээрийн цэцэг';

  @override
  String get schemeCountryGarden => 'Хөдөөгийн цэцэрлэг';

  @override
  String get schemeLotusGarden => 'Бадамлянхуан цэцэрлэг';

  @override
  String get schemeIrisGarden => 'Цахилдагийн цэцэрлэг';

  @override
  String get schemeFreshPeach => 'Шинэхэн тоор';

  @override
  String get schemeGoldenHour => 'Алтан цаг';

  @override
  String get schemeSpicedChai => 'Амтлагчтай цай';

  @override
  String get schemeCherryBlossom => 'Интоорын цэцэг';

  @override
  String get schemeEveningRose => 'Үдшийн сарнай';

  @override
  String get schemePastelGarden => 'Зөөлөн өнгийн цэцэрлэг';

  @override
  String get schemeTuscanSunset => 'Тосканы нар жаргалт';

  @override
  String get schemeZestyLemon => 'Хурц нимбэг';

  @override
  String get schemeCaliforniaBeaches => 'Калифорнийн далайн эрэг';

  @override
  String get schemeFreshlySqueezed => 'Шинэ шахсан жүүс';

  @override
  String get schemePistachioDream => 'Пистачины мөрөөдөл';

  @override
  String get schemeMangoPopsicle => 'Манготой зайрмаг';

  @override
  String get schemeGuava => 'Гуава';

  @override
  String get schemeGlowingHorizon => 'Гэрэлтэх тэнгэрийн хаяа';

  @override
  String get schemeSunnyDay => 'Нартай өдөр';

  @override
  String get schemeRetroSunset => 'Ретро нар жаргалт';

  @override
  String get schemeBubblegumPop => 'Бохь';

  @override
  String get schemeCottonCandySkies => 'Чихэр хөвөн тэнгэр';

  @override
  String get schemeElectricKiwi => 'Цахилгаан киви';

  @override
  String get schemeWatermelonSplash => 'Тарвасны цацал';

  @override
  String get schemeAlchemicalReaction => 'Алхимийн урвал';

  @override
  String get schemeElectropop => 'Электропоп';

  @override
  String get schemeCoolRevival => 'Сэрүүн сэргэлт';

  @override
  String get schemeNeonJungle => 'Неон ширэнгэ';

  @override
  String get schemeSharpEdge => 'Хурц ирмэг';

  @override
  String get schemeElectricFusion => 'Цахилгаан нэгдэл';

  @override
  String get schemeFireworks => 'Салют';

  @override
  String get schemeSpaceBerries => 'Сансрын жимс';

  @override
  String get schemePopArt => 'Поп арт';

  @override
  String get schemeUrbanGraffiti => 'Хотын граффити';

  @override
  String get schemeNeonNoir => 'Неон нуар';

  @override
  String get schemeTropicalPunch => 'Халуун орны пунш';

  @override
  String get schemeCobaltSky => 'Кобальт тэнгэр';

  @override
  String get schemeTechnicolorDream => 'Өнгөт мөрөөдөл';

  @override
  String get schemeJewelBox => 'Эрдэнийн хайрцаг';

  @override
  String get schemeSaltAndPepper => 'Давс, перц';

  @override
  String get schemeQuiteClear => 'Тун тунгалаг';

  @override
  String get schemeGothicNoir => 'Готик нуар';

  @override
  String get schemeYachtClub => 'Дарвуулт завины клуб';

  @override
  String get schemeQuietLuxury => 'Нам гүм тансаг';

  @override
  String get schemeNightSands => 'Шөнийн элс';

  @override
  String get schemeHarborHaze => 'Боомтын манан';

  @override
  String get schemeOldPhotograph => 'Хуучин гэрэл зураг';

  @override
  String get schemeCappuccino => 'Капучино';

  @override
  String get schemeBreakfastTea => 'Өглөөний цай';

  @override
  String get schemeCozyCampfire => 'Дулаан гал';

  @override
  String get schemeStonePath => 'Чулуун зам';

  @override
  String get schemeDesertMirage => 'Цөлийн зэрэглээ';

  @override
  String get schemeHoneycomb => 'Зөгийн сархинаг';

  @override
  String get schemeUrbanLoft => 'Хотын дээврийн өрөө';

  @override
  String get schemeSpicedMocha => 'Амтлагчтай мокко';

  @override
  String get schemeCharmingSeaside => 'Сэтгэл татам далайн эрэг';

  @override
  String get schemeCalmBlue => 'Тайван цэнхэр';

  @override
  String get schemeBeachfrontViews => 'Эрэг дээрх үзэмж';

  @override
  String get schemeUnderTheMoonlight => 'Сарны гэрэлд';

  @override
  String get schemeLavenderLullaby => 'Лавандын бүүвэй';

  @override
  String get schemeMintyFresh => 'Сэрүүн гаа';

  @override
  String get schemeRetroCalm => 'Ретро тайван';

  @override
  String get schemeSiltstone => 'Лаг чулуу';

  @override
  String get schemeEmeraldOdyssey => 'Маргад аялал';

  @override
  String get schemeOceanTide => 'Далайн түрлэг';

  @override
  String get schemePeachSkyline => 'Тоорын тэнгэр';

  @override
  String get schemeMountainMist => 'Уулын манан';

  @override
  String get schemeMorningDew => 'Өглөөний шүүдэр';

  @override
  String get schemeFrozenLake => 'Хөлдсөн нуур';

  @override
  String get schemeOliveGrove => 'Чидуны төгөл';

  @override
  String get schemeCoastalMorning => 'Эргийн өглөө';

  @override
  String get schemeEucalyptusGrove => 'Эвкалиптын төгөл';

  @override
  String get schemeSoftSpring => 'Зөөлөн хавар';

  @override
  String get schemeAutumnLeaves => 'Намрын навч';

  @override
  String get schemeWinterChill => 'Өвлийн хүйтэн';

  @override
  String get schemeSpringEnergy => 'Хаврын эрч';

  @override
  String get schemePumpkinSpiceSeason => 'Хулууны улирал';

  @override
  String get schemeIslandOasis => 'Арлын баян бүрд';

  @override
  String get schemeAutumnOrchard => 'Намрын жимсний цэцэрлэг';

  @override
  String get schemeTropicalRainforest => 'Халуун орны ширэнгэ ой';

  @override
  String get schemeWildflowerMeadow => 'Хээрийн цэцэгт нуга';

  @override
  String get schemeHarvestMoon => 'Ургацын сар';

  @override
  String get schemeWinterBerry => 'Өвлийн жимс';

  @override
  String get schemeSummerBreeze => 'Зуны сэвшээ';

  @override
  String appearanceColorsShowAll(int count) {
    return 'Бүх $count өнгийг харах';
  }

  @override
  String get appearanceColorsHide => 'Өнгийг нуух';

  @override
  String planRepeatMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сар тутам',
      one: 'Сар бүр',
    );
    return '$_temp0';
  }

  @override
  String planRepeatYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count жил тутам',
      one: 'Жил бүр',
    );
    return '$_temp0';
  }

  @override
  String planPlannedLine(String plan) {
    return 'Төлөвлөсөн: $plan';
  }

  @override
  String planMonthShare(String amount, String month) {
    return 'энэ орлогын үед $monthын $amount';
  }

  @override
  String planAboutMonthShare(String amount, String month) {
    return 'энэ орлогын үед $monthын ойролцоогоор $amount';
  }

  @override
  String planSplitOnce(String month) {
    return '$monthаас хойшхи хуваарилсан мөнгийг одоо цалин бүрээр хадгалж байгаа тул цалин бүр өөрийн хэсгийг харуулна. Сарын нийт дүн өөрчлөгдөөгүй. Өмнөх дэвтрийн хуулбар Нөөц хуулбарт байна.';
  }

  @override
  String planSpentAhead(String amount, String month) {
    return 'Энэ орлогын үеийн хэсгээс $amount-ээр илүү, үүнийг $monthын мөнгө нөхнө';
  }

  @override
  String phoneSavedAhead(String category, String over, String month) {
    return '$category · энэ орлогын үеийн хэсгээс $over-ээр илүү, үүнийг $monthын мөнгө нөхнө';
  }

  @override
  String phoneAheadNow(String over, String month) {
    return 'Энэ орлогын үеийн хэсгээс $over-ээр илүү, үүнийг $monthын мөнгө нөхнө';
  }

  @override
  String get planByMonth => 'Сараар';

  @override
  String get planByPaycheck => 'Цалингаар';

  @override
  String planByPaychecksOf(String name) {
    return '$name-ийн цалингаар';
  }

  @override
  String get settingsBudgetTitle => 'Төсөв';

  @override
  String get setupBudgetByQ => 'Та төсвөө сараар уу, цалингаар уу гаргадаг вэ?';

  @override
  String get budgetByHint =>
      'Цалингаар бол Төсөв хуудас нэг удаад нэг цалингийн үеийг харуулж, сар бүрийн мөнгийг тухайн сарын цалингуудад хуваана.';

  @override
  String planMonthYear(String month, String year) {
    return '$year оны $month';
  }

  @override
  String planEachMonth(String amount) {
    return 'сард $amount';
  }

  @override
  String planEachMonthFrom(String amount, String date) {
    return '$date-с эхлэн сард $amount';
  }

  @override
  String planEachPayFrom(String amount, String date) {
    return '$date-с эхлэн орлогын үе бүрт $amount';
  }

  @override
  String planEachPay(String amount) {
    return 'орлогын үе бүрт $amount';
  }

  @override
  String planThisMonth(String amount) {
    return 'энэ сард $amount';
  }

  @override
  String planThisPay(String amount) {
    return 'энэ орлогын үед $amount';
  }

  @override
  String planPaidFromArchived(String account) {
    return '$account дансыг архивласан тул энэ төлбөр ямар ч төсөөлөлд харагдахгүй';
  }

  @override
  String planEachPayOf(String amount, String name) {
    return 'орлогын үе бүрт $amount · $name';
  }

  @override
  String planAboutThisMonth(String amount) {
    return 'энэ сард ойролцоогоор $amount';
  }

  @override
  String planAboutThisPay(String amount) {
    return 'энэ орлогын үед ойролцоогоор $amount';
  }

  @override
  String planStillFor(String amount, String start, String end) {
    return '$start–$end хугацаанд $amount хуваарилах хэрэгтэй хэвээр';
  }

  @override
  String planPlusNext(String amount) {
    return 'дээр нь дараагийнхад ойролцоогоор $amount';
  }

  @override
  String get planNoCarry => 'үлдсэн нь хуваарилаагүй мөнгө рүү буцна';

  @override
  String planWentBack(String amount) {
    return 'өмнөх сараас үлдсэн $amount хуваарилаагүй мөнгө рүү буцсан';
  }

  @override
  String planDue(String amount, String date) {
    return '$amount, төлөх өдөр: $date';
  }

  @override
  String planWasDue(String amount, String date) {
    return '$amount, төлөх өдөр өнгөрсөн: $date';
  }

  @override
  String planBy(String amount, String date) {
    return '$amount, эцсийн өдөр: $date';
  }

  @override
  String planPaidOn(String date) {
    return 'төлсөн: $date';
  }

  @override
  String get planTotal => 'Нийт';

  @override
  String get planOnTrack => 'хэвийн явж байна';

  @override
  String planShort(String amount) {
    return '$amount дутуу';
  }

  @override
  String get planPaidFromGoneShort => 'Төлдөг дансыг архивласан';

  @override
  String planOtherRowsShort(String amount) {
    return '$amount тооцогдоогүй';
  }

  @override
  String get planEditTip => 'Дарж төлөвлөгөөг өөрчлөх';

  @override
  String get planKeyBank => 'Банк';

  @override
  String get planKeyCash => 'Бэлэн мөнгө';

  @override
  String get planKeyCashBank => 'Бэлэн мөнгө ба банк';

  @override
  String get planKeyOverspent => 'Хэтэрсэн';

  @override
  String planSumFromMonth(String month) {
    return '$monthын үлдэгдэл';
  }

  @override
  String get planSumHadBefore => 'Төсөв эхлэхэд байсан мөнгө';

  @override
  String get planSumExchanged => 'Валют сольсон';

  @override
  String get planSumAdded => 'Нэмсэн дансууд';

  @override
  String budgetUsesAll(String left, String was) {
    return 'Таны төсөв одоо дансанд тань байгаа бүх мөнгийг ашиглана. Танд хуваарилаагүй $left байна, $was биш.';
  }

  @override
  String budgetUsesAllOver(String over) {
    return 'Таны төсөв одоо дансанд тань байгаа бүх мөнгийг ашиглана. Төсөв $over-өөр хэт хуваарилагдсан байна.';
  }

  @override
  String budgetUsesAllOf(String budget, String left, String was) {
    return '$budget: төсөв одоо дансанд байгаа бүх мөнгийг ашиглана. Хуваарилаагүй $left байна, $was биш.';
  }

  @override
  String budgetUsesAllOverOf(String budget, String over) {
    return '$budget: төсөв одоо дансанд байгаа бүх мөнгийг ашиглана. Төсөв $over-өөр хэт хуваарилагдсан байна.';
  }

  @override
  String budgetFixedIn(String twice, String left, String was) {
    return 'BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа тооцсон байсан. Танд хуваарилаагүй $left байна, $was биш.';
  }

  @override
  String budgetFixedInOver(String twice, String over) {
    return 'BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа тооцсон байсан. Таны төсөв $over-өөр хэт хуваарилагдсан байна.';
  }

  @override
  String budgetFixedOut(String twice, String left, String was) {
    return 'BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа хассан байсан. Танд хуваарилаагүй $left байна, $was биш.';
  }

  @override
  String budgetFixedOutOver(String twice, String over) {
    return 'BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа хассан байсан. Таны төсөв $over-өөр хэт хуваарилагдсан байна.';
  }

  @override
  String budgetFixedInOf(String budget, String twice, String left, String was) {
    return '$budget: BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа тооцсон байсан. Танд хуваарилаагүй $left байна, $was биш.';
  }

  @override
  String budgetFixedInOverOf(String budget, String twice, String over) {
    return '$budget: BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа тооцсон байсан. Энэ төсөв $over-өөр хэт хуваарилагдсан байна.';
  }

  @override
  String budgetFixedOutOf(
    String budget,
    String twice,
    String left,
    String was,
  ) {
    return '$budget: BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа хассан байсан. Танд хуваарилаагүй $left байна, $was биш.';
  }

  @override
  String budgetFixedOutOverOf(String budget, String twice, String over) {
    return '$budget: BetterBudget-ийн алдаанаас болж $twice-ийг хоёр удаа хассан байсан. Энэ төсөв $over-өөр хэт хуваарилагдсан байна.';
  }

  @override
  String get planSumFromPay => 'Өмнөх орлогын үеийн үлдэгдэл';

  @override
  String planSpentMonthLoose(String month, String spent, String loose) {
    return '$monthын зарлага: $spent, үүнээс $loose нь ангилалгүй';
  }

  @override
  String planSpentThisPayLoose(String spent, String loose) {
    return 'Энэ орлогын үеийн зарлага: $spent, үүнээс $loose нь ангилалгүй';
  }

  @override
  String planSpentPayLoose(String spent, String loose) {
    return 'Тэр орлогын үеийн зарлага: $spent, үүнээс $loose нь ангилалгүй';
  }

  @override
  String planSpentMonth(String month, String spent) {
    return '$monthын зарлага: $spent';
  }

  @override
  String planSpentThisPay(String spent) {
    return 'Энэ орлогын үеийн зарлага: $spent';
  }

  @override
  String planSpentPay(String spent) {
    return 'Тэр орлогын үеийн зарлага: $spent';
  }

  @override
  String planSumShortFromMonth(String month) {
    return '$monthын дутагдал';
  }

  @override
  String get planSumShortFromPay => 'Өмнөх орлогын үеийн дутагдал';

  @override
  String get planSumOldDebt => 'Төлсөн хуучин карт, зээлийн өр';

  @override
  String get planSumLaterMonth => 'Дараагийн саруудад хуваарилсан';

  @override
  String get planSumLaterPay => 'Дараагийн цалингийн үеүдэд хуваарилсан';

  @override
  String get planKeyNotAssigned => 'Хуваарилаагүй';

  @override
  String get planKeyNotBegun =>
      'Ангилалд мөнгө хуваарилсны дараагаас тэр ангиллын зарлага тооцогдож эхэлнэ.';

  @override
  String planBeganMovedBack(String date) {
    return 'төсөв одоо эхлэх өдөр: $date, тэр өдрөөс хойшхи зарлага ангилалдаа тооцогдоно';
  }

  @override
  String planAssignedTo(String amount, String category) {
    return '$category ангилалд $amount хуваарилсан';
  }

  @override
  String planKeyBeganInside(String date) {
    return 'Төсөв эхэлсэн өдөр $date. Түүнээс өмнөх орлого, зарлага тооцогдохгүй.';
  }

  @override
  String get planMoveNothingFrom =>
      'Энэ валютаар шилжүүлэх мөнгөтэй өөр ангилал алга, хуваарилаагүй мөнгө ч алга.';

  @override
  String get planKeyOver => 'Илүү хуваарилсан';

  @override
  String get planKeyOverSpent => 'Төсөв хэтэрсэн';

  @override
  String planKeyOverCarriedMonth(String month) {
    return '$monthын дутагдал үлдсэн';
  }

  @override
  String get planKeyOverCarriedPay => 'Өмнөх орлогын үеийн дутагдал үлдсэн';

  @override
  String get planKeyOverMixed => 'Хэт хуваарилсан';

  @override
  String planKeyOverAssignedPart(String amount) {
    return '$amount илүү хуваарилсан';
  }

  @override
  String planKeyOverSpentPart(String amount) {
    return '$amount хэтэрсэн';
  }

  @override
  String planKeyOverExchangedPart(String amount) {
    return '$amount валют сольсон';
  }

  @override
  String planKeyOverLoosePart(String amount) {
    return '$amount ангилаагүй';
  }

  @override
  String planKeyOverCarriedMonthPart(String amount, String month) {
    return '$monthын дутагдал $amount';
  }

  @override
  String planKeyOverCarriedPayPart(String amount) {
    return 'Өмнөх орлогын үеийн дутагдал $amount';
  }

  @override
  String get planFill => 'Ангиллуудыг дүүргэх';

  @override
  String planFilledCount(int count) {
    return '$count ангиллыг дүүргэлээ';
  }

  @override
  String get planReduce => 'Хэт хуваарилалтыг засах';

  @override
  String planReduceIn(String symbol) {
    return '$symbol хэт хуваарилалтыг засах';
  }

  @override
  String get planFixHint => 'Аль ангилалд бага мөнгө өгөхөө сонгоно уу.';

  @override
  String planTakeShort(String amount) {
    return 'Хэт хуваарилсан хэвээр: $amount';
  }

  @override
  String get planTakeEven => 'Одоо хэт хуваарилаагүй';

  @override
  String planTakeSpare(String amount) {
    return 'Хуваарилаагүй: $amount';
  }

  @override
  String planTakeLeft(String amount) {
    return '$amount үлдсэн';
  }

  @override
  String get planTakeFill => 'Энэ ангиллыг хэрэгтэй хэмжээгээр бууруулах';

  @override
  String planTakePast(String amount) {
    return 'Үлдсэнээс $amount-өөр их';
  }

  @override
  String planTakeConfirm(String amount) {
    return '$amount-өөр бууруулах';
  }

  @override
  String planTook(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангиллыг $amount-өөр бууруулсан',
    );
    return '$_temp0';
  }

  @override
  String ledgerWaitingTip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count гүйлгээнд ангилал сонгоогүй байна',
    );
    return '$_temp0';
  }

  @override
  String planFilled(int count, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангилалд $amount хуваариллаа',
    );
    return '$_temp0';
  }

  @override
  String planSetUndo(String category) {
    return '$category ангиллын төлөвлөгөө';
  }

  @override
  String planRemoveUndo(String category) {
    return '$category ангиллын төлөвлөгөөг арилгалаа';
  }

  @override
  String planWentBackPay(String amount) {
    return 'өмнөх орлогын үеэс үлдсэн $amount хуваарилаагүй мөнгө рүү буцсан';
  }

  @override
  String planWentBackOn(String amount, String date) {
    return '$amount хуваарилаагүй мөнгө рүү буцсан, огноо: $date';
  }

  @override
  String planReturns(String amount, String category) {
    return 'Буцсан $amount $category ангилалд эргэж орох тул хуваарилаагүй мөнгө төдий хэмжээгээр буурна';
  }

  @override
  String get planMoneyCurrency => 'Валют';

  @override
  String planMoneyUndo(String category) {
    return '$category ангиллын данснууд';
  }

  @override
  String planMoneyCurrencyUndo(String category, String symbol) {
    return '$category ангилал одоо $symbol валюттай';
  }

  @override
  String planMoneyChange(String amount) {
    return 'Валютыг өөрчилбөл түүнд хуваарилсан $amount хуваарилаагүй мөнгө рүү буцаж, төлөвлөгөө нь арилна';
  }

  @override
  String planMoneyChangeAmount(String amount) {
    return 'Валютыг өөрчилбөл түүнд хуваарилсан $amount хуваарилаагүй мөнгө рүү буцна';
  }

  @override
  String get planMoneyChangePlan => 'Валютыг өөрчилбөл төлөвлөгөө нь арилна';

  @override
  String planMoneyRestOne(
    String held,
    String account,
    String category,
    String rest,
  ) {
    return '$account дансны $held нь $category ангиллынх. Тэнд байгаа $rest нь ямар ч ангилалд ороогүй.';
  }

  @override
  String planOtherRows(int count, String amount, String symbol, String other) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$amount ($count гүйлгээ) энд тооцогдоогүй (энэ ангилал $symbol валюттай); $other хуваарилаагүй мөнгөнөөс хасагдсан',
    );
    return '$_temp0';
  }

  @override
  String get planEdit => 'Засах';

  @override
  String get emojiChoose => 'Эможи сонгох';

  @override
  String get emojiChange => 'Эможиг солих';

  @override
  String get emojiGroupBudget => 'Төсөвт';

  @override
  String get emojiGroupSmileys => 'Царай, сэтгэл';

  @override
  String get emojiGroupPeople => 'Хүмүүс';

  @override
  String get emojiGroupNature => 'Амьтан, байгаль';

  @override
  String get emojiGroupFood => 'Хоол, ундаа';

  @override
  String get emojiGroupTravel => 'Аялал, газар';

  @override
  String get emojiGroupActivities => 'Спорт, зугаа';

  @override
  String get emojiGroupObjects => 'Эд зүйлс';

  @override
  String get emojiGroupSymbols => 'Тэмдэг';

  @override
  String get emojiGroupFlags => 'Туг';

  @override
  String get emojiFind => 'Эможи хайх: мах, машин, бэлэг…';

  @override
  String emojiNoneFound(String typed) {
    return '“$typed” гэсэн эможи олдсонгүй.';
  }

  @override
  String get emojiNone => 'Эможигүй';

  @override
  String planFundOverAssigned(String amount) {
    return 'Таны төсөв $amount-өөр хэт хуваарилагдсан байна.';
  }

  @override
  String planMonthOutgrown(String amount) {
    return 'Таны төсөв одоо сард $amount болсон байна.';
  }

  @override
  String get planMonthWrong => 'Дүнгээ оруулаарай, жишээ нь 2,000,000.';

  @override
  String get planRateWrong =>
      'Хүүгийн хувийг оруулаарай, жишээ нь 2 эсвэл 2.5.';

  @override
  String get planNotPayingExtraYet => 'Одоохондоо илүү төлөхгүй';

  @override
  String planFundAssign(String amount, String category) {
    return '«$category» ангилалд $amount хуваарилах';
  }

  @override
  String get planInMonthQ => 'Сарын зардалд тооцох уу?';

  @override
  String get planInMonthYesMeans =>
      'Хуримтлал хуудсан дээрх нэг сарын зардалд үүнийг тооцно.';

  @override
  String get planInMonthNoMeans =>
      'Тооцохгүй, жишээ нь картаар авсан зүйл өөрийн ангилалд орсон бол картын төлбөр.';

  @override
  String get planNo => 'Үгүй';

  @override
  String get planYes => 'Тийм';

  @override
  String get planNothingSet => 'тогтоогоогүй';

  @override
  String get planAmountVaries =>
      'Дүн нь өөрчлөгддөг байсан ч зүгээр. Дараа нь засаж болно.';

  @override
  String get planRollover => 'Үлдсэн мөнгө шилжих үү?';

  @override
  String get planRolloverTip =>
      'Зарцуулаагүй мөнгө ангилалдаа үлдэх эсэх. Жишээ нь, сар дуусахад Хүнс ангилалд ₮20,000 үлджээ. Тийм: ₮20,000 Хүнс ангилалд үлдэнэ. Үгүй: ₮20,000 хуваарилаагүй мөнгө рүү буцна.';

  @override
  String get planRolloverTipPay =>
      'Зарцуулаагүй мөнгө ангилалдаа үлдэх эсэх. Жишээ нь, орлогын үе дуусахад Хүнс ангилалд ₮20,000 үлджээ. Тийм: ₮20,000 Хүнс ангилалд үлдэнэ. Үгүй: ₮20,000 хуваарилаагүй мөнгө рүү буцна.';

  @override
  String get planPaidFromNoneSpend =>
      'Данс сонгосноор энэ зарлага тухайн дансны төсөөллөөс өдөр бүр хасагдана.';

  @override
  String planPaidFromSaveHint(String account) {
    return 'Төлбөр эсвэл бичлэг зарцуулах хүртэл $account дансанд хэвээр байх тул төсөөлөл түүнд хүрэхгүй.';
  }

  @override
  String get planStopAt => 'Хуримтлах дээд хэмжээ';

  @override
  String get planNoLimit => 'хязгааргүй';

  @override
  String get planStopAtHint => 'Энэ хэмжээнд хүрэхэд цааш хуваарилахаа болино.';

  @override
  String get planAmount => 'Дүн';

  @override
  String get planLabelDueDate => 'Төлөх өдөр';

  @override
  String get planAmountPerMonth => 'Сарын дүн';

  @override
  String get planSetAsideOften => 'Энэ мөнгийг хэр олон удаа тусгаарлах вэ';

  @override
  String get planDueOften => 'Энэ төлбөрийг хэр олон удаа төлөх вэ';

  @override
  String get planNeedOften => 'Энэ мөнгө хэр олон удаа хэрэгтэй вэ';

  @override
  String get planHowOften => 'Давтамж';

  @override
  String get planOnce => 'Нэг удаа';

  @override
  String planRepeatDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count өдөр тутам',
      one: 'Өдөр бүр',
    );
    return '$_temp0';
  }

  @override
  String planRepeatWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count долоо хоног тутам',
      one: 'Долоо хоног бүр',
    );
    return '$_temp0';
  }

  @override
  String get planEveryPayday => 'Орлого орох бүрт';

  @override
  String planEveryPaydayOf(String name) {
    return 'Орлого орох бүрт · $name';
  }

  @override
  String get planEveryPayPeriod => 'Орлогын үе бүрт';

  @override
  String planEveryPayPeriodOf(String name) {
    return 'Орлогын үе бүрт · $name';
  }

  @override
  String get planEveryCustom => 'Өөрөө тохируулах…';

  @override
  String get planCustomOn => 'Өөрөө тохируулсан';

  @override
  String get planRepeatEvery => 'Хэд тутам';

  @override
  String get planOnWeekdays => 'Гарагууд';

  @override
  String get planWeekdaysHint =>
      'Өдрүүдээ сонгоно уу; сонгоогүй бол огнооны гараг.';

  @override
  String get planOnLabel => 'Өдөр';

  @override
  String get planDayOfMonth => 'Сарын өдрөөр';

  @override
  String get planAWeekday => 'Гарагаар';

  @override
  String get planNthFirst => 'эхний';

  @override
  String get planNthSecond => 'хоёр дахь';

  @override
  String get planNthThird => 'гурав дахь';

  @override
  String get planNthFourth => 'дөрөв дэх';

  @override
  String get planNthLast => 'сүүлийн';

  @override
  String get planWeekdayNames => 'Даваа|Мягмар|Лхагва|Пүрэв|Баасан|Бямба|Ням';

  @override
  String get planStarts => 'Эхлэх';

  @override
  String get planStartsThisMonth => 'Энэ сараас';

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
          '$first-аас $last хүртэлх $count төлбөр өнөөдрөөс өмнө тул хугацаа хэтэрсэн гэж харагдана: нийт $total.',
      one:
          '$first-ны төлбөр өнөөдрөөс өмнө тул хугацаа хэтэрсэн гэж харагдана: $total.',
    );
    return '$_temp0';
  }

  @override
  String planFirstBill(String date) {
    return 'Эхний төлбөр $date';
  }

  @override
  String get planEnds => 'Дуусах';

  @override
  String get planEndsNever => 'Дуусахгүй';

  @override
  String get planEndsOn => 'Өдрөөр';

  @override
  String get planEndsAfter => 'Тоогоор';

  @override
  String get planEndsTimes => 'удаагийн дараа';

  @override
  String planEndsBeforeFirst(String end, String first) {
    return 'Энэ $end-нд дуусна. Энэ нь эхний төлбөрийн өдөр болох $first-өөс өмнө тул нэг ч төлбөр төлөвлөгдөхгүй.';
  }

  @override
  String planEndsBeforeNext(String end, String first) {
    return 'Энэ $end-нд дуусна. Энэ нь дараагийн төлбөрийн өдөр болох $first-өөс өмнө тул цаашид төлбөр төлөвлөгдөхгүй.';
  }

  @override
  String planNoPayments(String amount, String end, String first) {
    return '$amount · $end-нд дуусна. Энэ нь эхний төлбөрийн өдөр болох $first-өөс өмнө тул нэг ч төлбөр байхгүй';
  }

  @override
  String planEnded(String amount, String date) {
    return '$amount · дууссан өдөр: $date';
  }

  @override
  String get planTwiceAMonth => 'Сард хоёр удаа';

  @override
  String get planFirstDay => 'Эхний төлөх өдөр';

  @override
  String get planSecondDay => 'Хоёр дахь төлөх өдөр';

  @override
  String get planOnDates => 'Эдгээр өдрүүдэд…';

  @override
  String get planUnitDays => 'өдөр';

  @override
  String get planUnitWeeks => 'долоо хоног';

  @override
  String get planUnitMonths => 'сар';

  @override
  String get planUnitYears => 'жил';

  @override
  String get planDatesLabel => 'Өдрүүд';

  @override
  String planDatesAYear(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'жилд $count удаа',
      zero: 'Эдгээр өдрүүдэд',
    );
    return '$_temp0';
  }

  @override
  String get planDaysAfterPay => 'хоногийн дараа, орлого орох өдрөөс';

  @override
  String get planOnPayday => 'орлого орох өдөр';

  @override
  String get planWeekendKeep => 'Тэр өдөртөө';

  @override
  String get planWeekendBefore => 'Амралтын өдрөөс өмнө';

  @override
  String get planWeekendAfter => 'Амралтын өдрийн дараа';

  @override
  String planPaidFromHint(String account, String date) {
    return 'Төлбөр $account дансны төсөөлөлд харагдана, огноо: $date. Төлөгдсөн үед нь та тэнд бүртгэнэ.';
  }

  @override
  String planPaidFromHintNone(String account) {
    return 'Огноогоо оруулбал төлбөр $account дансны төсөөлөлд харагдана.';
  }

  @override
  String get planRowWillRead => 'Мөр ингэж харагдана';

  @override
  String get planPaidFromChoose => 'Данс сонгох';

  @override
  String get planPaidFromWanted =>
      'Аль данснаас төлөхийг сонгоно уу. Ижил валютын аль ч данс төлж болно.';

  @override
  String planPaidFromSpendHint(String account) {
    return 'Үлдэгдэл нь $account дансны төсөөллөөс өдөр бүр хасагдана.';
  }

  @override
  String planSpendingFromBudget(String amount) {
    return 'төсвөөс $amount зарлага';
  }

  @override
  String planPaidFromGone(String account) {
    return '$account данснаас төлдөг, тэр данс архивласан: төсөөлөлд харахын тулд өөр данс сонгоно уу';
  }

  @override
  String planTakeOut(String amount, String date) {
    return '$date-ны дотор ойролцоогоор $amount бэлнээр авах хэрэгтэй';
  }

  @override
  String get planAccountPaidFrom => 'Төлөх данс:';

  @override
  String get planLabelPaidFrom => 'Төлөх данс';

  @override
  String planUpTo(String amount) {
    return 'дээд хэмжээ $amount';
  }

  @override
  String planSetAsideAmount(String amount) {
    return '$amount хуваарилж дууссан';
  }

  @override
  String planEditedUndo(String category) {
    return '$category ангиллын өөрчлөлт';
  }

  @override
  String get setupCurrencySearch => 'Валют хайх';

  @override
  String get setupCurrencyNoMatch => 'Ийм нэртэй валют алга';

  @override
  String get ledgerIncome => 'Орлого';

  @override
  String payStopped(String name) {
    return '$name (зогссон, өнгөрсөн өдрүүд хэвээр)';
  }

  @override
  String planIncomeUncategorized(String amount) {
    return 'Өөр $amount орж ирсэн ч Ангилаагүй хэвээр байна: энд тооцохын тулд Орлого-д ангилна уу.';
  }

  @override
  String planIncomeLine(String amounts) {
    return 'Орлого: $amounts';
  }

  @override
  String rowsNewCategoryRefundNote(String category) {
    return 'Орсон мөнгө $category ангилалд буцаалт болж тооцогдоно. Орлого бол Орлого-г сонгоно.';
  }

  @override
  String ledgerPayReplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'гараар товлосон $count орлогыг орлууллаа',
      one: 'гараар товлосон орлогыг орлууллаа',
    );
    return '$_temp0';
  }

  @override
  String ledgerPayCountedOnce(String date) {
    return '$date өдрийн орлого тул нэг удаа тооцлоо';
  }

  @override
  String ledgerPayAlreadyExpected(String amount, String date) {
    return '$date өдөр $amount орохоор аль хэдийн тооцсон';
  }

  @override
  String get ledgerPayItsExtra => 'Энэ нэмэлт орлого';

  @override
  String get ledgerPayItsTheSame => 'Энэ яг тэр орлого';

  @override
  String ledgerPayCountedAs(String date) {
    return '$date өдрийн орлого тул нэг удаа тооцлоо';
  }

  @override
  String ledgerPayCountedBesides(String date) {
    return '$date өдрийн орлогоос тусад нь тооцлоо';
  }

  @override
  String get setupYourAccounts => 'Таны дансууд';

  @override
  String get setupAddTracked => 'Хөтлөхийг хүсэж байгаа дансуудаа нэмээрэй.';

  @override
  String get setupNeverConnects =>
      'BetterBudget таны банктай хэзээ ч холбогдохгүй. Банкны апп дээр харагдаж байгаа дүнг та өөрөө оруулна.';

  @override
  String get setupBalancesAsOf => 'Үлдэгдлийн огноо';

  @override
  String get setupDateChanged => 'Үлдэгдлийн огноо өөрчлөгдлөө';

  @override
  String get setupOwedTodayHint =>
      'Өнөөдөр хийсэн, банк хараахан харуулаагүй гүйлгээ энэ дүнд ороогүй.';

  @override
  String get setupEverydayQ => 'Өдөр тутмын зардлаа юугаар төлдөг вэ?';

  @override
  String get setupEverydayBank => 'Картаар, QR-аар эсвэл шилжүүлгээр';

  @override
  String get setupEverydayBoth => 'Аль алинаар нь';

  @override
  String get setupNoCashWarning =>
      'Танд бэлэн мөнгөний данс алга. АТМ-аас авсан мөнгө авсан өдрөө зарцуулсан мэт харагдаж, түрийвчин дэх бэлэн мөнгө тоологдохгүй.';

  @override
  String get setupAddCashAccount => 'Бэлэн мөнгөний данс нэмэх';

  @override
  String get setupOpenLedger => 'Тохиргоог дуусгах';

  @override
  String setupRemoveAccount(String name) {
    return 'Хасах: $name';
  }

  @override
  String get setupEverydayCash => 'Бэлнээр';

  @override
  String setupStartCashHint(String zero) {
    return 'Түрийвчиндээ одоо байгаа мөнгөө тоолоорой · хоосон бол $zero-оос эхэлнэ';
  }

  @override
  String get setupFinished => 'Тохиргоо дууслаа';

  @override
  String get setupStepAccounts => 'Дансууд';

  @override
  String get setupStepPay => 'Орлого';

  @override
  String get setupContinue => 'Үргэлжлүүлэх';

  @override
  String get setupBack => 'Буцах';

  @override
  String get setupAmountDeposited =>
      'Татвар суутгасны дараа дансанд бодитоор орж ирэх дүнг бичнэ үү.';

  @override
  String get payTipName =>
      'Энэ орлогыг юу гэж нэрлэх вэ, жишээ нь «Женний ажил» эсвэл «Хүүхдийн тэтгэлэг». Төсөв болон төсөөлөлд энэ нэрээр харагдана.';

  @override
  String get payTipPaidInto =>
      'Энэ мөнгө орж ирэх данс. Банк тань мөнгийг оруулдаг дансыг сонгоно уу. Бэлнээр авсан мөнгө нь бэлэн мөнгөний данс руу орох тусдаа орлого.';

  @override
  String get payTipFrom =>
      'Танд хэн төлдөг вэ. Апп үүгээр таны өмнөх орлогуудыг олж, дүнгийн доор харуулдаг.';

  @override
  String get payTipAmountIs =>
      'Орлого бүрт ойролцоогоор ижил дүн ирдэг бол «Ихэвчлэн ижил» гэж сонгоно. Цагаар, бэлэн мөнгөний ажлаар, борлуулалтаар шиг өөрчлөгддөг бол «Өөрчлөгддөг» гэж сонгоно.';

  @override
  String get payTipAmountSame =>
      'Татвар суутгасны дараа дансанд орж ирэх дүнг тухайн дансны валютаар бичнэ үү. Банк хөрвүүлдэг бол банкны оруулсан хөрвүүлсэн дүнг бичнэ.';

  @override
  String get payTipAmountVaries =>
      'Дансанд орж ирнэ гэж найдаж болох хамгийн бага дүнг, татвар суутгасны дараа, тухайн дансны валютаар бичнэ үү. Төсөөлөл үүнийг баттай гэж тооцдог бөгөөд орлого орох өдөр их орж ирэх нь дутуу орохоос дээр. Нэмэлтийг оруулахгүй: тогтсон өдөр ирдэг урамшууллыг тусдаа тогтмол орлого болгож болно.';

  @override
  String get payTipHowOften =>
      'Энэ мөнгө хэр олон удаа ирэх вэ. Тогтсон хоёр өдөр, жишээ нь аванс болон үлдсэнийг авдаг бол «Сард хоёр удаа»-г сонгоно.';

  @override
  String get payTipHowOftenOrNone =>
      'Энэ мөнгө хэр олон удаа ирэх вэ. Тогтсон хоёр өдөр, жишээ нь аванс болон үлдсэнийг авдаг бол «Сард хоёр удаа»-г сонгоно. Тогтсон өдөргүй ирдэг бол «Тогтсон өдөргүй»-г сонгоно.';

  @override
  String get payTipFirstPayday =>
      'Танд мэдэгдэж буй орлого орох өдөр, боломжтой бол дараагийнх. Төсөөлөл энэ өдрөөс эхлэн орлого орох өдөр бүрийг тооцно.';

  @override
  String get payTipEnds =>
      'Гэрээ дуусах мэт орлого зогсохгүй л бол «Дуусахгүй»-г хэвээр үлдээнэ.';

  @override
  String get payTipWeekend =>
      'Орлого орох өдөр амралтын өдөр таарвал төсөөлөл түүнийг амралтаас өмнө, дараа нь аваачих уу, эсвэл тэр өдөртөө үлдээх үү гэдгийг энд сонгоно.';

  @override
  String get payTipNoSetDay =>
      'Мөнгө тогтсон өдөргүй ирдэг бол үүнийг сонгоно. Төсөөлөл үүнийг хүлээхгүй. Орж ирэхэд нь Орлого гэж тэмдэглэнэ үү.';

  @override
  String get planWeekdaysHintPay =>
      'Өдрүүдээ сонгоно уу; сонгоогүй бол эхний орлого орох өдрийн гараг.';

  @override
  String get setupCardForecast => 'Төсөөлөл';

  @override
  String get setupCardBudget => 'Төсөв';

  @override
  String setupCardForecastLine(String amount, String date) {
    return '$date-нд $amount орж ирнэ гэж харуулна, түүнээс хойш орлого орох өдөр бүр.';
  }

  @override
  String setupCardForecastLineMin(String amount, String date) {
    return '$date-нд хамгийн багадаа $amount орж ирнэ гэж харуулна, түүнээс хойш орлого орох өдөр бүр.';
  }

  @override
  String setupCardBudgetLine(String amount) {
    return 'Сард $amount-ийг таны орлого гэж тооцно.';
  }

  @override
  String setupCardBudgetLineMin(String amount) {
    return 'Сард хамгийн багадаа $amount-ийг таны орлого гэж тооцно.';
  }

  @override
  String get setupPayNeedsAccount =>
      'Орлого банкны данс эсвэл бэлэн мөнгөний дансанд орно. Тогтмол орлогоо тохируулахын тулд «Дансууд» алхамд нэгийг нэмээрэй.';

  @override
  String setupCardForecastSplit(String amounts, String date) {
    return '$date-аас эхлэн $amounts орж ирнэ гэж харуулна.';
  }

  @override
  String setupCardBudgetEachPayday(String amount) {
    return 'Тухайн сард орох өдөр бүрийн $amount-ийг таны орлого гэж тооцно.';
  }

  @override
  String setupCardBudgetEachPaydayMin(String amount) {
    return 'Тухайн сард орох өдөр бүрийн хамгийн багадаа $amount-ийг таны орлого гэж тооцно.';
  }

  @override
  String get setupNoRegularPayLine => 'Тогтмол орлогогүй';

  @override
  String setupCardForecastEnds(String amount, String date) {
    return '$date-нд $amount орж ирнэ гэж харуулна, дуустал орлого орох өдөр бүр.';
  }

  @override
  String setupCardForecastEndsMin(String amount, String date) {
    return '$date-нд хамгийн багадаа $amount орж ирнэ гэж харуулна, дуустал орлого орох өдөр бүр.';
  }

  @override
  String phoneBehindSince(String date) {
    return 'Энэ утас $date өдрөөс хойш бусад утас, компьютерын өөрчлөлтийг авч чадаагүй байна. Энд байгаа дүнд зарим нь ороогүй байж магадгүй.';
  }

  @override
  String phoneFromMacToday(String time) {
    return 'Компьютероос өнөөдөр $time';
  }

  @override
  String phoneFromMacOn(String date, String time) {
    return 'Компьютероос $date $time';
  }

  @override
  String phoneWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count гүйлгээ таны компьютерт хараахан ороогүй байна',
    );
    return '$_temp0';
  }

  @override
  String get phoneCouldntChange =>
      'Энэ гүйлгээг өөрчилж чадсангүй. Дахин оролдоно уу.';

  @override
  String get phoneWaitingTitle => 'Компьютерт хараахан ороогүй';

  @override
  String phoneOwed(String amount) {
    return 'Өр $amount';
  }

  @override
  String phoneLeftNow(String left) {
    return 'Одоо $left үлдсэн';
  }

  @override
  String phoneLeftAfter(String left, String after) {
    return 'Одоо $left үлдсэн · үүний дараа $after';
  }

  @override
  String get phoneEnterAmount => 'Дүн оруулна уу';

  @override
  String get phoneEnterPayee => 'Харилцагч оруулна уу';

  @override
  String get phoneDeleteDigit => 'Сүүлийн цифрийг устгах';

  @override
  String get phonePadPlus => 'Нэмэх';

  @override
  String get phonePadMinus => 'Хасах';

  @override
  String get phonePadTimes => 'Үржих';

  @override
  String get phonePadDivide => 'Хуваах';

  @override
  String get phonePadByZero => 'Тоог 0-д хуваах боломжгүй.';

  @override
  String get phonePadTooBig => 'Энэ нийлбэр дүн байхад хэт их байна.';

  @override
  String get phonePadBelowZero => 'Энэ нийлбэр тэгээс бага гарч байна.';

  @override
  String get ledgerFolderLabel => 'Хадгалагдаж буй газар';

  @override
  String get ledgerFolderChoose => 'Дэвтрээ хавтас руу зөөх…';

  @override
  String get ledgerFolderPickButton => 'Энд зөөх';

  @override
  String get ledgerFolderNote =>
      'Google Drive, OneDrive, Box эсвэл Dropbox-ын энэ компьютер дээрх хавтас руу зөөвөл дэвтэр тань тэнд шифрлэгдэн хадгалагдаж, өөрчлөлт бүрийн дараа дахин хадгалагдана.';

  @override
  String ledgerFolderCopied(String folder, String when) {
    return '$folder · $when';
  }

  @override
  String ledgerFolderFailing(String folder, String when) {
    return '$folder · хуулж чадсангүй · сүүлийнх нь $when';
  }

  @override
  String ledgerFolderFailingNone(String folder) {
    return '$folder · хуулж чадсангүй';
  }

  @override
  String get ledgerFolderChange => 'Өөр хавтас руу зөөх…';

  @override
  String get ledgerFolderStop => 'Энэ компьютер руу буцааж зөөх';

  @override
  String ledgerFolderKept(String folder) {
    return 'Дэвтэр тань $folder хавтас руу зөөгдлөө';
  }

  @override
  String ledgerFolderStopped(String folder) {
    return 'Дэвтэр тань энэ компьютерт буцаж ирлээ · $folder доторх файл тэндээ үлдэнэ';
  }

  @override
  String get ledgerFolderCouldnt => 'Тэр хавтас руу зөөж чадсангүй';

  @override
  String get ledgerFolderHere => 'Энэ компьютер';

  @override
  String get phoneKeyTitle => 'Сэргээх түлхүүрээ оруулна уу';

  @override
  String get phoneKeyBody =>
      'Дэвтрээ компьютер дээрээ үүсгэх үед танд харуулсан 25 тэмдэгт. Энэ утас дэвтрийг тань уншихын тулд нэг удаа хэрэгтэй.';

  @override
  String get phoneFolderTitle => 'Таны дэвтэр хаана байна вэ?';

  @override
  String get phoneFolderBody =>
      'Компьютер дээрээ дэвтрээ зөөсөн хавтсыг сонгоно уу. Тэндхийн Тохиргооны «Хадгалагдаж буй газар» мөрөнд нэр нь бий.';

  @override
  String get phoneFolderChoose => 'Хавтас сонгох';

  @override
  String get phoneNoLedger => 'Тэр хавтаст дэвтэр алга';

  @override
  String phoneNoLedgerBody(String file) {
    return 'Хавтаст $file нэртэй файл байх ёстой. Компьютер тань хадгалснаас хойш ирэхэд нэг минут орчим болж магадгүй.';
  }

  @override
  String get phoneKeyDoesntOpen =>
      'Тэр сэргээх түлхүүр энэ хавтас дахь дэвтрийг нээхгүй байна';

  @override
  String get phoneEnterKeyAgain => 'Түлхүүрийг дахин оруулах';

  @override
  String get phoneCantRead => 'Энэ хавтас дахь дэвтрийг уншиж чадсангүй';

  @override
  String get phoneCantReadBody =>
      'Үүнийг энэ утсан дээрхээс шинэ BetterBudget хадгалсан байж магадгүй.';

  @override
  String get phoneTryAgain => 'Дахин оролдох';

  @override
  String get phoneChooseAnother => 'Өөр хавтас сонгох';

  @override
  String get ledgerFolderAlert => 'Дэвтрийг тань хавтсанд нь хадгалж чадсангүй';

  @override
  String phoneDue(String date) {
    return 'Төлөх өдөр $date';
  }

  @override
  String phoneOverNow(String over) {
    return '$over-өөр хэтэрсэн';
  }

  @override
  String phoneOverAfter(String left, String over) {
    return 'Одоо $left үлдсэн · үүний дараа $over-өөр хэтэрнэ';
  }

  @override
  String phoneOverBoth(String over, String after) {
    return '$over-өөр хэтэрсэн · үүний дараа $after-өөр';
  }

  @override
  String get phoneChooseAccount => 'Данс сонгоно уу';

  @override
  String get phoneMoveToAccount => 'Өөр данс руу шилжүүлэх';

  @override
  String phoneTransferTo(String account) {
    return '→ $account';
  }

  @override
  String get phoneFrom => 'Шилжүүлэх данс';

  @override
  String phoneTransferAfter(String account, String amount) {
    return '$account · үүний дараа $amount';
  }

  @override
  String phoneTransferOwedAfter(String account, String amount) {
    return '$account · үүний дараа $amount өртэй';
  }

  @override
  String phoneSavedTransfer(String from, String to, String amount) {
    return 'Хадгаллаа · $from → $to $amount';
  }

  @override
  String phoneTransferNow(String account, String amount) {
    return '$account · одоо $amount';
  }

  @override
  String phoneTransferOwedNow(String account, String amount) {
    return '$account · одоо $amount өртэй';
  }

  @override
  String phoneTransferTitle(String from, String to) {
    return '$from → $to';
  }

  @override
  String phoneInCredit(String amount) {
    return '$amount илүү төлсөн';
  }

  @override
  String get phoneBills => 'Тогтмол төлбөрүүд';

  @override
  String get phoneNewCategory => '+ Шинэ ангилал';

  @override
  String get phoneNewCategoryTitle => 'Шинэ ангилал';

  @override
  String get phoneChooseCategory => 'Ангилал сонгоно уу';

  @override
  String get phoneNothingAssigned => 'Одоогоор мөнгө хуваарилаагүй';

  @override
  String phoneSaved(String payee, String amount) {
    return 'Хадгаллаа · $payee $amount';
  }

  @override
  String phoneWaitingCategories(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count шинэ ангилал таны компьютерт хараахан ороогүй байна',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingBoth(int entries, int categories) {
    return '$entries гүйлгээ, $categories шинэ ангилал таны компьютерт хараахан ороогүй байна';
  }

  @override
  String phoneDeleteCategory(int count, String name, String amount) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name ангилал болон доторх $count гүйлгээг ($amount) устгах уу?',
    );
    return '$_temp0';
  }

  @override
  String get phoneClear => 'Цэвэрлэх';

  @override
  String phoneSavedLeft(String category, String left) {
    return '$category · $left үлдсэн';
  }

  @override
  String phoneSavedOver(String category, String over) {
    return '$category · $over хэтэрсэн';
  }

  @override
  String phoneSavedNothingAssigned(String category) {
    return '$category · одоогоор мөнгө хуваарилаагүй';
  }

  @override
  String ledgerFromPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Утаснаас $count гүйлгээ',
    );
    return '$_temp0';
  }

  @override
  String ledgerCategoryFromPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Утаснаас $count шинэ ангилал',
    );
    return '$_temp0';
  }

  @override
  String ledgerEditCategory(String name) {
    return 'Засах: $name';
  }

  @override
  String phoneOverThenLeft(String over, String after) {
    return '$over-өөр хэтэрсэн · үүний дараа $after үлдэнэ';
  }

  @override
  String ledgerFolderOpenedFrom(String computer) {
    return '$computer дээр хадгалсан дэвтрийг нээлээ';
  }

  @override
  String get ledgerFolderOpened =>
      'Өөр компьютер дээр хадгалсан дэвтрийг нээлээ';

  @override
  String ledgerCombinedFrom(int count, String computer) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$computer компьютерээс $count гүйлгээ',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedMoreFrom(int count, String computer) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$computer компьютерээс $count гүйлгээ болон бусад өөрчлөлт',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedOtherFrom(String computer) {
    return '$computer компьютерээс орсон өөрчлөлт';
  }

  @override
  String ledgerCombined(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Өөр компьютерээс $count гүйлгээ',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Өөр компьютерээс $count гүйлгээ болон бусад өөрчлөлт',
    );
    return '$_temp0';
  }

  @override
  String get ledgerCombinedOther => 'Өөр компьютерээс орсон өөрчлөлт';

  @override
  String ledgerOthersErased(String computer) {
    return '$computer компьютер бүгдийг устгалаа';
  }

  @override
  String get ledgerOthersErasedUnnamed => 'Өөр компьютер бүгдийг устгалаа';

  @override
  String ledgerOthersRestored(String computer, String date) {
    return '$computer компьютер $date өдрийн хуулбарыг сэргээлээ';
  }

  @override
  String ledgerOthersRestoredUnnamed(String date) {
    return 'Өөр компьютер $date өдрийн хуулбарыг сэргээлээ';
  }

  @override
  String ledgerOthersUndidErase(String computer) {
    return '$computer компьютер бүгдийг устгасныг буцаалаа';
  }

  @override
  String get ledgerOthersUndidEraseUnnamed =>
      'Өөр компьютер бүгдийг устгасныг буцаалаа';

  @override
  String ledgerOthersUndidRestore(String computer, String date) {
    return '$computer компьютер $date өдрийн хуулбарыг сэргээснээ буцаалаа';
  }

  @override
  String ledgerOthersUndidRestoreUnnamed(String date) {
    return 'Өөр компьютер $date өдрийн хуулбарыг сэргээснээ буцаалаа';
  }

  @override
  String get ledgerOthersBeforeKept =>
      'Энэ компьютерийн өмнөх дэвтэр Нөөц хуулбарт хадгалагдсан';

  @override
  String ledgerStayed(String account) {
    return '$account үлдлээ: үүнийг ирэхээс өмнө энд нэмсэн зүйл л дотор нь байна.';
  }

  @override
  String ledgerStayedMany(int count) {
    return '$count данс, ангилал үлдлээ: үүнийг ирэхээс өмнө энд нэмсэн зүйл л дотор нь байна.';
  }

  @override
  String ledgerCameBack(String account, String computer) {
    return '$account буцаж ирлээ: энд устгагдсан байсан ч $computer компьютер түүнд нэмсэн.';
  }

  @override
  String ledgerCameBackUnnamed(String account) {
    return '$account буцаж ирлээ: энд устгагдсан байсан ч өөр компьютер түүнд нэмсэн.';
  }

  @override
  String ledgerCameBackMany(int count, String computer) {
    return '$count данс, ангилал буцаж ирлээ: энд устгагдсан байсан ч $computer компьютер тэдгээрт нэмсэн.';
  }

  @override
  String ledgerCameBackManyUnnamed(int count) {
    return '$count данс, ангилал буцаж ирлээ: энд устгагдсан байсан ч өөр компьютер тэдгээрт нэмсэн.';
  }

  @override
  String ledgerCombinedAlike(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нь энд байгаа гүйлгээтэй адилхан харагдаж байна',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedOverAssigned(String amount) {
    return 'Одоо $amount илүү хуваарилсан байна';
  }

  @override
  String ledgerCombinedOverSpent(String amount) {
    return 'Одоо төсөв хэтэрсэн: $amount';
  }

  @override
  String ledgerCombinedOverLoose(String amount) {
    return 'Одоо ангилаагүй зарцуулалтаас болж төсөв хэтэрсэн: $amount';
  }

  @override
  String ledgerCombinedOverMixed(String amount) {
    return 'Одоо төсөв $amount-өөр хэт хуваарилагдсан байна';
  }

  @override
  String ledgerFolderCouldntOpen(String folder) {
    return '$folder доторх дэвтрийг нээж чадсангүй · юу ч өөрчлөгдөөгүй';
  }

  @override
  String ledgerFolderArriving(String folder) {
    return '$folder · тэнд байгаа дэвтрийг одоохондоо уншиж чадахгүй байна';
  }

  @override
  String ledgerFolderNewerAppLine(String folder) {
    return '$folder · BetterBudget-ийн шинэ хувилбараар хадгалсан · энэ компьютер дээрх BetterBudget-ээ шинэчилнэ үү';
  }

  @override
  String ledgerFolderApart(String folder) {
    return '$folder · өөр компьютер дээр бас өөрчлөгдсөн · энэ компьютерийн өөрчлөлт хавтсанд ороогүй';
  }

  @override
  String get ledgerFolderChooseWhich => 'Алийг нь үлдээхээ сонгох…';

  @override
  String get ledgerFolderApartAlert =>
      'Дэвтэр тань хоёр компьютер дээр өөрчлөгдсөн';

  @override
  String get ledgerTwoTitle => 'Дэвтэр тань хоёр компьютер дээр өөрчлөгдсөн';

  @override
  String get ledgerTwoTitleFolder => 'Энэ хавтсанд дэвтэр аль хэдийн байна';

  @override
  String ledgerTwoBody(String folder) {
    return '$folder доторх дэвтэрт энэ компьютерт байхгүй өөрчлөлт байна, энэ компьютерт ч хавтсанд байхгүй өөрчлөлт байна. BetterBudget энэ хоёрыг нэгтгэж чадахгүй тул алийг нь үлдээхээ сонгоно уу. Нөгөөх нь эхлээд хадгалагдах ба Тохиргооны «Нөөцөөс сэргээх…» түүнийг буцааж авчирна. Таныг сонгох хүртэл энэ компьютерийн өөрчлөлт болон утасны гүйлгээнүүд хавтсанд орохгүй.';
  }

  @override
  String get ledgerTwoInFolder => 'Хавтсанд';

  @override
  String get ledgerTwoHere => 'Энэ компьютерт';

  @override
  String ledgerTwoSavedOn(String computer, String when) {
    return '$computer дээр хадгалсан · $when';
  }

  @override
  String ledgerTwoSavedWhen(String when) {
    return 'Өөр компьютер дээр хадгалсан · $when';
  }

  @override
  String get ledgerTwoNotNow => 'Одоо биш';

  @override
  String get ledgerTwoUseMine => 'Энэ компьютерийн дэвтрийг үлдээх';

  @override
  String get ledgerTwoUseFolder => 'Хавтсан дахь дэвтрийг үлдээх';

  @override
  String ledgerFolderKeptMine(String folder) {
    return 'Энэ компьютерийн дэвтэр одоо $folder хавтсанд байна · тэнд байсан нь Нөөц хуулбарт хадгалагдсан';
  }

  @override
  String get ledgerFolderUnreadableTitle =>
      'Энэ хавтсан дахь дэвтрийг нээж чадахгүй байна';

  @override
  String ledgerFolderUnreadableBody(String folder) {
    return '$folder хавтсанд энэ компьютер нээж чадахгүй дэвтэр байна. Өөр дэвтэр байж магадгүй, эсвэл бүрэн ирж амжаагүй байж болно.';
  }

  @override
  String get ledgerFolderUnreadableKept =>
      'Хэрэв солих бол түүнийг эхлээд энэ компьютерт хадгална. «Нөөцөөс сэргээх…» түүнийг өөрийнх нь сэргээх түлхүүрээр нээнэ.';

  @override
  String get ledgerFolderReplace => 'Солих';

  @override
  String get ledgerFolderNewerApp =>
      'Тэр хавтсан дахь дэвтрийг BetterBudget-ийн шинэ хувилбараар хадгалсан · эхлээд энэ компьютер дээрх BetterBudget-ээ шинэчилнэ үү';

  @override
  String ledgerRestoreKeepOnFolder(String folder) {
    return '$folder доторх дэвтрийг хуваалцах';
  }

  @override
  String ledgerRestoreKeepOnFolderNote(String folder) {
    return 'Энд өөрчилсөн зүйл тань $folder руу очиж, өөр компьютер дээр өөрчилсөн зүйл энд ирнэ.';
  }

  @override
  String get ledgerUseThisFolder => 'Энэ хавтсыг ашиглах';

  @override
  String ledgerRestoredOnFolder(String folder) {
    return 'Энэ компьютер одоо $folder доторх дэвтэр дээр байна';
  }

  @override
  String ledgerRestoredNotOnFolder(String folder) {
    return 'Дэвтэр тань энд байна, гэхдээ энэ компьютер $folder дээр биш · Тохиргооноос «Дэвтрээ хавтас руу зөөх…»-ийг ашиглана уу';
  }

  @override
  String ledgerRestoreNotKeptNote(String folder) {
    return 'Энэ компьютер өөрийн хуулбартай болно. Энд өөрчилсөн зүйл тань $folder руу очихгүй.';
  }

  @override
  String get ledgerRestoreMacAsks =>
      'Mac тань дараа нь хавтсыг асууна: «Энэ хавтсыг ашиглах» товчийг дарна уу.';

  @override
  String get ledgerBringLedgerTitle => 'Энэ дэвтрийг энд авчрах уу?';

  @override
  String get ledgerLastChanged => 'Сүүлд өөрчилсөн';

  @override
  String get ledgerBringLedgerNote =>
      'Энд байгаа бүх зүйлийг энэ дэвтрээр солино. Одоо байгаа өгөгдөл тань эхлээд хадгалагдах ба Буцаах нь түүнийг эргүүлж авчирна.';

  @override
  String get startWhereTitle => 'Дэвтэр тань хаана байна вэ?';

  @override
  String get startWhereFolder => 'Google Drive зэрэг хавтсанд';

  @override
  String get startWhereFolderNote =>
      'Энэ компьютер тэнд байгаа дэвтрийг хуваалцана.';

  @override
  String get startWhereBackup => 'Нөөц хуулбарт';

  @override
  String get startWhereBackupNote =>
      'Тохиргооны «Нөөцлөх…» товчоор хадгалсан хуулбар.';

  @override
  String ledgerFolderWrongKey(String folder) {
    return 'Сэргээх түлхүүр тань $folder доторх дэвтрийг нээхгүй байна';
  }

  @override
  String ledgerFolderNoLedger(String folder) {
    return '$folder дотор дэвтэр алга · Ledger.betterbudget байгаа хавтсыг сонгоно уу. Хэрэв энэ компьютерт хуулагдаж дуусаагүй бол минутын дараа дахин оролдоно уу.';
  }

  @override
  String get startHowTitle => 'Хэрхэн эхлэх вэ?';

  @override
  String get startFresh => 'Шинээр эхлэх';

  @override
  String get startFreshNote =>
      'Манай өрх BetterBudget-ийг анх удаа ашиглаж байна.';

  @override
  String get startRestore => 'Нөөц хуулбараас сэргээх';

  @override
  String get startRestoreNote =>
      'Надад Тохиргооны «Нөөцлөх…» товчоор хадгалсан нөөц файл бий. Энэ компьютер өөрийн хуулбартай болно.';

  @override
  String get startOpen => 'Дэвтэр нээх';

  @override
  String get startOpenNote =>
      'Манай өрх BetterBudget-ийг өөр компьютер дээр аль хэдийн ашигладаг, дэвтэр нь Google Drive зэрэг хавтсанд байгаа. Энэ компьютер түүнийг хуваалцана.';

  @override
  String get startKeyLabel => 'Сэргээх түлхүүр';

  @override
  String get startChooseFolder => 'Хавтас сонгох…';

  @override
  String get startChooseBackup => 'Нөөц хуулбар сонгох…';

  @override
  String get startKeyHint =>
      'BetterBudget-ийг анх тохируулахад харуулсан түлхүүр. Хадгалсан бол «BetterBudget recovery key.txt» файлд бий.';

  @override
  String startKeyWrongFolder(String folder) {
    return 'Тэр түлхүүр $folder доторх дэвтрийг нээхгүй байна. Хавтас энэ компьютерт хуулагдаж дуусаагүй бол минутын дараа дахин оролдоно уу.';
  }

  @override
  String get ledgerSectionPayees => 'Харилцагчид';

  @override
  String get payeesColumnPayee => 'Харилцагч';

  @override
  String get payeesColumnAccounts => 'Данс';

  @override
  String get payeesDelete => 'Устгах';

  @override
  String payeesDeletedMessage(String category) {
    return 'Устгалаа · $category гэдгийг цаашид санахгүй';
  }

  @override
  String get payeesAdd => 'Харилцагч нэмэх';

  @override
  String payeesStartsWith(String name) {
    return '«$name» гэж эхэлсэн';
  }

  @override
  String payeesHasAnywhere(String name) {
    return '«$name» гэсэн үг орсон';
  }

  @override
  String payeesWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нь Ангилаагүй хэвээр',
    );
    return '$_temp0';
  }

  @override
  String payeesElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нь өөр ангилалд',
    );
    return '$_temp0';
  }

  @override
  String payeesShowElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Өөр ангилалд байгаа $count мөрийг харах',
    );
    return '$_temp0';
  }

  @override
  String get payeesNeedsName => 'Нэр бичнэ үү';

  @override
  String get payeesNeedsWords => 'Банк хэрхэн бичдэгийг бичнэ үү';

  @override
  String get payeesNeedsCategory => 'Ангилал сонгоорой';

  @override
  String get payeesNeedsAccount => 'Данс сонгоорой';

  @override
  String get payeesEmpty =>
      'Санасан зүйл хараахан алга. Дэвтрийн мөрд ангилал сонгохдоо доор нь «Энэ харилцагчид энэ ангиллыг санах» гэдгийг чагтлаарай, эсвэл энд харилцагч нэмээрэй.';

  @override
  String get payeesColumnFiled => 'Ангилал';

  @override
  String get payeesDeleted => 'Устгалаа';

  @override
  String payeesFiled(int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөрийг $category гэж ангиллаа',
    );
    return '$_temp0';
  }

  @override
  String payeesTransferRemembered(String account) {
    return 'Дараа нь $account данстай шилжүүлэг гэж санаж авлаа';
  }

  @override
  String get countButton => 'Бэлэн мөнгө тоолох…';

  @override
  String get countTitle => 'Бэлэн мөнгө тоолох';

  @override
  String get countDate => 'Тоолсон өдөр';

  @override
  String get countInWallet => 'Тоолсон бэлэн мөнгө';

  @override
  String get countTheDifference => 'Зөрүү';

  @override
  String get countMatches => 'Мөрүүдтэй таарч байна';

  @override
  String get countSave => 'Тооллогыг хадгалах';

  @override
  String get countNeedsAmount => 'Хэдэн төгрөг тоолсноо бичнэ үү';

  @override
  String get countRowPayee => 'Бэлэн мөнгөний тооллого';

  @override
  String countRowsSay(String held, String counted) {
    return 'Мөрүүдээр $held. Та $counted тоолсон.';
  }

  @override
  String countRowsSayOnly(String held) {
    return 'Мөрүүдээр $held.';
  }

  @override
  String countLess(String amount) {
    return 'Мөрүүдээс $amount дутуу';
  }

  @override
  String countMore(String amount) {
    return 'Мөрүүдээс $amount илүү';
  }

  @override
  String countSaveWith(String amount, String category) {
    return '$amount-г $category руу оруулж, тооллогыг хадгалах';
  }

  @override
  String countHeaderCounted(String date) {
    return '$date-нд тоолсон';
  }

  @override
  String countRowCounted(String amount) {
    return '$amount тоолсон';
  }

  @override
  String countSaved(String account, String amount, String category) {
    return '$account тоолсон · $amount $category ангилалд';
  }

  @override
  String countSavedMatch(String account) {
    return '$account тоолсон · мөрүүдтэй таарч байна';
  }

  @override
  String countBecomesOpening(String amount) {
    return 'Мөрүүдээс $amount илүү: эхний үлдэгдэл байхгүй тул энэ нь эхний үлдэгдэл болно';
  }

  @override
  String countSaveOpening(String amount) {
    return '$amount-г эхний үлдэгдэл болгож, тооллогыг хадгалах';
  }

  @override
  String countSavedOpening(String account, String amount) {
    return '$account тоолсон · $amount нь эхний үлдэгдэл';
  }

  @override
  String get phoneCountRechecked =>
      'Компьютер тооллогыг авахдаа зөрүүг өөрийн мөрүүдээр дахин тооцно.';

  @override
  String get phoneCountCantGoIn =>
      'Энэ данс одоо компьютер дээр бэлэн мөнгөний данс биш тул энэ тооллогыг оруулах боломжгүй.';

  @override
  String phoneCountedTitle(String account) {
    return '$account тоолсон';
  }

  @override
  String ledgerKeptBankRow(String account) {
    return '$account дансны банкны файлаас ирсэн мөр тэндээ, Ангилаагүй-д үлдлээ';
  }

  @override
  String ledgerJoinedSide(String account) {
    return '$account дансанд аль хэдийн байсан мөрийн нөгөө тал боллоо';
  }

  @override
  String importJoined(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count нь $account дансанд аль хэдийн байсан мөрийн нөгөө тал боллоо',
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
    return '$account дансанд $date-нд $category ангилалд $amount аль хэдийн байна: энэ нь ижил мөнгө байж магадгүй';
  }

  @override
  String importTransferDoubts(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$account дансны $count мөр шилжүүлэгтэй ижил мөнгө байж магадгүй',
    );
    return '$_temp0';
  }

  @override
  String payeesFiledTransfer(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр $account данстай шилжүүлэг боллоо',
    );
    return '$_temp0';
  }

  @override
  String payeesDeletedTransfer(String account) {
    return 'Устгалаа · $account данстай шилжүүлэг гэдгийг цаашид санахгүй';
  }

  @override
  String payeesFileWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ангилаагүй үлдсэн $count мөрийг ангилах',
    );
    return '$_temp0';
  }

  @override
  String payeesAlreadyListed(String payee, String category) {
    return '«$payee» жагсаалтад аль хэдийн байна (ангилал: $category)';
  }

  @override
  String payeesAlreadyIn(int count, String category) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нь аль хэдийн $category ангилалд',
    );
    return '$_temp0';
  }

  @override
  String payeesCategoryArchived(String category) {
    return '$category (архивласан: мөрүүд «Ангилаагүй» хэсэгт хүлээнэ)';
  }

  @override
  String get payeesNoAccount => 'Данс алга';

  @override
  String payeesWaitingStay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '«Ангилаагүй» хэсэгт өөр $count мөр хэвээр үлдэнэ',
    );
    return '$_temp0';
  }

  @override
  String get payeesWhatLinesDo =>
      'Энд байгаа харилцагчийн нэрээр мөр бичихэд ангилал нь өөрөө бөглөгдөж, банкны файлаас оруулсан мөр ангилагдана. Дэвтэрт аль хэдийн байгаа мөр байрандаа үлдэнэ.';

  @override
  String get payeesCategoryGone => 'Устгасан ангилал';

  @override
  String get payeesNameLabel => 'Нэр';

  @override
  String get payeesNameHint => 'Нэр өгөөрэй';

  @override
  String get payeesSpellingsLabel => 'Ингэж бичигддэг';

  @override
  String get payeesSpellingFirstHint => 'Банкны бичдэг үг, эсвэл түүний хэсэг';

  @override
  String get payeesSpellingHint => 'Эсвэл таны бичдэгээр';

  @override
  String get payeesHowContains => 'орсон';

  @override
  String get payeesHowStarts => 'эхэлсэн';

  @override
  String get payeesHowExactly => 'яг ижил';

  @override
  String get payeesHowContainsSays =>
      'хүлээн авагч эсвэл тайлбарын аль ч хэсэгт';

  @override
  String get payeesHowStartsSays => 'хүлээн авагч үүгээр эхэлнэ, тайлбар биш';

  @override
  String get payeesHowExactlySays => 'хүлээн авагч яг үүнтэй ижил';

  @override
  String payeesSpellingWays(int count, String ways) {
    return 'Мөрүүд нь $count янзаар бичигдсэн: $ways';
  }

  @override
  String payeesSpellingWaysMore(int count, String ways, int more) {
    return 'Мөрүүд нь $count янзаар бичигдсэн: $ways, бас $more янз';
  }

  @override
  String payeesSpellingFurther(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Ингэж бичигдсэн мөр алга, гэхдээ $count мөрийн дунд нь «$words» бий. «орсон» гэвэл тэдгээрийг авна.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingFurtherMore(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Бас $count мөрийн дунд нь «$words» бий. «орсон» гэвэл тэдгээрийг авна.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingStartsAll(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Яг «$words» гэсэн мөр алга, гэхдээ $count мөр үүгээр эхэлдэг. «эхэлсэн» гэвэл тэдгээрийг авна.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingStartsMore(int count, String words) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Бас $count мөр «$words»-ээр эхэлдэг. «эхэлсэн» гэвэл тэдгээрийг авна.',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр',
      zero: 'мөр алга',
    );
    return '$_temp0';
  }

  @override
  String payeesSpellingTaken(String category) {
    return 'жагсаалтад аль хэдийн байна ($category)';
  }

  @override
  String get payeesRemoveSpelling => 'Энэ бичиглэлийг хасах';

  @override
  String get payeesNextFromBank => 'Банкнаас ирэх дараагийн мөр';

  @override
  String get payeesAsBankSends => 'Банкнаас ирэхдээ';

  @override
  String get payeesAsLedgerShows => 'Дэвтэрт харагдахдаа';

  @override
  String payeesFitsTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Одоогоор $count мөр ингэж бичигдсэн',
      zero: 'Ингэж бичсэн мөр хараахан алга',
    );
    return '$_temp0';
  }

  @override
  String payeesIsExactly(String name) {
    return 'яг «$name» гэсэн';
  }

  @override
  String payeesShowName(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Дэвтэрт байгаа $count мөрд «$name» гэж харуулах',
    );
    return '$_temp0';
  }

  @override
  String payeesNameShown(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөр одоо «$name» гэж харагдана',
    );
    return '$_temp0';
  }

  @override
  String get ledgerRowsThisComputer => 'Энэ компьютер';

  @override
  String get ledgerRowsOtherComputer => 'Нөгөө компьютер';

  @override
  String get ledgerRowsOtherComputerInSentence => 'Нөгөө компьютер';

  @override
  String get ledgerRowsKeepHere => 'Энэ компьютерийнхийг үлдээх';

  @override
  String ledgerRowsKeepTheirs(String computer) {
    return '$computer дээрхийг үлдээх';
  }

  @override
  String ledgerRowsKeepDeletedTheirs(String computer) {
    return 'Устгасан хэвээр нь үлдээх ($computer дээрх)';
  }

  @override
  String get ledgerRowsKeepNeither => 'Аль нь ч биш, урьдынхаар';

  @override
  String ledgerRowsAssigned(String category, String date) {
    return '$category · Оноосон, $date-аас эхлэх үе';
  }

  @override
  String get ledgerRowsDeleted => 'Устгасан';

  @override
  String get ledgerRowsNoPayee => 'Хүлээн авагчгүй';

  @override
  String ledgerRowsAsItWas(String what) {
    return 'Урьд нь: $what';
  }

  @override
  String get ledgerBothDeleteAnyway => 'Ямартай ч устгах';

  @override
  String ledgerRowsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count зүйл хоёр компьютер дээр өөрчлөгдсөн',
    );
    return '$_temp0';
  }

  @override
  String get ledgerRowsBody =>
      'Тус бүрээс аль нэгийг нь сонгоно уу. Бусад өөрчлөлт таны сонголтын хамт орно. Үлдээгээгүй нь Нөөцөд хадгалагдана. Сонгох хүртэл энэ компьютерийн өөрчлөлт болон утасны бичилтүүд хавтсанд орохгүй.';

  @override
  String get ledgerRowsSave => 'Сонголтоо хадгалах';

  @override
  String ledgerCombinedPayeeFrom(String payee, String computer) {
    return '$computer компьютерээс $payee';
  }

  @override
  String ledgerCombinedPayeeMoreFrom(String payee, int count, String computer) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$computer компьютерээс $payee болон $count өөрчлөлт',
    );
    return '$_temp0';
  }

  @override
  String ledgerCombinedPayee(String payee) {
    return 'Нөгөө компьютерээс $payee';
  }

  @override
  String ledgerCombinedPayeeMore(String payee, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Нөгөө компьютерээс $payee болон $count өөрчлөлт',
    );
    return '$_temp0';
  }

  @override
  String get rowsColumnSource => 'Эх сурвалж';

  @override
  String sourceTypedOn(String computer) {
    return '$computer дээр оруулсан';
  }

  @override
  String get sourceTyped => 'Оруулсан';

  @override
  String sourceImportedOn(String computer) {
    return '$computer дээр импортолсон';
  }

  @override
  String get sourceImported => 'Импортолсон';

  @override
  String sourcePhone(String phone) {
    return '$phone-оос';
  }

  @override
  String get sourceYourPhone => 'Таны утсаас';

  @override
  String sourcePhoneId(String id) {
    return '$id утсаас';
  }

  @override
  String get sourceScheduled => 'Хуваарьт';

  @override
  String get settingsRegisterTitle => 'Бүртгэл';

  @override
  String get settingsSourceColumn => 'Гүйлгээ бүр хаанаас ирснийг харуулах';

  @override
  String get settingsPhonesTitle => 'Таны утаснууд';

  @override
  String settingsPhoneName(String id) {
    return '$id утасны нэр';
  }

  @override
  String get settingsPhoneNameHint => 'Жишээ нь, Pixel';

  @override
  String get sourceTypedHere => 'Энд оруулсан';

  @override
  String get sourceImportedHere => 'Энд импортолсон';

  @override
  String get sourceTypedElsewhere => 'Өөр компьютер дээр оруулсан';

  @override
  String get sourceImportedElsewhere => 'Өөр компьютер дээр импортолсон';

  @override
  String get settingsComputersTitle => 'Таны компьютерууд';

  @override
  String get settingsComputerThis => 'Энэ компьютерийн нэр';

  @override
  String settingsComputerName(String id) {
    return '$id компьютерийн нэр';
  }

  @override
  String rowsPaidOnAsk(String date, String payee, String amount) {
    return '$date өдөр төлсөн үү? $payee, $amount';
  }

  @override
  String rowsPaidOnAskFrom(
    String date,
    String payee,
    String amount,
    String account,
  ) {
    return '$date өдөр төлсөн үү? $payee, $amount, $account данснаас';
  }

  @override
  String get rowsPaidYes => 'Тийм';

  @override
  String get rowsPaidNo => 'Үгүй';

  @override
  String get rowsBetweenBudgetsIncome => 'Орлого';

  @override
  String get rowsBetweenBudgetsNotCategorized => 'Ангилаагүй';

  @override
  String get rowsExchangeNoCategory => 'Ангиллаас биш';

  @override
  String get ledgerExchangedNoCategory => 'Валют сольсон гэж тооцлоо';

  @override
  String get rowsNotThisBill => 'Энэ төлбөр биш';

  @override
  String rowsNotThePayment(String name) {
    return '$name төлбөр биш';
  }

  @override
  String get rowsNoBillThisTime => 'Энэ удаа төлбөр ирээгүй';

  @override
  String billAskTitle(String name) {
    return '$name: энэ төлбөрийг төлсөн үү?';
  }

  @override
  String billAskPaidFrom(
    String payee,
    String amount,
    String account,
    String date,
  ) {
    return 'Та $account данснаас $payee харилцагчид $amount төлсөн. Огноо: $date.';
  }

  @override
  String billAskPaid(String payee, String amount, String date) {
    return 'Та $payee харилцагчид $amount төлсөн. Огноо: $date.';
  }

  @override
  String billAskBill(String amount, String date) {
    return 'Төлбөр $amount, төлөх өдөр: $date.';
  }

  @override
  String billAskMore(String more, String category) {
    return 'Энэ нь төлбөрөөс $more илүү. Бүгд $category ангиллаас гарна.';
  }

  @override
  String get billAskYes => 'Тийм, төлсөн';

  @override
  String get billAskNo => 'Үгүй, өөр зүйл';

  @override
  String billRestTitle(String rest) {
    return '$rest төлөх үлдсэн үү?';
  }

  @override
  String billRestPaid(String amount, String bill, String name) {
    return '$name төлбөр $bill. Та үүнээс $amount төлсөн.';
  }

  @override
  String billRestYes(String date) {
    return 'Тийм, үлдсэнийг төлөх өдөр: $date';
  }

  @override
  String get billRestNo => 'Үгүй, төлбөр төлөгдсөн';

  @override
  String billSeveralTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name: энэ $count төлбөрийг төлсөн үү?',
    );
    return '$_temp0';
  }

  @override
  String billSeveralPaid(String amount, String date) {
    return 'Та $amount төлсөн. Огноо: $date.';
  }

  @override
  String billSeveralBills2(String first, String second, String each) {
    return 'Төлөх өдөр: $first, $second. Төлбөр тус бүр $each.';
  }

  @override
  String billSeveralBills3(
    String first,
    String second,
    String third,
    String each,
  ) {
    return 'Төлөх өдөр: $first, $second, $third. Төлбөр тус бүр $each.';
  }

  @override
  String billSeveralYes(int count) {
    return 'Тийм, $count төлбөрийг бүгдийг нь';
  }

  @override
  String get billSeveralOne => 'Зөвхөн нэгийг';

  @override
  String ledgerBillPaidNext(String name, String date) {
    return '$name төлбөр төлөгдлөө. Дараагийн төлөх өдөр: $date.';
  }

  @override
  String ledgerBillPaidOnly(String name) {
    return '$name төлбөр төлөгдлөө.';
  }

  @override
  String ledgerBillsPaidNext(int count, String name, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name: $count төлбөр төлөгдлөө. Дараагийн төлөх өдөр: $date.',
    );
    return '$_temp0';
  }

  @override
  String ledgerTwoBillsPaid(String first, String second) {
    return '$first, $second: төлбөр төлөгдлөө.';
  }

  @override
  String ledgerBillRest(String name, String rest, String date) {
    return '$name: үлдсэн $rest, төлөх өдөр: $date.';
  }

  @override
  String ledgerNotTheBill(String name, String date) {
    return '$name төлбөр биш. Төлөх өдөр хэвээр: $date.';
  }

  @override
  String ledgerNotTheBillOnly(String name) {
    return '$name төлбөр биш.';
  }

  @override
  String ledgerNoBill(String name, String date, String amount, String next) {
    return '$name төлбөр ирээгүй, огноо: $date. $amount нь дараагийн төлбөрт үлдэнэ, төлөх өдөр: $next.';
  }

  @override
  String ledgerNoBillLast(String name, String date) {
    return '$name төлбөр ирээгүй, огноо: $date.';
  }

  @override
  String ledgerNoBillNext(String name, String date, String next) {
    return '$date-нд $name төлбөр байхгүй. Дараагийн төлөх өдөр: $next.';
  }

  @override
  String ledgerBillBack(String name, String date) {
    return '$name төлбөр буцаж нэмэгдлээ, огноо: $date.';
  }

  @override
  String planNoBillOn(String date) {
    return '$date-нд төлбөргүй';
  }

  @override
  String planNoPaymentOn(String date) {
    return '$date-нд төлөлтгүй, үлдэгдэл төлөгдөөгүй хэвээр';
  }

  @override
  String ledgerNoPaymentNext(String name, String date, String next) {
    return '$date-нд $name төлөлт хийгдэхгүй. Үлдэгдэл төлөгдөөгүй хэвээр. Дараагийн төлөх өдөр: $next.';
  }

  @override
  String ledgerNoPaymentLast(String name, String date) {
    return '$date-нд $name төлөлт хийгдэхгүй. Үлдэгдэл төлөгдөөгүй хэвээр.';
  }

  @override
  String get planBillLate => 'Хоцорсон';

  @override
  String get planBillSkipped => 'Алгассан';

  @override
  String get planBillsHere => 'Энэ үеийн төлбөрүүд';

  @override
  String get planPaymentsHere => 'Энэ үеийн төлөлтүүд';

  @override
  String planBillComes(String date) {
    return '$date-ний төлбөр';
  }

  @override
  String planPaymentComes(String date) {
    return '$date-ний төлөлт';
  }

  @override
  String ledgerBillsStillDue(int count) {
    return '$count төлбөр төлөгдөөгүй хэвээр байна.';
  }

  @override
  String get ledgerEarlierStayPaid => 'Өмнөх төлбөрүүд төлөгдсөн хэвээр.';

  @override
  String ledgerBillsPaidCount(int count) {
    return '$count төлбөр төлөгдлөө.';
  }

  @override
  String ledgerBillsToCheck(int count) {
    return 'Шалгах $count төлбөр байна.';
  }

  @override
  String forecastMaybePaid(int count) {
    return '$count төлбөр төлөгдсөн байж магадгүй. Тийм гэж хэлтэл тооцно.';
  }

  @override
  String get planMoveFrom => 'Хаанаас';

  @override
  String get planMoveTo => 'Хаашаа';

  @override
  String get planMoveAmount => 'Дүн';

  @override
  String planMoveLeft(String amount) {
    return '$amount үлдсэн';
  }

  @override
  String planMoveOverspent(String amount) {
    return '$amount хэтэрсэн';
  }

  @override
  String get planMoveButton => 'Шилжүүлэх';

  @override
  String get planMoveEnterAmount => 'Дүнгээ оруулна уу';

  @override
  String planMoveWarn(String category, String left, String short) {
    return '$category ангилалд $left үлдсэн. Үүний дараа хэтэрсэн дүн $short болно.';
  }

  @override
  String planMoveWarnOver(String category, String over, String short) {
    return '$category ангилал $over хэтэрсэн байна. Үүний дараа хэтэрсэн дүн $short болно.';
  }

  @override
  String planMoveWarnNotAssigned(String amount, String over) {
    return 'Хуваарилаагүй мөнгө зөвхөн $amount байна. Үүний дараа илүү хуваарилсан дүн $over болно.';
  }

  @override
  String planMoved(String amount, String from, String to) {
    return '$from ангиллаас $to ангилал руу $amount шилжүүлсэн';
  }

  @override
  String planMoveUndo(String amount, String from, String to) {
    return '$from ангиллаас $to ангилал руу $amount шилжүүлэх';
  }

  @override
  String planMovedMore(String amount, String category) {
    return '$category ангилалд $amount нэмж хуваарилсан';
  }

  @override
  String planMovedBack(String amount, String category) {
    return '$category ангиллаас $amount хуваарилаагүй мөнгө рүү буцаасан';
  }

  @override
  String planMoveBackUndo(String amount, String category) {
    return '$category ангиллаас $amount хуваарилаагүй мөнгө рүү буцаах';
  }

  @override
  String get planMoveOutTip => 'Дарж энэ мөнгийг өөр ангилал руу шилжүүлэх';

  @override
  String get planMoveInTip => 'Дарж өөр ангиллаас мөнгө шилжүүлж авах';

  @override
  String planMoveInto(String category) {
    return '$category ангилал руу';
  }

  @override
  String planMoveOutOf(String category) {
    return '$category ангиллаас';
  }

  @override
  String planMoveThenLeft(String amount) {
    return 'дараа нь $amount үлдэнэ';
  }

  @override
  String planMoveThenOverspent(String amount) {
    return 'дараа нь $amount хэтэрнэ';
  }

  @override
  String planMoveThenNotAssigned(String amount) {
    return 'дараа нь хуваарилаагүй $amount үлдэнэ';
  }

  @override
  String planMoveThenTooMuch(String amount) {
    return 'дараа нь $amount илүү хуваарилсан болно';
  }

  @override
  String planMoveNeeds(String amount) {
    return '$amount хэрэгтэй';
  }

  @override
  String planMoveNeedsGets(String need, String amount) {
    return '$need хэрэгтэй, дарвал $amount шилжинэ';
  }

  @override
  String planMoveThenReady(String ready, String amount) {
    return 'дараа нь хойш тавьсан: $ready / $amount';
  }

  @override
  String planMoveWarnReady(String category, String ready, String amount) {
    return 'Үүний дараа $category ангилалд хойш тавьсан нь $ready / $amount болно.';
  }

  @override
  String get planNotPaidYet => 'төлөөгүй байна';

  @override
  String planMoveStaysNotAssigned(String amount, String covered) {
    return '$amount хэвээр үлдэнэ: энэ $covered-г зарцуулах үед нь хассан';
  }

  @override
  String planMoveThenNotAssignedPart(String amount, String covered) {
    return 'дараа нь хуваарилаагүй $amount үлдэнэ: үүний $covered-г зарцуулах үед нь хассан';
  }

  @override
  String get planMoveNeedsHeading => 'Мөнгө хэрэгтэй';

  @override
  String get planMoveMoney => 'Мөнгө шилжүүлэх';

  @override
  String get planMoveSwap => 'Эргүүлэх';

  @override
  String planOnceMonth(String month) {
    return 'Зөвхөн $monthд';
  }

  @override
  String planOncePay(String date) {
    return 'Зөвхөн нэг орлогын үед · $date';
  }

  @override
  String planSkipMonth(String month) {
    return '$monthд алгасах';
  }

  @override
  String get planSkipPay => 'Энэ орлогын үеийг алгасах';

  @override
  String planOnceBackMonth(String amount, String next) {
    return '$nextд дахин $amount болно.';
  }

  @override
  String planOnceSkippedMonth(String month, String amount, String next) {
    return '$monthд юу ч хуваарилахгүй. $nextд дахин $amount болно.';
  }

  @override
  String planOnceBackPay(String amount, String date) {
    return '$date-с дахин $amount болно.';
  }

  @override
  String planOnceSkippedPay(String amount, String date) {
    return 'Тэр орлогын үед юу ч хуваарилахгүй. $date-с дахин $amount болно.';
  }

  @override
  String planOnceMonthLine(String amount, String month, String usual) {
    return 'зөвхөн $monthд $amount, дараа нь сард $usual';
  }

  @override
  String planOncePayLine(String amount, String usual) {
    return 'зөвхөн энэ орлогын үед $amount, дараа нь орлогын үе бүрт $usual';
  }

  @override
  String planSkippedMonth(String month, String usual) {
    return '$monthд алгассан, дараа нь сард $usual';
  }

  @override
  String planSkippedPay(String usual) {
    return 'энэ орлогын үеийг алгассан, дараа нь орлогын үе бүрт $usual';
  }

  @override
  String get planGroup => 'Бүлэг';

  @override
  String get planNewGroup => 'Шинэ бүлэг…';

  @override
  String get planNoGroup => 'Бүлэггүй';

  @override
  String get planGroupName => 'Бүлгийн нэр';

  @override
  String get planNote => 'Тэмдэглэл';

  @override
  String planClearMonth(String month) {
    return '$monthын хуваарилсныг цэвэрлэх…';
  }

  @override
  String get planClearPay => 'Энэ орлогын үеийн хуваарилсныг цэвэрлэх…';

  @override
  String planClearMonthTitle(String month) {
    return '$monthын хуваарилсныг цэвэрлэх үү?';
  }

  @override
  String get planClearPayTitle => 'Энэ орлогын үеийн хуваарилсныг цэвэрлэх үү?';

  @override
  String planClearBody(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангиллаас $amount гарна.',
    );
    return '$_temp0';
  }

  @override
  String planClearShortMonth(String month) {
    return 'Зарцуулсан нь хэвээр тул эдгээр нь $monthыг дутагдалтай дуусгана:';
  }

  @override
  String get planClearShortPay =>
      'Зарцуулсан нь хэвээр тул эдгээр нь энэ орлогын үеийг дутагдалтай дуусгана:';

  @override
  String planClearMore(int count) {
    return 'бас $count';
  }

  @override
  String get planClear => 'Цэвэрлэх';

  @override
  String planClearedMonth(String month, String amount) {
    return '$monthын хуваарилсныг цэвэрлэлээ · $amount';
  }

  @override
  String planClearedPay(String amount) {
    return 'Энэ орлогын үеийн хуваарилсныг цэвэрлэлээ · $amount';
  }

  @override
  String planOnceCappedMonth(String cap, String month, String amount) {
    return 'Дээд хэмжээ $cap тул $monthд $amount л хуваарилна.';
  }

  @override
  String planOnceCappedPay(String cap, String amount) {
    return 'Дээд хэмжээ $cap тул тэр орлогын үед $amount л хуваарилна.';
  }

  @override
  String planOnceUsual(String amount) {
    return '$amount болгох';
  }

  @override
  String get planClearBack => 'Бүгд хуваарилаагүй мөнгө рүү буцна.';

  @override
  String planClearPart(String freed, String covering) {
    return 'Хуваарилаагүй мөнгө $freed-өөр нэмэгдэнэ; $covering нь аль хэдийн зарцуулсныг нөхөж байсан.';
  }

  @override
  String planClearLaterMonth(String month, String amount) {
    return '$monthд шилжсэн нь мөн хасагдана: ангиллууд $monthыг $amount-өөр бага үлдэгдэлтэй дуусгана.';
  }

  @override
  String planClearLaterPay(String amount) {
    return 'Энэ орлогын үед шилжсэн нь мөн хасагдана: ангиллууд $amount-өөр бага үлдэгдэлтэй дуусгана.';
  }

  @override
  String planClearFromTo(String before, String after) {
    return '$before → $after';
  }

  @override
  String get planClearBills => 'Эдгээр төлбөрт хадгалсан мөнгө хасагдана:';

  @override
  String planClearSafetyNet(String amount) {
    return 'Аюулгүйн сан $amount-өө хэвээр үлдээнэ.';
  }

  @override
  String get phoneDemoNote => 'Жишээ тоонууд. Энд юу ч хадгалагдахгүй.';

  @override
  String planDebtsPaidOff(int paid, int all, String left) {
    return '$all өрөөс $paid-ийг нь төлж дуусгасан · $left үлдсэн';
  }

  @override
  String planPaidOffOf(String paid, String most) {
    return '$most-өөс $paid төлөгдсөн';
  }

  @override
  String get planPayAdd => 'Сард төлдөг дүнгээ нэмэх';

  @override
  String planPays(String amount) {
    return 'Сард $amount төлдөг';
  }

  @override
  String planPaysFrom(String amount, String category) {
    return '$category-аас сард $amount төлдөг';
  }

  @override
  String planPayLately(String amount) {
    return 'Сүүлийн үед сард ойролцоогоор $amount төлсөн байна.';
  }

  @override
  String planPayUse(String amount) {
    return '$amount-г ашиглах';
  }

  @override
  String get planPayEmptyToRemove => 'Хоосон үлдээвэл устгана.';

  @override
  String get planPayWrong => '150,000 гэх мэт дүн бичнэ үү.';

  @override
  String planPaySet(String name, String amount) {
    return '$name: сард $amount төлнө';
  }

  @override
  String planPayRemoved(String name) {
    return '$name-ийн сарын төлбөрийг хассан';
  }

  @override
  String planPayOnlyInterest(String amount) {
    return 'Сард $amount нь зөвхөн хүүг нь дарна.';
  }

  @override
  String get planExtraLabel => 'Төлбөрүүдээс гадна сар бүр илүү';

  @override
  String get planExtraNone => 'Байхгүй';

  @override
  String get planExtraEmptyToRemove => 'Хоосон үлдээвэл байхгүй болно.';

  @override
  String planExtraSet(String amount) {
    return 'Сар бүр илүү: $amount';
  }

  @override
  String get planExtraRemoved => 'Сар бүр илүү төлөхгүй';

  @override
  String planPlanNeedsPay(String names) {
    return 'Хэзээ бүгдийг төлж дуусахыг харахын тулд $names-д сард төлдөг дүнгээ нэмнэ үү.';
  }

  @override
  String get planMethodSmallest => 'Хамгийн багаас нь эхлэх';

  @override
  String get planMethodRate => 'Хамгийн өндөр хүүтэйгээс эхлэх';

  @override
  String get planMethodSmallestUndo => 'Хамгийн багаас нь эхэлж төлнө';

  @override
  String get planMethodRateUndo => 'Хамгийн өндөр хүүтэйгээс эхэлж төлнө';

  @override
  String planPlanDone(String month) {
    return '$month-д бүгд төлөгдөж дуусна';
  }

  @override
  String planPlanInterest(String amount) {
    return 'Ойролцоогоор $amount хүү';
  }

  @override
  String planPlanFirst(String name, String month) {
    return 'Эхэлж төлөгдөх: $name, $month';
  }

  @override
  String get planPlanNever => 'Эдгээр төлбөрөөр 30 жилд төлөгдөж дуусахгүй';

  @override
  String planPlanOne(String month, String amount) {
    return '$month-д бүгд төлөгдөж дуусна, ойролцоогоор $amount хүүтэй.';
  }

  @override
  String planPlanOneNoInterest(String month) {
    return '$month-д бүгд төлөгдөж дуусна.';
  }

  @override
  String get planPlanNeedRates =>
      'Хамгийн өндөр хүүтэйгээс эхлэхтэй харьцуулахын тулд өр бүрийн хүүг нэмнэ үү.';

  @override
  String planPlanPicked(String name) {
    return 'Та эхлээд $name-д илүү төлөхөөр сонгосон тул аль нь ч тэмдэглэгдээгүй. Аль нэгийг дарж түүнийг дагана уу.';
  }

  @override
  String get phoneCompareWays => 'Хоёр аргыг харьцуулах';

  @override
  String phonePlanPicked(String name) {
    return 'Та эхлээд $name-д илүү төлөхөөр сонгосон тул аль нь ч тэмдэглэгдээгүй. Аль нэгийг дарж түүнийг дагана уу.';
  }

  @override
  String planPlanNoRate(String names) {
    return '$names-д хүү оруулаагүй тул огноо хэт эрт гарч магадгүй.';
  }

  @override
  String get planPlanAssume =>
      'Эдгээр дүнг үргэлжлүүлэн төлж, карт дээрээ шинэ өр нэмэхгүй бол.';

  @override
  String planRateSaves(String amount) {
    return 'Хамгийн өндөр хүүтэйгээс эхэлбэл ойролцоогоор $amount хүү хэмнэнэ.';
  }

  @override
  String planSmallestSaves(String amount) {
    return 'Хамгийн багаас нь эхэлбэл ойролцоогоор $amount хүү хэмнэнэ.';
  }

  @override
  String get planBothEndSame => 'Хоёулаа нэг сард дуусна.';

  @override
  String planRateEndsSooner(int months) {
    return 'Хамгийн өндөр хүүтэйгээс эхэлбэл $months сараар эрт дуусна.';
  }

  @override
  String planSmallestEndsSooner(int months) {
    return 'Хамгийн багаас нь эхэлбэл $months сараар эрт дуусна.';
  }

  @override
  String planSmallestFirstSooner(int months) {
    return 'Хамгийн багаас нь эхэлбэл эхний өр $months сараар эрт дуусна.';
  }

  @override
  String planRateFirstSooner(int months) {
    return 'Хамгийн өндөр хүүтэйгээс эхэлбэл эхний өр $months сараар эрт дуусна.';
  }

  @override
  String planPayOnlyInterestNext(String amount) {
    return 'Сард $amount нь зөвхөн хүүг нь дарна. Өөр өрийн төлбөр үүн рүү шилжмэгц буурч эхэлнэ.';
  }

  @override
  String planPayBelowInterest(String amount) {
    return 'Сард $amount нь хүүгээсээ бага тул өр нь өсөж байна.';
  }

  @override
  String planPayBelowInterestNext(String amount) {
    return 'Сард $amount нь хүүгээсээ бага тул өөр өрийн төлбөр үүн рүү шилжих хүртэл өр нь өснө.';
  }

  @override
  String get planOnlyRateEnds =>
      'Зөвхөн хамгийн өндөр хүүтэйгээс эхэлбэл 30 жилийн дотор бүгдийг төлж дуусна.';

  @override
  String get planOnlySmallestEnds =>
      'Зөвхөн хамгийн багаас нь эхэлбэл 30 жилийн дотор бүгдийг төлж дуусна.';

  @override
  String planPlanCharged(String amount, String name) {
    return 'Сүүлийн гурван сард $name дээр $amount зарцуулсан. Эдгээр огноо үүнийг тооцоогүй.';
  }

  @override
  String get planPlanNetFirst =>
      'Эхлээд аюулгүйн сан. Дүүртэл илүү төлбөр хүлээх тул эдгээр огноо харагдаж байгаагаас хойш болно.';

  @override
  String planPlanExtraTo(String name) {
    return 'Илүү төлбөр эхлээд $name руу орно.';
  }

  @override
  String get goalsShort => 'Зорилго';

  @override
  String get goalsTitle => 'Хуримтлалын зорилго';

  @override
  String get goalsSubtitle =>
      'Огноотой зүйлс: хурим, сургууль, машин, орон сууц.';

  @override
  String goalsDebtNote(String amount) {
    return 'Карт, зээлд $amount өртэй хэвээр байна. Энд одоо хуримтлуулах мөнгө тэдгээрийг төлөх хугацааг уртасгана.';
  }

  @override
  String get goalsNetNote =>
      'Аюулгүйн нөөц тань дүүрээгүй байна. Энд хийх мөнгийг эхлээд тийш хийж болно.';

  @override
  String goalBy(String date) {
    return 'эцсийн өдөр: $date';
  }

  @override
  String get goalOnTrack => 'хэвийн явж байна';

  @override
  String goalBehind(String amount) {
    return '$amount хоцорсон';
  }

  @override
  String goalAsks(String amount) {
    return 'Төсөвт сард $amount';
  }

  @override
  String goalAsksThisMonth(String amount) {
    return 'Төсөвт энэ сард $amount';
  }

  @override
  String goalCatchUp(String date, String amount) {
    return '$date гэхэд бэлэн болгохын тулд одооноос сард $amount хийх хэрэгтэй.';
  }

  @override
  String goalAtUsual(String amount, String month) {
    return 'Сард $amount хийвэл $month бэлэн болно.';
  }

  @override
  String goalMoveDate(String month) {
    return 'Огноог $month болгох';
  }

  @override
  String goalMovedUndo(String name, String month) {
    return '$name: огноо $month боллоо';
  }

  @override
  String goalLate(String date, String amount) {
    return '$date өнгөрсөн, дахиад $amount хэрэгтэй.';
  }

  @override
  String get goalAskRest => 'Үлдсэнийг энэ сард төсөвлөх';

  @override
  String goalKeepUsual(String amount) {
    return 'Сард $amount хэвээр';
  }

  @override
  String goalAskRestUndo(String name) {
    return '$name: үлдсэнийг энэ сард төсөвлөх';
  }

  @override
  String goalKeepUsualUndo(String name) {
    return '$name: сар бүрийн дүнгээ хэвээр';
  }

  @override
  String goalReady(String amount) {
    return 'Бэлэн: $amount';
  }

  @override
  String get goalAdd => 'Зорилго нэмэх';

  @override
  String get goalNew => 'Шинэ зорилго';

  @override
  String get goalWhatFor => 'Юуны төлөө вэ?';

  @override
  String get goalExWedding => 'Хурим';

  @override
  String get goalExMission => 'Номлол';

  @override
  String get goalExUniversity => 'Их сургууль';

  @override
  String get goalExHome => 'Орон сууцны урьдчилгаа';

  @override
  String get goalExCar => 'Машин';

  @override
  String get goalHowMuch => 'Хэд вэ?';

  @override
  String get goalByWhen => 'Хэзээ гэхэд?';

  @override
  String goalWillAsk(String amount, String date) {
    return '$date хүртэл сард $amount.';
  }

  @override
  String goalWillAskNow(String amount) {
    return 'Энэ сард $amount.';
  }

  @override
  String goalGoesOnBudget(String name) {
    return 'Төсөвт «$name» нэртэй мөр болж орох ба нэг сарын зардалд тооцогдохгүй.';
  }

  @override
  String get goalAddButton => 'Нэмэх';

  @override
  String goalsFromExtraOne(String amount, String name) {
    return 'Одоо сард $amount «$name» руу орж байна. Хэрэв илүү төлбөрөөс гарвал эдгээр огноо хойшилно.';
  }

  @override
  String goalsFromExtraMany(String amount) {
    return 'Одоо сард $amount зорилгууд руу орж байна. Хэрэв илүү төлбөрөөс гарвал эдгээр огноо хойшилно.';
  }

  @override
  String get planEmoji => 'Ангиллын дүрс';

  @override
  String get planEmojiHint => 'Нэрийн өмнө харуулах жижиг дүрс (заавал биш).';

  @override
  String get planTypeQ => 'Төсвийн ангиллын төрлийг сонгоно уу:';

  @override
  String get planTypeDay => 'Хэрэгцээгээр зарцуулах';

  @override
  String get planBuildingUp => 'хуримтлуулж байна';

  @override
  String get planTypeDayMeans =>
      'Хүнс, шатахуун, машины засвар зэрэгт. Хэрэгтэй үедээ зарцуулна.';

  @override
  String get planTypeBill => 'Төлбөр';

  @override
  String get planTypeBillMeans => 'Тогтсон өдөр хэн нэгэнд нэг дор төлнө.';

  @override
  String get planTypeBillFor => 'Түрээс, даатгал, сургалтын төлбөр';

  @override
  String get planTypeGoal => 'Хуримтлалын зорилго';

  @override
  String get planTypeGoalMeans =>
      'Тодорхой өдөр гэхэд хуримтлуулаад, дараа нь өөрөө зарцуулна.';

  @override
  String get planTypeGoalFor => 'Зөөврийн компьютер, жил бүрийн Шинэ жил';

  @override
  String get planReadyBy => 'Бэлэн болох өдөр';

  @override
  String get planAddToBudget => 'Төсөвт нэмэх';

  @override
  String get planAddThenAnother => 'Нэмээд, дараагийнхыг эхлүүлэх';

  @override
  String get goalEnterDate => 'Хэзээ гэхэд хэрэгтэйг оруулна уу';

  @override
  String get goalDone => 'Дууссан';

  @override
  String goalDoneUndo(String name) {
    return '$name: дууссан';
  }

  @override
  String get goalDoneStatus => 'Дууссан';

  @override
  String goalDoneLeft(String amount, String name) {
    return 'Төсвийн «$name» мөрөнд $amount үлдсэн байна.';
  }

  @override
  String get goalDoneNote => 'Төсөв үүнд өөр мөнгө хүсэхгүй.';

  @override
  String goalsTotal(String amount) {
    return 'Энэ сард зорилгууддаа $amount';
  }

  @override
  String get planFitAside => 'Хуримтлал';

  @override
  String get planFitIncome => 'Орлого';

  @override
  String planFitToCome(String amount) {
    return 'Цаашид орох: $amount';
  }

  @override
  String phoneCategoryTakenMeanwhile(String name) {
    return 'Энэ хуудас нээлттэй байх үед компьютер $name ангиллыг авчихсан тул эдгээр өөрчлөлт хадгалагдсангүй. Компьютерын Төсөв хуудсанд өөрчилнө үү.';
  }

  @override
  String ledgerPhoneBill(String name, String amount, String date) {
    return '$name · $amount, төлөх өдөр: $date';
  }

  @override
  String ledgerPhoneBillPassed(String name, String amount, String date) {
    return '$name · $amount, төлөх өдөр: $date — өнгөрсөн';
  }

  @override
  String ledgerPhoneBillPaid(String name, String amount) {
    return '$name · $amount төлөгдсөн';
  }

  @override
  String ledgerPhoneBillPayGone(String name, String amount) {
    return '$name $amount-ийн төлбөргүй орж ирлээ: түүний тохируулсан орлого орох өдрийг энэ компьютер дээр устгасан';
  }

  @override
  String ledgerPhoneAmountPayGone(String name, String amount) {
    return '$name $amount дүнгүй орж ирлээ: түүний тохируулсан орлого орох өдрийг энэ компьютер дээр устгасан';
  }

  @override
  String ledgerPhoneBillKept(String name, String amount) {
    return '$name энд аль хэдийн байсан тул утасны $amount-ийн төлбөрийг ашиглаагүй';
  }

  @override
  String ledgerPhoneAmountKept(String name, String amount) {
    return '$name энд аль хэдийн байсан тул утасны $amount дүнг ашиглаагүй';
  }

  @override
  String ledgerPhoneChangedBill(String name, String amount, String date) {
    return '$name-г орж ирсний дараа утсан дээр өөрчилсөн: $amount, төлөх өдөр: $date. Энэ компьютерынх хэвээр үлдэнэ';
  }

  @override
  String ledgerPhoneChangedAmount(String name, String amount) {
    return '$name-г орж ирсний дараа утсан дээр өөрчилсөн: $amount. Энэ компьютерынх хэвээр үлдэнэ';
  }

  @override
  String ledgerPhoneChanged(String name) {
    return '$name-г орж ирсний дараа утсан дээр өөрчилсөн. Энэ компьютерынх хэвээр үлдэнэ';
  }

  @override
  String ledgerPhoneNotesMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Өөр $count: Төсөв хуудсыг харна уу',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingCategoryBill(String amount, String date) {
    return 'шинэ ангилал · $amount, төлөх өдөр: $date';
  }

  @override
  String phoneWaitingCategoryAmount(String amount) {
    return 'шинэ ангилал · $amount';
  }

  @override
  String planBandStepOf(int n) {
    return '4 алхмын $n-р нь';
  }

  @override
  String get planBandNoMonth => 'Энэ бол тусад нь хадгалсан нэг сарын зардал.';

  @override
  String ledgerRestoreShared(String folder) {
    return '$folder хавтсыг хуваалцаж буй бусад компьютер, утсанд ч энэ нөөц очно. Нөөц хийснээс хойш тэдний өөрчилсөн бөгөөд энэ компьютерт аль хэдийн ирсэн зүйл нөөцөд байгаагаар нь буцна.';
  }

  @override
  String ledgerEraseShared(String folder) {
    return '$folder хавтсыг хуваалцаж буй бусад компьютер, утсан дээр ч бүгд устна. Тэдний өөрчилсөн ч хараахан илгээгээгүй зүйл дараа нь орж ирнэ.';
  }

  @override
  String get ledgerSinceBackup => 'Энэ нөөцийг хийснээс хойш';

  @override
  String ledgerSinceAddedOn(int count, String device) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$device дээр нэмсэн $count гүйлгээ алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Энэ компьютер дээр нэмсэн $count гүйлгээ алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedThisPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Энэ утсан дээр нэмсэн $count гүйлгээ алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedYourPhone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Утсан дээр нэмсэн $count гүйлгээ алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAddedElsewhere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Өөр компьютер дээр нэмсэн $count гүйлгээ алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Түүнээс хойш нэмсэн $count гүйлгээ алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Түүнээс хойш өөрчилсөн $count гүйлгээ өмнөх байдалдаа буцна.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Түүнээс хойш устгасан $count гүйлгээ буцаж ирнэ.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAccount(String account) {
    return 'Түүнээс хойш нэмсэн $account алга болно.';
  }

  @override
  String ledgerSinceAccounts(int count) {
    return 'Түүнээс хойш нэмсэн $count данс алга болно.';
  }

  @override
  String ledgerSinceReconcile(String account, String date) {
    return '$account: $date өдөр тулгасан. Сэргээвэл тэр тулгалт арилна.';
  }

  @override
  String ledgerSinceReconcileShared(String account, String date) {
    return '$account: $date өдөр тулгасан. Сэргээвэл тэр тулгалт бүх төхөөрөмж дээр арилна.';
  }

  @override
  String ledgerSinceUnlocks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Түүний түгжсэн $count гүйлгээг дахин өөрчилж болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceCategories(int count) {
    return 'Түүнээс хойш нэмсэн $count ангилал алга болно.';
  }

  @override
  String ledgerSinceCategoriesBack(int count) {
    return 'Түүнээс хойш устгасан $count ангилал буцаж ирнэ.';
  }

  @override
  String ledgerSinceImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Түүнээс хойш банкны файлаас оруулсан $count гүйлгээ алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceCounts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Түүнээс хойш хийсэн $count бэлэн мөнгөний тоолт алга болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceBroughtBack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Энэ нөөцөөс өмнө устгаад, түүнээс хойш буцааж авчирсан $count гүйлгээ дахин устгагдана.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceRenamed(int count, String payee) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Түүнээс хойш $payee гэж харагдах болсон $count гүйлгээ хуучин харилцагч руугаа буцна.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceRenamedMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Түүнээс хойш харилцагчийн нэр өгсөн $count гүйлгээ хуучин харилцагч руугаа буцна.',
    );
    return '$_temp0';
  }

  @override
  String get ledgerSinceNothing =>
      'Энэ нөөцийг хийснээс хойш юу ч өөрчлөгдөөгүй.';

  @override
  String ledgerRestoreSharedOne(String device, String folder) {
    return '$device дээр ч энэ нөөц $folder-оор очно.';
  }

  @override
  String ledgerRestoreSharedTwo(String first, String second, String folder) {
    return '$first, $second дээр ч энэ нөөц $folder-оор очно.';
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
          '$first, $second болон өөр $count төхөөрөмж дээр ч энэ нөөц $folder-оор очно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceConfirmed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Түүнээс хойш баталгаажуулсан $count цалин, төлбөр баталгаажаагүй болно.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count гүйлгээний тэмдэглэгээ өмнөх байдалдаа буцна.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAssigned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ангиллын хуваарилсан дүн өмнөх байдалдаа буцна.',
    );
    return '$_temp0';
  }

  @override
  String ledgerSinceAccountBack(String account) {
    return 'Түүнээс хойш устгасан $account буцаж ирнэ.';
  }

  @override
  String ledgerSinceAccountsBack(int count) {
    return 'Түүнээс хойш устгасан $count данс буцаж ирнэ.';
  }

  @override
  String get ledgerSinceSettings =>
      'Түүнээс хойш өөрчилсөн бусад тохиргоо ч буцна.';

  @override
  String get ledgerSinceSettingsOnly =>
      'Түүнээс хойш өөрчилсөн тохиргоо өмнөх байдалдаа буцна.';

  @override
  String ledgerSinceDifference(String amount) {
    return 'Түүний $amount зөрүү ч арилна.';
  }

  @override
  String get ledgerRestoreSharedUnsent =>
      'Тэдний оруулсан ч хараахан илгээгээгүй зүйл дараа нь орж ирнэ.';

  @override
  String phoneAskTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count зүйл энд болон компьютер дээр өөрчлөгдсөн',
    );
    return '$_temp0';
  }

  @override
  String get phoneAskBody =>
      'Эдгээрийн хувьд өөрчлөхгүй бол энэ утасны хувилбар үлдэнэ. Бусад нь хадгалахад орж ирнэ.';

  @override
  String get phoneAskThisPhone => 'Энэ утас';

  @override
  String get phoneAskKeepingMine => 'Энэ утасных үлдэнэ';

  @override
  String get phoneAskKeepingMineDeleted =>
      'Устгасан хэвээр үлдэнэ (энэ утасных)';

  @override
  String phoneAskKeepingTheirs(String computer) {
    return '$computer дээрхийг үлдээнэ';
  }

  @override
  String phoneAskKeepingTheirsDeleted(String computer) {
    return 'Устгасан хэвээр үлдэнэ ($computer дээрх)';
  }

  @override
  String get phoneAskKeepingNeither => 'Урьдынхаар нь үлдээнэ';

  @override
  String get phoneAskChange => 'Өөрчлөх';

  @override
  String get phoneAskKeepMine => 'Энэ утасных үлдээх';

  @override
  String get phoneAskKeepMineDeleted => 'Устгасан хэвээр үлдээх (энэ утасных)';

  @override
  String get phoneAskSave => 'Хадгалах';

  @override
  String phoneAskLine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count зүйл энд болон компьютер дээр өөрчлөгдсөн. Аль нь үлдэхийг сонгоно уу.',
    );
    return '$_temp0';
  }

  @override
  String get phoneApartTitle =>
      'Энэ утасны дэвтэр болон хавтсан дахь дэвтрийг нэгтгэх боломжгүй';

  @override
  String phoneApartBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Хавтсан дахь дэвтрийг үлдээж болно. Энэ утсан дээр хийсэн $count гүйлгээ компьютерт хараахан ороогүй тул алдагдана.',
      zero: 'Хавтсан дахь дэвтрийг үлдээж болно. Энэ утсан дээр хийсэн зүйл алдагдахгүй.',
    );
    return '$_temp0';
  }

  @override
  String get phoneApartKeepFolder => 'Хавтсан дахь дэвтрийг үлдээх';

  @override
  String get phoneProblemAnswer =>
      'Хоёр компьютер дээр өөрчлөгдсөн зүйлийн сонголтыг хадгалж чадсангүй';

  @override
  String get phoneApartBodyOther =>
      'Хавтсан дахь дэвтрийг үлдээж болно. Энэ утсан дээр хийсэн, компьютерт хараахан ороогүй өөрчлөлт, жишээ нь оноосон дүн, алдагдана.';

  @override
  String phoneApartBodyMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Хавтсан дахь дэвтрийг үлдээж болно. Энэ утсан дээр хийсэн $count гүйлгээ болон бусад өөрчлөлт компьютерт хараахан ороогүй тул алдагдана.',
    );
    return '$_temp0';
  }

  @override
  String get phoneAskChoose => 'Нэгийг сонгоно уу:';

  @override
  String phoneAskChanged(String when) {
    return 'Өөрчилсөн: $when';
  }

  @override
  String phoneAskSummary(int mine, String computer, int theirs, int neither) {
    return 'Энэ утасных: $mine · $computer дээрх: $theirs · Урьдынх: $neither';
  }

  @override
  String get phoneBudgetAddTransaction => 'Гүйлгээ нэмэх';

  @override
  String get phoneClearAssigned => 'Хуваарилсныг цэвэрлэх';

  @override
  String phoneAssignedCleared(String category) {
    return '$category ангиллын хуваарилсныг цэвэрлэсэн';
  }

  @override
  String phoneIncomeIn(String month) {
    return 'Орлого · $month';
  }

  @override
  String phoneIncomeUntil(String date) {
    return '$date хүртэл орлого';
  }

  @override
  String get phonePaydayCame => 'орсон';

  @override
  String get phonePaydayAhead => 'цаашид орох';

  @override
  String get phonePaydayMissed => 'ороогүй';

  @override
  String phonePaydayInto(String account) {
    return 'данс: $account';
  }

  @override
  String get phoneNoPaydays => 'Энэ үед орлого орох өдөр алга.';

  @override
  String get phoneOpenIncome => 'Орлого орох өдрүүдийг харах';

  @override
  String get phoneIncomeRules => 'Дээрх орлого эдгээрээс орж ирнэ.';

  @override
  String get phoneLeaveAsk => 'Хадгалахгүйгээр гарах уу?';

  @override
  String get phoneKeepEditing => 'Засахаа үргэлжлүүлэх';

  @override
  String get phoneLeaveIt => 'Гарах';

  @override
  String phoneStopPayNext(String name, String amount, String date) {
    return '$name зогсоно. $date-нд орох $amount цаашид тооцогдохгүй. Орсон орлого хэвээр үлдэнэ.';
  }

  @override
  String phoneStopPayNoNext(String name) {
    return '$name зогсоно. Орсон орлого хэвээр үлдэнэ.';
  }

  @override
  String get phoneStopPayMonth => 'Одооноос тэдгээр сараар төлөвлөгдөнө.';

  @override
  String get phoneShowAgain => 'Дахин харуулах';

  @override
  String phoneAccountShown(String name) {
    return '$name буцаж гарлаа';
  }

  @override
  String get accountEditMenu => 'Засах…';

  @override
  String accountEditTitle(String name) {
    return '$name засах';
  }

  @override
  String accountEdited(String name) {
    return '$name-н өөрчлөлт хадгалагдлаа';
  }

  @override
  String get accountKindBankOrCash => 'Банкны данс эсвэл бэлэн мөнгө';

  @override
  String accountToOwedFlips(
    String name,
    String amount,
    String before,
    String after,
  ) {
    return '$name зээлийн карт эсвэл зээл болно. Эхний үлдэгдэл $amount нь $amount өр болж, цэвэр хөрөнгө $before-аас $after болно.';
  }

  @override
  String accountToBankFlips(
    String name,
    String amount,
    String before,
    String after,
  ) {
    return '$name банкны данс болно. Эхэнд байсан $amount өр нь $amount мөнгө болж, цэвэр хөрөнгө $before-аас $after болно.';
  }

  @override
  String accountToOwed(String name, String before) {
    return '$name зээлийн карт эсвэл зээл болно. Гүйлгээнүүдийн дүн өөрчлөгдөхгүй, цэвэр хөрөнгө $before хэвээр үлдэнэ.';
  }

  @override
  String accountToBank(String name, String before) {
    return '$name банкны данс болно. Гүйлгээнүүдийн дүн өөрчлөгдөхгүй, цэвэр хөрөнгө $before хэвээр үлдэнэ.';
  }

  @override
  String reconcileStayUncleared(int count, String date) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$date хүртэлх $count гүйлгээ баталгаажаагүй бөгөөд хэвээр үлдэнэ.',
    );
    return '$_temp0';
  }

  @override
  String reconcileWorkingWillBe(String amount) {
    return 'Үлдэгдэл $amount болно.';
  }

  @override
  String reconcileOwedWillBe(String amount) {
    return 'Өр $amount болно.';
  }

  @override
  String phonePayeesFit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Энэ хугацааны ангилаагүй $count мөр энд байгаа харилцагчид таарч байна',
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
      other: '$payee: $count мөр, $amount, $category руу',
    );
    return '$_temp0';
  }

  @override
  String get phonePayeesFind => 'Харилцагч хайх';

  @override
  String phonePayeesFiled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөрийг ангилав',
    );
    return '$_temp0';
  }

  @override
  String get setupStepMoney => 'Мөнгө';

  @override
  String get setupMoneyHeading => 'Өнөөдөр дансанд тань байгаа мөнгө';

  @override
  String get setupMoneyLine =>
      'Таны төсөв дансанд тань байгаа мөнгө болон өнөөдрөөс хойш орж ирэх орлогыг ашиглана.';

  @override
  String get setupFromAccounts => 'Таны данснаас';

  @override
  String get setupOwedNote =>
      'Зээлийн карт, зээлийн өр энд хасагдахгүй. Тус бүрийн төлбөр Төсөв хуудсанд ангилал болно.';

  @override
  String get setupEmergencyQ =>
      'Энэ мөнгөний аль нэг хэсгийг гэнэтийн зардалд зориулж хадгалдаг уу?';

  @override
  String setupEmergencyHint(String name) {
    return 'Энэ нь таны «$name»-д орох тул төсөв үүнийг зарцуулахаар санал болгохгүй.';
  }

  @override
  String setupEmergencyMore(String amount) {
    return 'Энэ нь таны төсвийн ашиглах мөнгөнөөс их тул төсөв $amount дутуу эхэлнэ.';
  }

  @override
  String setupFinishAssign(String amount, String name) {
    return '$name-д $amount хуваарилаад тохиргоог дуусгах';
  }

  @override
  String get walkStepBills => 'Төлбөрүүд';

  @override
  String get walkStepDebts => 'Зээлийн карт, зээл';

  @override
  String get walkStepAssign => 'Хуваарилах';

  @override
  String get walkBills =>
      'Тогтсон өдөр төлдөг төлбөрүүдээсээ эхлээрэй, жишээ нь түрээс, СӨХ, Storepay-н хуваан төлөлт.';

  @override
  String get walkBillsWhy =>
      'Төлбөр бүр өдөртэйгөө ангилал болох тул урьдчилсан тооцоо түүнийг тооцоолно.';

  @override
  String get walkBillsWhyCards =>
      'Төлбөр бүр өдөртэйгөө ангилал болох тул урьдчилсан тооцоо түүнийг тооцоолно. Зээлийн карт, зээлийн төлбөр дараа нь.';

  @override
  String walkBillsSome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Танд $count төлбөр байна. Тогтсон өдөр төлдөг бүхнээ нэмээрэй.',
    );
    return '$_temp0';
  }

  @override
  String get walkAddBill => 'Төлбөр нэмэх';

  @override
  String get walkAllBills => 'Бүх төлбөрөө нэмсэн';

  @override
  String get walkNotNow => 'Одоо биш';

  @override
  String walkDebt(String account, String amount) {
    return '$account $amount өртэй. Үүнийг төлөх төлбөрийг нэмбэл таны төсөв төлбөрийг төлөвлөнө.';
  }

  @override
  String walkAddDebtBill(String account) {
    return '$account-г төлөх төлбөр нэмэх';
  }

  @override
  String get walkDay =>
      'Дараа нь өдөр тутмын зардал, жишээ нь хүнс, автобусны мөнгө.';

  @override
  String get walkDayWhy =>
      'Тус бүрд зарцуулах дүн өгөх бөгөөд энэ хуудас үлдэгдлийг нь харуулна.';

  @override
  String get walkAddDay => 'Хэрэгцээгээр зарцуулах ангилал нэмэх';

  @override
  String get walkAllDay => 'Өдөр тутмын зардлаа бүгдийг нь нэмсэн';

  @override
  String get walkAssign =>
      'Одоо ангилал бүрд мөнгийг нь өгөөрэй: доорх «Ангиллуудыг дүүргэх» нь тус бүрд төлөвлөсөн дүнг нь өгнө.';

  @override
  String walkAssignWait(String date) {
    return 'Таны тогтмол орлого $date-нд орж ирнэ. Дараа нь доорх «Ангиллуудыг дүүргэх» нь ангилал бүрд мөнгийг нь өгнө.';
  }

  @override
  String get walkAssignNoPay =>
      'Мөнгө орж ирэхэд доорх «Ангиллуудыг дүүргэх» нь ангилал бүрд мөнгийг нь өгнө.';

  @override
  String get phoneWalkAssign =>
      'Одоо ангилал бүрд мөнгийг нь өгөөрэй: нэгийг нь товшоод «Ангиллыг дүүргэх» нь төлөвлөсөн дүнг нь өгнө.';

  @override
  String phoneWalkAssignWait(String date) {
    return 'Таны тогтмол орлого $date-нд орж ирнэ. Дараа нь ангилал товшоод «Ангиллыг дүүргэх» нь мөнгийг нь өгнө.';
  }

  @override
  String get phoneWalkAssignNoPay =>
      'Мөнгө орж ирэхэд ангилал товшоод «Ангиллыг дүүргэх» нь мөнгийг нь өгнө.';

  @override
  String phoneWalkDone(String step) {
    return '«$step» дууссан';
  }

  @override
  String get walkAssignShort =>
      'Та байгаа мөнгөнөөсөө илүүг хуваарилсан байна. Аль нэг ангиллаас буцааж авах эсвэл илүү мөнгө орж ирэхийг хүлээгээрэй.';

  @override
  String get phoneStartRestoreNote =>
      'Надад Тохиргооны «Нөөцлөх…» товчоор хадгалсан нөөц файл бий. Энэ утас өөрийн хуулбартай болно.';

  @override
  String get phoneStartOpenNote =>
      'Манай өрх BetterBudget-ийг компьютер эсвэл өөр утсан дээр аль хэдийн ашиглаж байгаа бөгөөд дэвтэр нь Google Drive зэрэг хавтсанд байгаа. Энэ утас түүнийг хуваалцана.';

  @override
  String get phoneNewKeyIntro =>
      'BetterBudget таны дэвтэр болон нөөц хуулбаруудыг шифрлэдэг. Энэ түлхүүр тэдгээрийг компьютер эсвэл өөр утсан дээр, мөн энэ утас алга болбол шинэ утсан дээр нээнэ. Энэ нь зөвхөн нэг удаа харагдана: BetterBudget хуулбарыг нь хадгалдаггүй бөгөөд сольж болохгүй.';

  @override
  String get phoneNewKeyWhere =>
      'Үүнийг энэ утаснаас хол, та болон мөнгийг тантай хамт зохицуулдаг хүн олж чадах газар хадгал: чухал бичиг баримттайгаа хамт хэвлэж, эсвэл нууц үгийн менежерт.';

  @override
  String get phoneNewKeyCopiedWarning =>
      'Хуулсан · үргэлжлүүлэхээсээ өмнө энэ утаснаас өөр газар буулгаж хадгал. Санах ой нэг минутын дараа цэвэрлэгдэнэ.';

  @override
  String get phoneNewKeyNotKeptWarning =>
      'Хуулахгүйгээр үргэлжлүүлбэл түлхүүр үгүй болно: BetterBudget үүнийг дахин харуулж чадахгүй бөгөөд энэ утас алга болбол таны дэвтэр болон нөөц хуулбаруудыг нээх боломжгүй.';

  @override
  String get phoneNewLedgerFailed => 'Энэ утсан дээр дэвтэр үүсгэж чадсангүй';

  @override
  String get phoneRestoreFailed =>
      'Энэ нөөц хуулбарыг энэ утсан дээр сэргээж чадсангүй';

  @override
  String get phoneOwnCantOpen => 'Энэ утсан дээрх дэвтрийг нээж чадсангүй';

  @override
  String get phoneNewerLedger =>
      'Энэ дэвтрийг BetterBudget-ийн шинэ хувилбар хадгалсан байна';

  @override
  String get phoneNewerLedgerBody =>
      'Үүнд юу ч өөрчлөгдөөгүй. Нээхийн тулд энэ утсан дээрх BetterBudget-ийг шинэчилнэ үү.';

  @override
  String get phoneOtherWays => 'Эхлэх өөр арга';

  @override
  String get phoneNoRegularPayToast =>
      'Тогтмол орлогогүй: апп үүнийг асуухгүй. Өөрчлөхийн тулд Төсөв дээрх Орлого дээр дарна уу.';

  @override
  String get setupSaveInQ => 'Та аль валютаар хуримтлал хийдэг вэ?';

  @override
  String get setupSaveInHint =>
      'Таны Аюулгүйн сан энэ валютаар хадгалагдах бөгөөд төсөв эхлээд үүгээр тоолно.';

  @override
  String setupMoneyHeadingOn(String date) {
    return '$date-ны өдөр таны дансанд байсан мөнгө';
  }

  @override
  String setupHadFollows(String start, String from, String end) {
    return 'Таны төсөв $start-ны өдөр дансанд байсан мөнгийг ашиглана. $from-аас $end хүртэл нэмсэн гүйлгээ үүнийг өөрчилнө.';
  }

  @override
  String get planSumOverdrawn => 'Төсөв эхлэхэд хэтэрсэн';

  @override
  String get planKeyOverOverdrawn => 'Төсөв эхлэхэд хэтэрсэн';

  @override
  String planKeyOverOverdrawnPart(String amount) {
    return 'Төсөв эхлэхэд $amount хэтэрсэн';
  }

  @override
  String phoneWaitingOwn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count гүйлгээ таны дэвтэрт хараахан ороогүй байна',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingCategoriesOwn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count шинэ ангилал таны дэвтэрт хараахан ороогүй байна',
    );
    return '$_temp0';
  }

  @override
  String phoneWaitingBothOwn(int entries, int categories) {
    return '$entries гүйлгээ, $categories шинэ ангилал таны дэвтэрт хараахан ороогүй байна';
  }

  @override
  String get phoneWaitingTitleOwn => 'Дэвтэрт хараахан ороогүй';

  @override
  String get phoneCountCantGoInOwn =>
      'Энэ данс бэлэн мөнгөний данс байхаа больсон тул энэ тооллогыг оруулах боломжгүй.';

  @override
  String phoneDailyCopyWhen(String when) {
    return '$when · энэ утсан дээр';
  }

  @override
  String phoneDailyCopyFailingSince(String when) {
    return 'Хийгдэхгүй байна · сүүлийн хуулбар: $when. Утсанд зай байгаа эсэхийг шалгаад утаснаас гадна нөөцлөнө үү.';
  }

  @override
  String get phoneDailyCopyFailingNone =>
      'Хийгдэхгүй байна. Утсанд зай байгаа эсэхийг шалгаад утаснаас гадна нөөцлөнө үү.';

  @override
  String get phoneCopiedElsewhereNever =>
      'Хараахан үгүй · “Нөөцлөх…” утаснаас гадна хуулбар хадгална';

  @override
  String get phoneBackupsNote =>
      'Өдөр бүрийн хуулбарууд энэ утсан дээр байдаг тул утас алга болох, эвдэрвэл тус болохгүй: үе үе Google Drive руу нөөцлөөрэй. Нөөцийг зөвхөн сэргээх түлхүүрээр тань нээнэ, тиймээс түүнийг ч бас энэ утаснаас гадна хадгалаарай. Сэргээхээс өмнө одоо байгаа өгөгдлийг тань хадгалах ба Буцаах нь түүнийг эргүүлж авчирна.';

  @override
  String get phoneBackedUp => 'Нөөцөллөө';

  @override
  String get phoneCouldntBackUp => 'Нөөцөлж чадсангүй · дахин оролдоно уу';

  @override
  String phoneRestoredFrom(String date) {
    return '$date өдрийн хуулбарыг сэргээлээ · өмнөх өгөгдөл тань хадгалагдсан';
  }

  @override
  String get phoneBackupsNoteIos =>
      'Өдөр бүрийн хуулбарууд энэ утсан дээр байдаг тул утас алга болох, эвдэрвэл тус болохгүй: үе үе iCloud Drive эсвэл Google Drive руу нөөцлөөрэй. Нөөцийг зөвхөн сэргээх түлхүүрээр тань нээнэ, тиймээс түүнийг ч бас энэ утаснаас гадна хадгалаарай. Сэргээхээс өмнө одоо байгаа өгөгдлийг тань хадгалах ба Буцаах нь түүнийг эргүүлж авчирна.';

  @override
  String get phoneCopiesHere => 'Энэ утсан дээрх хуулбарууд';

  @override
  String phoneCopyBeforeRestore(String when) {
    return '$when · сэргээхээс өмнө хадгалсан';
  }

  @override
  String get phoneSavedOnPhone =>
      'Энэ утсан дээр хадгаллаа · утас алга болбол тус болохгүй. Оронд нь Google Drive руу нөөцлөөрэй.';

  @override
  String get phoneShareRow => 'Өөр утас эсвэл компьютер дээр ашиглах';

  @override
  String get phoneShareRowAlone => 'Дэвтэр тань зөвхөн энэ утсан дээр байна';

  @override
  String phoneShareRowStored(String folder) {
    return '$folder хавтсанд хадгалагдсан · өөр юу ч хараахан нээгээгүй';
  }

  @override
  String get phoneShareRowStoredNoName =>
      'Таны сонгосон хавтсанд хадгалагдсан · өөр юу ч хараахан нээгээгүй';

  @override
  String phoneShareRowAlso(String name) {
    return 'Мөн $name дээр';
  }

  @override
  String get phoneShareTitle => 'Өөр утас эсвэл компьютер';

  @override
  String get phoneShareIntro =>
      'Дэвтэр тань зөвхөн энэ утсан дээр байна. Хоёр дахь утас эсвэл компьютер дээр бас ашиглахын тулд түүнийг хавтас руу зөөнө, тэгээд тус бүр тэндээс нээнэ.';

  @override
  String get phoneShareIntroIos =>
      'Дэвтэр тань зөвхөн энэ утсан дээр байна. Хоёр дахь утас эсвэл компьютер дээр бас ашиглахын тулд түүнийг хавтас руу зөөнө, тэгээд тус бүр тэндээс нээнэ.';

  @override
  String get phoneShareStepHere => 'Энэ утсан дээр';

  @override
  String get phoneShareStepHereBody =>
      'Нөгөө утас эсвэл компьютер бас нээж чадах Google Drive доторх хавтас сонгоно уу: ижил Google бүртгэлд, эсвэл тэдний бүртгэлтэй хуваалцсан хавтас. Дэвтэр тань тэнд шифрлэгдэж хадгалагдаж, өөрчлөлт бүрийн дараа шинэчлэгдэнэ. Сүлжээгүй үед ч ажилласаар байна.';

  @override
  String get phoneShareStepHereBodyIos =>
      'Нөгөө утас эсвэл компьютер бас нээж чадах iCloud Drive эсвэл Google Drive доторх хавтас сонгоно уу: ижил бүртгэлд, эсвэл тэдний бүртгэлтэй хуваалцсан хавтас. Android утас эсвэл Windows компьютерт Google Drive-ийг сонгоно уу. Дэвтэр тань тэнд шифрлэгдэж хадгалагдаж, өөрчлөлт бүрийн дараа шинэчлэгдэнэ. Сүлжээгүй үед ч ажилласаар байна.';

  @override
  String phoneShareStoredIn(String folder) {
    return '$folder хавтсанд хадгалагдсан';
  }

  @override
  String get phoneShareStoredInNoName => 'Таны сонгосон хавтсанд хадгалагдсан';

  @override
  String get phoneShareMoveBack => 'Энэ утас руу буцааж зөөх';

  @override
  String get phoneShareStepThere => 'Нөгөө утас эсвэл компьютер дээр';

  @override
  String get phoneShareStepThereBody =>
      'BetterBudget-ийг суулгаад «Дэвтэр нээх»-ийг дарж, сэргээх түлхүүрээ бичээд, ижил хавтсыг сонгоно уу. Компьютер дээр Google Drive эсвэл iCloud Drive суулгасны дараа хавтас харагдана.';

  @override
  String get phoneShareKeyNote =>
      'Сэргээх түлхүүр тань эхлэхэд харуулсан, энэ утаснаас гадна хадгалсан түлхүүр юм. Түүнгүйгээр нөгөө нь дэвтрийг тань нээж чадахгүй.';

  @override
  String get phoneShareNoneYet =>
      'Хараахан юу ч нээгээгүй байна. Нээвэл энд нэрээр нь харагдана.';

  @override
  String phoneShareOpenedOn(String name) {
    return '$name дээр нээсэн';
  }

  @override
  String get phoneShareOpenedUnnamed => 'Өөр утас эсвэл компьютер дээр нээсэн';

  @override
  String phoneShareMoved(String folder) {
    return 'Дэвтэр тань $folder хавтас руу зөөгдлөө';
  }

  @override
  String get phoneShareMovedNoName =>
      'Дэвтэр тань таны сонгосон хавтас руу зөөгдлөө';

  @override
  String phoneShareBack(String folder) {
    return 'Дэвтэр тань энэ утас руу буцаж ирлээ · $folder доторх файл тэндээ үлдэнэ';
  }

  @override
  String get phoneShareBackNoName =>
      'Дэвтэр тань энэ утас руу буцаж ирлээ · хавтас доторх файл тэндээ үлдэнэ';

  @override
  String get phoneShareHasLedgerTitle => 'Энэ хавтсанд аль хэдийн дэвтэр байна';

  @override
  String get phoneShareHasLedgerBody =>
      'Хэрэв солих бол тэр дэвтрийг эхлээд энэ утсан дээр, Нөөц хуулбар хэсэгт хадгалах ба түүнийг зөвхөн өөрийнх нь сэргээх түлхүүрээр нээнэ. Энэ хавтаснаас нээсэн хүн бүр таны дэвтрийг авна. Үлдээхийн тулд «Болих»-ыг дараад өөр хавтас сонгоно уу.';

  @override
  String phoneCopyFromFolder(String when) {
    return '$when · хавтсанд байсан дэвтэр';
  }

  @override
  String get phoneShareBackAskTitle => 'Дэвтрээ энэ утас руу буцааж зөөх үү?';

  @override
  String phoneShareBackAskOne(String name) {
    return '$name энэ утасны өөрчлөлтийг авахаа больж, түүн дээр оруулсан зүйл энэ утсанд ирэхгүй. Түүнээс хойш тус бүр өөрийн дэвтэртэй болно. Хавтас доторх файл тэндээ үлдэнэ.';
  }

  @override
  String get phoneShareBackAskOthers =>
      'Үүнийг нээсэн бусад утас, компьютер энэ утасны өөрчлөлтийг авахаа больж, тэдгээр дээр оруулсан зүйл энэ утсанд ирэхгүй. Түүнээс хойш тус бүр өөрийн дэвтэртэй болно. Хавтас доторх файл тэндээ үлдэнэ.';

  @override
  String get languageSameAsPhone => 'Энэ утастай адил';

  @override
  String get thePhone => 'утас';

  @override
  String get phoneSettingsThisPhone => 'Энэ утас';

  @override
  String get phoneSettingsName => 'Энэ утасны нэр';

  @override
  String get phoneSettingsNameNote =>
      'Таны дэвтрийг хаана ч нээсэн, энэ утаснаас оруулсан зүйлсийн хажууд харагдана.';

  @override
  String get phoneSecurityNote =>
      'Таны дэвтэр болон нөөц хуулбаруудыг шифрлэсэн. Сэргээх түлхүүр тань тэдгээрийг өөр утас эсвэл компьютер дээр нээнэ. BetterBudget түлхүүрийн хуулбарыг хадгалдаггүй.';

  @override
  String get phoneShowInAccounts => 'Дансанд харуулах';

  @override
  String phoneBackInAccounts(String name) {
    return '$name Данс руу буцаж орлоо';
  }

  @override
  String phoneCopyBeforeStartOver(String when) {
    return '$when · Шинээр эхлэхээс өмнө хадгалсан';
  }

  @override
  String get budgetsFirstName => 'Гэр бүл';

  @override
  String get budgetsSwitcherLabel => 'Төсөв';

  @override
  String get settingsBudgetsTitle => 'Төсвүүд';

  @override
  String get settingsBudgetsHint =>
      'Данс, ангилал бүр нэг төсөвт хамаарна. Шинээр нэмсэн нь нээлттэй байгаа төсөвт орно.';

  @override
  String get budgetsNew => 'Шинэ төсөв…';

  @override
  String get budgetsNewTitle => 'Шинэ төсөв';

  @override
  String get budgetsName => 'Нэр';

  @override
  String get budgetsAdd => 'Нэмэх';

  @override
  String get budgetsDelete => 'Устгах…';

  @override
  String budgetsDeleteTitle(String name) {
    return '$name-г устгах уу?';
  }

  @override
  String budgetsDeleteAccounts(String name, String names, String held) {
    return '$name төсвийн данс: $names, нийт $held.';
  }

  @override
  String budgetsDeleteNoAccounts(String name) {
    return '$name төсөвт данс байхгүй.';
  }

  @override
  String budgetsDeleteCounts(String name, int categories, int rows) {
    String _temp0 = intl.Intl.pluralLogic(
      categories,
      locale: localeName,
      other: '$categories ангилал',
      zero: 'ангилал байхгүй',
    );
    String _temp1 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other: '$rows гүйлгээ',
      zero: 'гүйлгээ байхгүй',
    );
    return '$name төсөвт $_temp0, $_temp1.';
  }

  @override
  String budgetsDeleteMove(String name, String first) {
    return '$name төсвийн данс, ангиллыг $first руу шилжүүлэх';
  }

  @override
  String budgetsDeleteMoveLine(String first) {
    return 'Бүх гүйлгээ хэвээр үлдэж, цаашид $first төсвийн Төсөв хуудсанд тооцогдоно.';
  }

  @override
  String budgetsDeleteTwins(String first, String names) {
    return '$first төсөвт $names аль хэдийн бий: $first төсөвт тус бүр хоёр болно, дараа нь нэгтгэж болно.';
  }

  @override
  String budgetsDeleteAll(String name) {
    return '$name төсвийн данс, ангилал, гүйлгээг устгах';
  }

  @override
  String budgetsDeleteAllLine(String name, int rows) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other:
          '$name төсвийн дансан дахь $rows гүйлгээ бүгд устгагдана, тулгасан нь ч мөн.',
      zero: '$name төсвийн дансанд устгах гүйлгээ алга.',
    );
    return '$_temp0';
  }

  @override
  String budgetsDeleteTransfers(String name, int count) {
    return '$name төсөв болон өөр төсвийн хооронд хийсэн $count шилжүүлэг нөгөө төсвийн талд үлдэнэ.';
  }

  @override
  String budgetsDeleteUndo(String name) {
    return 'Буцаах нь $name төсвийг доторх бүх зүйлтэй нь сэргээнэ.';
  }

  @override
  String budgetsDeleteTypeName(String name) {
    return 'Баталгаажуулахын тулд доорх нүдэнд “$name” гэж бичнэ үү.';
  }

  @override
  String budgetsDeleteButton(String name) {
    return '$name-г устгах';
  }

  @override
  String budgetsDeleted(String name) {
    return '$name устгагдлаа';
  }

  @override
  String get budgetsCancel => 'Болих';

  @override
  String get budgetsOpen => 'Нээх';

  @override
  String get budgetsIsOpen => 'Нээлттэй';

  @override
  String budgetsMade(String name) {
    return 'Шинэ төсөв: $name';
  }

  @override
  String settingsBudgetTitleNamed(String name) {
    return 'Төсөв: $name';
  }

  @override
  String get ledgerSectionSpending => 'Тайлан';

  @override
  String get monthShortNames =>
      '1-р сар|2-р сар|3-р сар|4-р сар|5-р сар|6-р сар|7-р сар|8-р сар|9-р сар|10-р сар|11-р сар|12-р сар';

  @override
  String get spendingMonth => 'Сар';

  @override
  String get spendingQuarter => '3 сар';

  @override
  String get spendingYear => 'Жил';

  @override
  String get spendingCustom => 'Өөрөө сонгох…';

  @override
  String get spendingEarlier => 'Өмнөх';

  @override
  String get spendingLater => 'Дараах';

  @override
  String spendingMonthsSpan(String from, String to, String year) {
    return '$year оны $from – $to';
  }

  @override
  String spendingMonthsSpanYears(
    String from,
    String fromYear,
    String to,
    String toYear,
  ) {
    return '$fromYear оны $from – $toYear оны $to';
  }

  @override
  String spendingDatesSpan(String from, String to) {
    return '$from – $to';
  }

  @override
  String get spendingFrom => 'Эхлэх';

  @override
  String get spendingTo => 'Дуусах';

  @override
  String spendingSpentIn(String span) {
    return 'Зарлага, $span';
  }

  @override
  String spendingNothing(String span) {
    return '$span: зарлага гараагүй.';
  }

  @override
  String get spendingLoose => 'Ангилалд ороогүй';

  @override
  String get spendingAll => 'Бүх зарлага';

  @override
  String spendingOnIn(String category, String span) {
    return '$category: зарлага, $span';
  }

  @override
  String spendingAssigned(String amount, String span) {
    return '$span: $amount хуваарилсан.';
  }

  @override
  String spendingShowRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мөрийг харах',
      one: 'Мөрийг харах',
    );
    return '$_temp0';
  }

  @override
  String get spendingWhere => 'Хаашаа зарцуулсан';

  @override
  String get spendingNoPayee => 'Харилцагчгүй';

  @override
  String spendingBeganNote(String date) {
    return 'Төсөв $date-нд эхэлсэн. Түүнээс өмнөх зарлагыг энд тооцохгүй.';
  }

  @override
  String get spendingCardPayments => 'Карт, зээлийн төлбөр';

  @override
  String get spendingFromSavings => 'Хуримтлалаас зарцуулсан';

  @override
  String get spendingViewBars => 'Багана';

  @override
  String get spendingViewPie => 'Дугуй';

  @override
  String spendingEverythingElse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Бусад: $count',
      one: 'Бусад: 1',
    );
    return '$_temp0';
  }

  @override
  String spendingEveryoneElse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Бусад харилцагч: $count',
      one: 'Бусад харилцагч: 1',
    );
    return '$_temp0';
  }

  @override
  String get spendingViewTime => 'Хугацаагаар';

  @override
  String spendingAverageMonth(String amount) {
    return 'Сард дунджаар $amount';
  }

  @override
  String spendingAverageWeek(String amount) {
    return 'Долоо хоногт дунджаар $amount';
  }

  @override
  String planRecurringToSetAsidePay(String amount, String date) {
    return '$date-ны орлогоос өмнө $amount хуваарилах үлдсэн';
  }

  @override
  String planRecurringToSetAsideMonth(String amount, String month) {
    return '$month: $amount хуваарилах үлдсэн';
  }

  @override
  String get accountMoveMenu => 'Өөр төсөвт шилжүүлэх…';

  @override
  String accountMoveTitle(String account, String budget) {
    return '$account-г $budget руу шилжүүлэх үү?';
  }

  @override
  String accountMoveRows(int rows, String budget, String from) {
    String _temp0 = intl.Intl.pluralLogic(
      rows,
      locale: localeName,
      other:
          '$rows гүйлгээ нь хамт шилжинэ: цаашид $from-д биш, $budget-н Төсөвт, тус бүр зарцуулсан сардаа тооцогдоно.',
      zero:
          'Одоогоор гүйлгээгүй. Цаашид $budget-н данс болж, зарлага нь тэнд тооцогдоно.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveFiled(String budget, String names) {
    return '$budget-д өөрийн $names ангилалд орно.';
  }

  @override
  String accountMoveMade(String budget, String names, String from) {
    return '$budget-д тэдгээрт зориулсан шинэ ангилал нэмэгдэнэ: $names. $from-н өөрийн ангилалд хуваарилсан мөнгө тэндээ үлдэнэ.';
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
      other: '$names-г $account-аас төлдөг. Цаашид $payer-аас төлнө.',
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
          '$names-г $account-аас төлдөг. $from-д тухайн валютын өөр данс байхгүй тул Засах хэсэгт сонгох хүртэл аль ч данснаас төлөгдөхгүй.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveAction(String budget) {
    return '$budget руу шилжүүлэх';
  }

  @override
  String accountMoved(String account, String budget) {
    return '$account-г $budget руу шилжүүллээ';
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
          '$rows гүйлгээ нь, $amount, $budget $date-нд эхлэхээс өмнөх тул аль ч төсөвт тооцогдохгүй.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveStartEarlier(String budget, String date) {
    return '$budget-г оронд нь $date-нд эхлүүлж, тэнд тооцох';
  }

  @override
  String accountMoveIncome(String amount, String budget, String from) {
    return 'Орлого болгон авсан $amount нь цаашид $from-д биш, $budget-д тооцогдоно.';
  }

  @override
  String accountMovePay(int count, String account, String budget, String from) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$account руу орохоор тохируулсан цалин түүнтэй хамт шилжинэ: цаашид $from-н биш, $budget-н орлого болно.',
    );
    return '$_temp0';
  }

  @override
  String accountMovePayNoneLeft(String from) {
    return '$from-д төсөв гаргах цалин үлдэхгүй.';
  }

  @override
  String accountMovePayFollowers(int count, String names, String budget) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$names тэр цалингийн өдөр төлөгдөхөөр тохируулагдсан бөгөөд тэр өдөр $budget-н болно.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveHadDown(String budget, String amount) {
    return '$budget-н «Төсөв эхлэхэд байсан мөнгө» $amount-аар буурна: $budget эхлэхэд энэ дансанд тэр мөнгө байсан.';
  }

  @override
  String accountMoveHadUp(String budget, String amount) {
    return '$budget-н «Төсөв эхлэхэд байсан мөнгө» $amount-аар нэмэгдэнэ: $budget эхлэхэд энэ дансанд тэр мөнгө байсан.';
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
          '$from-н данснаас үүн рүү хийсэн $count төлбөр, $amount, $from-д $category-д зарцуулалт болж, $budget-д орлого болно.',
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
          '$from-н данснаас үүн рүү хийсэн $count төлбөр, $amount, $from-н зарцуулалт болж, мөр бүр дээр ангилал сонгох хүртэл ангилалгүй байна; $budget-д орлого болно.',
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
          'Үүнээс $from-н данс руу хийсэн $count шилжүүлэг, $amount, $budget-н зарцуулалт болж, ангилал сонгох хүртэл ангилалгүй байна; $from-д орлого болно.',
    );
    return '$_temp0';
  }

  @override
  String accountMoveRecurringWith(
    String category,
    String budget,
    String account,
  ) {
    return '$category-н тогтмол төлбөрийг мөн $budget руу шилжүүлж, $account-аас төлсөөр байх';
  }

  @override
  String get rowsBulkActions => 'Бөөнөөр';

  @override
  String rowsBulkActionsCount(int count) {
    return 'Бөөнөөр ($count)';
  }

  @override
  String rowsBulkMarkCleared(int count) {
    return '$count гүйлгээг баталгаажсан болгох';
  }

  @override
  String rowsBulkMarkUncleared(int count) {
    return '$count гүйлгээг хүлээгдэж буй болгох';
  }

  @override
  String rowsBulkCategorize(int count) {
    return '$count гүйлгээг ангилах…';
  }

  @override
  String rowsBulkMoveTo(int count) {
    return '$count гүйлгээг өөр данс руу…';
  }

  @override
  String rowsBulkDelete(int count) {
    return '$count гүйлгээг устгах';
  }

  @override
  String ledgerBulkDeleted(int count) {
    return '$count гүйлгээ устгагдлаа';
  }

  @override
  String ledgerBulkCleared(int count) {
    return '$count гүйлгээг баталгаажсан болголоо';
  }

  @override
  String ledgerBulkUncleared(int count) {
    return '$count гүйлгээг хүлээгдэж буй болголоо';
  }

  @override
  String ledgerBulkFiled(int count, String category) {
    return '$count гүйлгээг $category гэж ангиллаа';
  }

  @override
  String ledgerBulkMoved(int count, String account) {
    return '$count гүйлгээ $account данс руу зөөгдлөө';
  }

  @override
  String ledgerBulkKeptReconciled(int count) {
    return '$count тулгасан гүйлгээ хэвээр үлдлээ';
  }

  @override
  String ledgerBulkKeptSplits(int count) {
    return '$count хуваасан гүйлгээ, шилжүүлэг хэвээр үлдлээ';
  }

  @override
  String ledgerBulkCouldntMove(int count) {
    return '$count гүйлгээг зөөж чадсангүй';
  }

  @override
  String ledgerBulkKeptOpening(int count) {
    return 'Эхний үлдэгдлээс хасагдсан $count гүйлгээ хэвээр: тус бүрийг нь тусад нь устгана уу';
  }

  @override
  String get rowsDeleteLocked => 'Устгах…';

  @override
  String ledgerDeleteLockedTitle(String name) {
    return '$name гүйлгээг устгах уу?';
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
          '$name нь $first-нд тулгасан хуулгад багтдаг. Устгахад $dates тулгалт буцаагдах тул эдгээр $count хуулгыг дахин тулгах шаардлагатай.',
    );
    return '$_temp0';
  }

  @override
  String ledgerDeleteLockedAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Устгаж, $count тулгалтыг буцаах',
    );
    return '$_temp0';
  }

  @override
  String get entryMoneyOut => 'Гарсан';

  @override
  String get entryMoneyIn => 'Орсон';

  @override
  String planRailSpendAtOnce(String amount) {
    return 'Зарцуулах −$amount, нэг дор';
  }

  @override
  String planRailFunds(String amount) {
    return 'Хойш тавьсан мөнгө −$amount, нэг дор';
  }

  @override
  String get planWorstAtOnce => 'Үлдсэнийг өнөөдөр зарцуулах';

  @override
  String planWorstAtOnceMonth(String names, String amount) {
    return '$names: өнөөдөр $amount, дараа нь сар бүрийн дүн бүхэлдээ тухайн сарын 1-нд.';
  }

  @override
  String planWorstAtOncePay(String names, String amount) {
    return '$names: өнөөдөр $amount, дараа нь цалингийн үе бүрийн дүн бүхэлдээ эхний өдөр нь.';
  }

  @override
  String forecastPutAside(String amount, String names) {
    return 'Энэ төсөөлөл дэх мөнгөний $amount нь дараа хэрэглэхээр хойш тавьсан мөнгө: $names.';
  }

  @override
  String forecastPutAsideMore(String amount, String names, String account) {
    return 'Дараа хэрэглэхээр хойш тавьсан $amount нь $account дансанд өнөөдөр байгаа мөнгөөс их байна: $names. Мөнгө нь өөр дансанд байгаа бол “Төлөх данс”-ыг солино уу.';
  }

  @override
  String forecastPutAsideNoAccount(String amount, String name) {
    return '$name ангилалд $amount хойш тавьсан байна. Энэ мөнгө аль дансанд байгааг харуулахын тулд тухайн ангиллын “Төлөх данс”-ыг сонгоно уу.';
  }

  @override
  String get planWorstFunds =>
      'Хойш тавьсан мөнгийг өнөөдөр зарцуулсан гэж тооцох';

  @override
  String planWorstFundsSay(String names, String amount) {
    return '$names: $amount.';
  }

  @override
  String planNamesMore(String names, int count) {
    return '$names болон өөр $count';
  }

  @override
  String planWorstShort(String amount, String date) {
    return 'Өнөөдөр бүгдийг нь зарцуулбал $date-нд $amount дутна.';
  }

  @override
  String get planBandName => 'Зарцуулах';

  @override
  String get planForecastWhatBandAtOnce =>
      'Сүүдэрлэсэн хэсэг нь төсвийн сар бүр зарцуулах мөнгө бөгөөд үлдсэн бүх нь нэг дор гарна.';

  @override
  String planBandCardTitle(String date) {
    return 'Зарцуулах, $date-с өмнө';
  }

  @override
  String get planWorstDone => 'Дуусгах';

  @override
  String planRunsOutIfSpent(String date) {
    return 'Одоо зарцуулбал мөнгө дуусах өдөр: $date';
  }

  @override
  String get planRunsOutTodayIfSpent => 'Одоо зарцуулбал мөнгө өнөөдөр дуусна';

  @override
  String planWorstShortFunds(String amount, String date) {
    return 'Хойш тавьсан мөнгийг өнөөдөр зарцуулбал $date-нд $amount дутна.';
  }

  @override
  String phoneMoveNeedsGets(String need, String amount) {
    return '$need хэрэгтэй, дарвал $amount шилжинэ';
  }

  @override
  String phoneMoveTapFrom(String amount) {
    return '$amount-г хаанаас авахыг дарна уу';
  }

  @override
  String phoneMoveTapTo(String amount) {
    return '$amount-г хаашаа шилжүүлэхийг дарна уу';
  }

  @override
  String goalLeftToSpend(String form, String amount, String name, String last) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': 'Энэ жилийн $name-д зарцуулах $amount үлдсэн',
      'years': '$last оны $name-д зарцуулах $amount үлдсэн',
      'other': '$last-ны $name-д зарцуулах $amount үлдсэн',
    });
    return '$_temp0';
  }

  @override
  String goalDoneSpending(String form, String name, String last) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': 'Энэ жилийн $name-ийн зарлага дууссан',
      'years': '$last оны $name-ийн зарлага дууссан',
      'other': '$last-ны $name-ийн зарлага дууссан',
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
          '$account дансны төсөөлөл энэ жилийн $name-д дахиад $amount зарцуулна гэж тооцсон хэвээр байна.',
      'years':
          '$account дансны төсөөлөл $last оны $name-д дахиад $amount зарцуулна гэж тооцсон хэвээр байна.',
      'other':
          '$account дансны төсөөлөл $last-ны $name-д дахиад $amount зарцуулна гэж тооцсон хэвээр байна.',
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
          '$account дансны төсөөлөл энэ жилийн $name-д дахиад $amount зарцуулна гэж тооцохоо больсон',
      'years':
          '$account дансны төсөөлөл $last оны $name-д дахиад $amount зарцуулна гэж тооцохоо больсон',
      'other':
          '$account дансны төсөөлөл $last-ны $name-д дахиад $amount зарцуулна гэж тооцохоо больсон',
    });
    return '$_temp0';
  }

  @override
  String goalMoveTitle(String form, String name, String last, String next) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year':
          'Энэ жилийн $name-ээс үлдсэнийг ирэх жилийн $name рүү шилжүүлэх үү?',
      'years':
          '$last оны $name-ээс үлдсэнийг $next оны $name рүү шилжүүлэх үү?',
      'other': '$last-ны $name-ээс үлдсэнийг $next-ны $name рүү шилжүүлэх үү?',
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
          'Энэ жилийн $name-ээс үлдсэн $amount ирэх жилийн $name-д тооцогдож, $ready / $whole бэлэн болно.',
      'years':
          '$last оны $name-ээс үлдсэн $amount $next оны $name-д тооцогдож, $ready / $whole бэлэн болно.',
      'other':
          '$last-ны $name-ээс үлдсэн $amount $next-ны $name-д тооцогдож, $ready / $whole бэлэн болно.',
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
      'year': 'Ирэх жилийн $name-д сард $was-ийн оронд $now хэрэгтэй болно.',
      'years': '$next оны $name-д сард $was-ийн оронд $now хэрэгтэй болно.',
      'other': '$next-ны $name-д сард $was-ийн оронд $now хэрэгтэй болно.',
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
      'year':
          'Ирэх жилийн $name-д цалин бүрт $was-ийн оронд $now хэрэгтэй болно.',
      'years':
          '$next оны $name-д цалин бүрт $was-ийн оронд $now хэрэгтэй болно.',
      'other':
          '$next-ны $name-д цалин бүрт $was-ийн оронд $now хэрэгтэй болно.',
    });
    return '$_temp0';
  }

  @override
  String goalMoveButton(String form, String amount, String name, String next) {
    String _temp0 = intl.Intl.selectLogic(form, {
      'year': '$amount-г ирэх жилийн $name рүү шилжүүлэх',
      'years': '$amount-г $next оны $name рүү шилжүүлэх',
      'other': '$amount-г $next-ны $name рүү шилжүүлэх',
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
      'year': '$amount-г ирэх жилийн $name рүү шилжүүллээ',
      'years': '$amount-г $next оны $name рүү шилжүүллээ',
      'other': '$amount-г $next-ны $name рүү шилжүүллээ',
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
          'Энэ жилийн $name $amount-ээр хэтэрсэн тул $amount ирэх жилийн $name-ээс гарлаа.',
      'years':
          '$last оны $name $amount-ээр хэтэрсэн тул $amount $next оны $name-ээс гарлаа.',
      'other':
          '$last-ны $name $amount-ээр хэтэрсэн тул $amount $next-ны $name-ээс гарлаа.',
    });
    return '$_temp0';
  }

  @override
  String goalWasMonth(String now, String was) {
    return 'Сард $now · өмнө нь $was';
  }

  @override
  String goalWasPay(String now, String was) {
    return 'Цалин бүрт $now · өмнө нь $was';
  }

  @override
  String get settingsProgramsTitle => 'Энэ компьютер дээрх программууд';

  @override
  String get settingsProgramsSwitch =>
      'Энэ компьютер дээрх программуудаас ирсэн өөрчлөлтийг авах';

  @override
  String get settingsProgramsNote =>
      'Таны сэргээх түлхүүртэй программ BetterBudget-аас ангилал нэмэх, төлбөр алгасах зэрэг өөрчлөлт хийхийг хүсэж болно. Өөрчлөлт бүрийг буцаах боломжтой бөгөөд энэ компьютерээс юу ч гарахгүй.';

  @override
  String programChangesIn(String program) {
    return '$program программаас ирсэн өөрчлөлт орлоо.';
  }

  @override
  String programChangesUndo(String program) {
    return '$program программаас ирсэн өөрчлөлт';
  }

  @override
  String programChangesFailed(String program) {
    return '$program программаас ирсэн өөрчлөлт ороогүй тул юу ч өөрчлөгдсөнгүй.';
  }

  @override
  String get programWrongKey =>
      'Программаас ирсэн өөрчлөлт энэ дэвтрийн түлхүүрээр нээгдсэнгүй тул юу ч өөрчлөгдсөнгүй.';

  @override
  String programNothingNew(String program) {
    return '$program программаас ирсэн өөрчлөлт төсөвт аль хэдийн байсан тул юу ч өөрчлөгдсөнгүй.';
  }

  @override
  String get programClosedHalfway =>
      'BetterBudget программаас ирсэн өөрчлөлтийг авч байх үедээ хаагдсан тул заримынх нь төсөвт орсон байж магадгүй. Дахин илгээхээсээ өмнө төсвөө шалгаарай.';

  @override
  String programPartlyIn(String program) {
    return '$program программаас ирсэн өөрчлөлт бүгд ороогүй бөгөөд заримыг нь буцааж чадсангүй. Орсон өөрчлөлтүүдийг Буцаах товчоор буцаана.';
  }

  @override
  String planRailGoals(String amount) {
    return 'Хуримтлалын зорилго −$amount';
  }

  @override
  String planGoalToSpend(String date) {
    return 'хуримтлалын зорилго, зарцуулж эхлэх өдөр: $date';
  }

  @override
  String get planGoalStill => 'хуримтлалын зорилго, зарцуулаагүй үлдсэн';

  @override
  String planGoalToSpendCard(String date) {
    return 'Хуримтлалын зорилго, зарцуулж эхлэх өдөр: $date';
  }

  @override
  String get planGoalStillCard => 'Хуримтлалын зорилго, зарцуулаагүй үлдсэн';

  @override
  String planReadyByNote(String name) {
    return '«$name» ангиллын мөнгийг зарцуулж эхлэх өдөр.';
  }

  @override
  String get planReadyByNoteNoName => 'Энэ мөнгийг зарцуулж эхлэх өдөр.';

  @override
  String planGoalPaidFromHint(
    String account,
    String amount,
    String date,
    String name,
  ) {
    return '$account дансны төсөөллөөс $amount хасагдана, огноо: $date; «$name» ангилалд бичсэн худалдан авалт бүрээр багасна.';
  }

  @override
  String planGoalPaidFromHintNoName(
    String account,
    String amount,
    String date,
  ) {
    return '$account дансны төсөөллөөс $amount хасагдана, огноо: $date; энэ ангилалд бичсэн худалдан авалт бүрээр багасна.';
  }

  @override
  String planGoalPaidFromHintNone(String account) {
    return 'Дүн, огноогоо оруулбал $account дансны төсөөллөөс тэр өдөр хасагдана.';
  }

  @override
  String planGoalPaidFromHintOwed(
    String account,
    String amount,
    String date,
    String name,
  ) {
    return '$account дансны төсөөлөлд $amount өр нэмэгдэнэ, огноо: $date; «$name» ангилалд бичсэн худалдан авалт бүрээр багасна.';
  }

  @override
  String planGoalPaidFromHintOwedNoName(
    String account,
    String amount,
    String date,
  ) {
    return '$account дансны төсөөлөлд $amount өр нэмэгдэнэ, огноо: $date; энэ ангилалд бичсэн худалдан авалт бүрээр багасна.';
  }

  @override
  String forecastRunsOutTag(String date) {
    return 'Дуусах: $date';
  }

  @override
  String get barsToday => 'Өнөөдрийн үлдэгдэл';

  @override
  String barsLeftOn(String date) {
    return '$date: үлдэх мөнгө';
  }

  @override
  String barsSpending(String names) {
    return 'Зарцуулалт: $names';
  }

  @override
  String barsLate(String name, String amount, String date) {
    return '$name, $amount, хүлээгдэж байсан огноо: $date. Орсныг нь баталгаажуулах хүртэл тооцохгүй.';
  }

  @override
  String get barsAddPay => 'Тогтмол орлогоо нэмэх';

  @override
  String get barsWarnHow =>
      'Энэ дүнгээс бага үлдэх багана шар өнгөтэй болж, зүүн самбар тэр өдрийг хэлнэ.';

  @override
  String barsWallet(String name) {
    return 'Бэлэн мөнгө: $name';
  }

  @override
  String barsCard(String name) {
    return 'Картаар зарцуулах: $name';
  }

  @override
  String barsNeedsPay(String name, String date) {
    return '$name ($date): тэр өдрийн орлого орсны дараа л төлөх боломжтой.';
  }

  @override
  String get budgetAvailable => 'Зарцуулах боломжтой';

  @override
  String get budgetSetAsideSoFar => 'Одоогоор хойш тавьсан';

  @override
  String get budgetSavedSoFar => 'Одоогоор хуримтлуулсан';

  @override
  String budgetOverspentBy(String amount) {
    return '$amount хэтэрсэн';
  }

  @override
  String budgetAssignMore(String amount) {
    return 'Төлөвлөгөөндөө хүрэхийн тулд нэмж $amount хуваарилна уу';
  }

  @override
  String budgetAssignButton(String amount) {
    return '$amount хуваарилах';
  }

  @override
  String budgetAssignOnly(String amount) {
    return 'Хуваарилах мөнгө ердөө $amount үлдсэн';
  }

  @override
  String get budgetAssignNone => 'Хуваарилах мөнгө үлдээгүй';

  @override
  String budgetAssignUpTo(String amount) {
    return 'Хэт хуваарилахгүйгээр үүнээс $amount хуваарилж болно';
  }

  @override
  String budgetAssignCovers(String amount) {
    return 'Үүнээс $amount нь хэтэрсэн зардлыг нөхнө. Өөр хуваарилах мөнгө үлдээгүй';
  }

  @override
  String budgetAssignAfterSpent(String amount) {
    return 'Аль хэдийн зарцуулсныг хасахад хуваарилах мөнгө ердөө $amount үлдсэн';
  }

  @override
  String get budgetAssignNoneAfterSpent =>
      'Аль хэдийн зарцуулсныг хасахад хуваарилах мөнгө үлдээгүй';

  @override
  String budgetCarriedIn(String amount, String date) {
    return '$date-наас өмнөх $amount үүнд орсон';
  }

  @override
  String budgetCarriedShort(String amount, String date) {
    return '$date-наас өмнө хэтрүүлсэн $amount хасагдсан';
  }

  @override
  String budgetStarted(String amount) {
    return 'эхэнд $amount';
  }

  @override
  String phoneAssignedOf(String amount, String asked) {
    return 'Хуваарилсан: $amount / $asked';
  }

  @override
  String phoneAssignedAmount(String amount) {
    return 'Хуваарилсан: $amount';
  }

  @override
  String phoneGoalBy(String date) {
    return '$date гэхэд';
  }

  @override
  String get barsTitle => 'Төсөөлсөн үлдэгдэл*';

  @override
  String get barsNote => '*Төсөвт тусгасан зарцуулалтаар тооцсон';

  @override
  String barsAheadMonths(int count) {
    return '$count сар';
  }

  @override
  String get barsAheadYear => '1 жил';

  @override
  String get barsAheadCustom => 'Өөр өдөр…';

  @override
  String barsAheadUntil(String date) {
    return '$date хүртэл';
  }

  @override
  String barsLeftOnAmount(String date, String amount) {
    return '$date: үлдэх мөнгө $amount';
  }

  @override
  String barsLowestIn(String month, String amount) {
    return '$month: хамгийн бага үлдэгдэл $amount';
  }

  @override
  String get barsBack => 'Гүйлгээ рүү буцах';

  @override
  String barsOwed(String name) {
    return '$name: төлөөгүй өр';
  }

  @override
  String barsPutAside(String names) {
    return 'Дараа хэрэглэхээр хойш тавьсан: $names';
  }

  @override
  String barsFromPutAside(String names) {
    return 'Хойш тавьсан мөнгөнөөс: $names';
  }
}
