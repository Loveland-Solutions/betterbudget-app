/// How a date is written in numbers, shown and typed (#107). Only the
/// writing: a date is stored as it always was, whatever the style.
enum DateStyle {
  /// `2026.12.25`, and `12.25` where the year is plain.
  yearFirst('.'),

  /// `12/25/2026`, and `12/25`: the United States.
  monthFirst('/'),

  /// `25/12/2026`, and `25/12`: most of the rest of the world.
  dayFirst('/');

  const DateStyle(this.mark);

  /// What stands between the numbers.
  final String mark;

  String monthDay(int month, int day) => this == dayFirst
      ? '${_two(day)}$mark${_two(month)}'
      : '${_two(month)}$mark${_two(day)}';

  String short(DateTime d) => monthDay(d.month, d.day);

  String full(DateTime d) => this == yearFirst
      ? '${d.year}$mark${short(d)}'
      : '${short(d)}$mark${d.year}';

  /// The numbers of a typed date in this style's order, any of `.`, `-` and
  /// `/` between them; the year null when it wasn't typed. A year of four
  /// digits in front is a year in every style (`2026-12-25`). Null when the
  /// shape isn't a date's; whether the day exists is [read]'s to say.
  ({int? year, int month, int day})? _numbers(String typed) {
    final pieces = datePieces(typed);
    final n = [for (final p in pieces) int.tryParse(p)];
    if (n.contains(null)) return null;
    if (n.length == 2) {
      return this == dayFirst
          ? (year: null, month: n[1]!, day: n[0]!)
          : (year: null, month: n[0]!, day: n[1]!);
    }
    if (n.length != 3) return null;
    // 26 is 2026; one or three digits is a year half typed.
    int? yearOf(int i) => switch (pieces[i].length) {
      4 => n[i]!,
      2 => 2000 + n[i]!,
      _ => null,
    };
    if (this == yearFirst || pieces[0].length == 4) {
      // 12/05/26 is written the American way or the British, never year
      // first: asked again, not guessed.
      if (pieces[0].length != 4 && typed.contains('/')) return null;
      final year = yearOf(0);
      return year == null ? null : (year: year, month: n[1]!, day: n[2]!);
    }
    final year = yearOf(2);
    if (year == null) return null;
    return this == dayFirst
        ? (year: year, month: n[1]!, day: n[0]!)
        : (year: year, month: n[0]!, day: n[1]!);
  }

  /// The day [typed] says, in [thisYear] when it has no year. Null when it
  /// isn't a real date.
  DateTime? read(String typed, int thisYear) {
    final n = _numbers(typed);
    if (n == null) return null;
    final d = DateTime(n.year ?? thisYear, n.month, n.day);
    return d.month == n.month && d.day == n.day ? d : null;
  }

  /// [text], a date or a list of them typed in this style, as [to] writes
  /// it, so it still says the same days. What isn't a date stays as typed.
  String rewrite(String text, DateStyle to) =>
      text.replaceAllMapped(RegExp(r'\d+(?:[.\-/]\d+){1,2}'), (m) {
        final n = _numbers(m[0]!);
        // A leap year, so 02.29 with no year is a day.
        final d = read(m[0]!, 2024);
        if (n == null || d == null) return m[0]!;
        return n.year == null ? to.short(d) : to.full(d);
      });
}

String _two(int v) => v.toString().padLeft(2, '0');

/// The numbers of a typed date, as they stand: `12/25` has two.
List<String> datePieces(String typed) => [
  for (final p in typed.trim().split(RegExp(r'[.\-/]')))
    if (p.isNotEmpty) p,
];

/// How people write dates in [region], a two-letter country code (CLDR's
/// short date in the country's main language). [DateStyle.yearFirst], as the
/// app always wrote them, where the region isn't known.
DateStyle dateStyleOf(String? region) => switch (region?.toUpperCase()) {
  null || '' => DateStyle.yearFirst,
  // The United States and the places that write dates its way.
  'US' ||
  'AS' ||
  'GU' ||
  'MP' ||
  'PR' ||
  'VI' ||
  'UM' ||
  'FM' ||
  'MH' ||
  'PW' ||
  'PH' => DateStyle.monthFirst,
  'MN' ||
  'CN' ||
  'JP' ||
  'KR' ||
  'KP' ||
  'TW' ||
  'BT' ||
  'CA' ||
  'HU' ||
  'IR' ||
  'LK' ||
  'LT' ||
  'SE' ||
  'ZA' => DateStyle.yearFirst,
  _ => DateStyle.dayFirst,
};

/// The country in a system's locale name: `US` of `en_US.UTF-8`, `MN` of
/// `mn-Cyrl-MN`. A Mac set to one country's language and another's region
/// says the region apart (`en_US@rg=mnzzzz`), and the region is what dates
/// follow. Null when there's none (`C`, `en`).
String? regionOf(String locale) {
  final apart = RegExp(r'[@;]rg=([A-Za-z]{2})').firstMatch(locale);
  if (apart != null) return apart[1]!.toUpperCase();
  final name = locale.split(RegExp(r'[.@]')).first;
  for (final part in name.split(RegExp(r'[-_]')).skip(1)) {
    if (RegExp(r'^[A-Za-z]{2}$').hasMatch(part)) return part.toUpperCase();
  }
  return null;
}
