import 'dart:io';

import 'package:flutter/material.dart';

import '../data/system_region.dart';
import '../domain/date_style.dart';

export '../domain/date_style.dart' show DateStyle;

/// How dates are written right now, everywhere in the app: [shortDate] and
/// [fullDate] write it, `parseEntryDate` reads it. Set by [DateFormatScope]
/// from Settings and the computer's region; as the app always wrote them
/// where nothing sets it (tests).
final dateStyle = ValueNotifier(DateStyle.yearFirst);

/// `09.16` or `09/16`, for places where the year is obvious (header notes,
/// chart).
String shortDate(DateTime d) => dateStyle.value.short(d);

/// `2026.09.16` or `09/16/2026`, used on every transaction.
String fullDate(DateTime d) => dateStyle.value.full(d);

/// `2026.09.16` whatever the style: in a file's name, where a / can't be
/// and the files sort by day, and in a file kept for years.
String fileDate(DateTime d) => DateStyle.yearFirst.full(d);

/// The gray example in a field for several days a year.
String get datesExample => [
  for (final month in [4, 6, 9, 1]) dateStyle.value.monthDay(month, 15),
].join(', ');

/// The day Settings shows each style with: its 25 can only be the day.
DateTime dateFormatExample(DateTime today) => DateTime(today.year, 12, 25);

/// A field a date, or several, is typed in. When the way dates are written
/// changes, what's in it is written the new way: 03/04 must not turn from
/// March into April in a form left open.
class DateText extends TextEditingController {
  DateText({super.text}) {
    dateStyle.addListener(_rewrite);
  }

  DateStyle _style = dateStyle.value;

  /// The text with its dates year first, whatever the style: what to compare
  /// to tell whether the person changed it, as a new style alone doesn't.
  String get plain => _style.rewrite(text, DateStyle.yearFirst);

  void _rewrite() {
    final now = _style.rewrite(text, dateStyle.value);
    _style = dateStyle.value;
    if (now != text) text = now;
  }

  @override
  void dispose() {
    dateStyle.removeListener(_rewrite);
    super.dispose();
  }
}

/// The phone's calendar, with the date typed into it (its pencil) written and
/// read as dates are here. On its own it goes by the app's language, and
/// 03/04 typed for April 3 would be March 4.
class StyledCalendar extends GregorianCalendarDelegate {
  const StyledCalendar();

  @override
  String formatCompactDate(DateTime date, MaterialLocalizations _) =>
      fullDate(date);

  @override
  DateTime? parseCompactDate(String? inputString, MaterialLocalizations _) =>
      dateStyle.value.read(inputString ?? '', DateTime.now().year);

  @override
  String dateHelpText(MaterialLocalizations _) =>
      fullDate(dateFormatExample(DateTime.now()));
}

/// Settings → Date format, kept on this computer like the language: null
/// follows the computer's region.
class DateFormatController extends ChangeNotifier {
  DateFormatController({
    DateStyle? initial,
    this.file,
    this.region = systemRegion,
  }) : _value = initial;

  /// Where the choice is kept; null keeps it for this session only (tests).
  final File? file;

  /// The country the computer is set to.
  final String? Function() region;
  DateStyle? _value;
  DateStyle? get value => _value;

  /// The style dates are written in now.
  DateStyle get style => _value ?? dateStyleOf(region());

  static Future<DateFormatController> load(File file) async {
    DateStyle? initial;
    try {
      initial = DateStyle.values
          .asNameMap()[(await file.readAsString()).trim()];
    } on FileSystemException {
      // Never chosen: follow the region.
    }
    return DateFormatController(initial: initial, file: file);
  }

  Future<void> _writing = Future.value();

  Future<void> set(DateStyle? s) {
    if (s == _value) return _writing;
    _value = s;
    notifyListeners();
    // One write at a time, so quick clicks can't finish out of order.
    return _writing = _writing.then((_) async {
      try {
        await file?.writeAsString(s?.name ?? 'system');
      } on FileSystemException {
        // Still applied for this session; it just won't be remembered.
      }
    });
  }
}

/// Puts the chosen style in [dateStyle] and redraws everything when the
/// choice, or the computer's region under it, changes.
class DateFormatScope extends StatefulWidget {
  const DateFormatScope({
    super.key,
    required this.controller,
    required this.child,
  });
  final DateFormatController controller;
  final Widget child;

  static DateFormatController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_DateFormatInherited>()
      ?.controller;

  @override
  State<DateFormatScope> createState() => _DateFormatScopeState();
}

class _DateFormatScopeState extends State<DateFormatScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_apply);
    dateStyle.value = widget.controller.style;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_apply);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => _apply();

  /// Back from the computer's own settings, where the region may have been
  /// changed with the language left as it was.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _apply();
  }

  void _apply() {
    if (!mounted) return;
    setState(() {});
    final style = widget.controller.style;
    if (style == dateStyle.value) return;
    dateStyle.value = style;
    // Dates are written by plain functions, not through an inherited widget,
    // so nothing below knows they changed: rebuild all of it, keeping state.
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) => _DateFormatInherited(
    controller: widget.controller,
    value: widget.controller.value,
    child: widget.child,
  );
}

class _DateFormatInherited extends InheritedWidget {
  const _DateFormatInherited({
    required this.controller,
    required this.value,
    required super.child,
  });
  final DateFormatController controller;
  final DateStyle? value;

  @override
  bool updateShouldNotify(_DateFormatInherited old) => old.value != value;
}
