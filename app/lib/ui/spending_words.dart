import '../domain/ledger.dart' show dateOnly;
import '../domain/spending.dart';
import 'language.dart';
import 'theme.dart' show fullDate;

// The Spending page's spans and their names (#704), shared by the
// computer's page (`spending.dart`) and the phone's (`phone_spending.dart`)
// so both say the same.

/// How long a span the Spending page shows.
enum SpendingSpanKind { month, quarter, year, custom }

/// The span [kind] around [anchor]: the calendar month, the three months
/// ending with its month, or its calendar year; Custom… is [from]–[to],
/// first before last whichever was typed first.
({DateTime start, DateTime end}) spendingSpan(
  SpendingSpanKind kind,
  DateTime anchor, {
  DateTime? from,
  DateTime? to,
}) {
  final y = anchor.year, m = anchor.month;
  switch (kind) {
    case SpendingSpanKind.month:
      return (start: DateTime(y, m, 1), end: DateTime(y, m + 1, 0));
    case SpendingSpanKind.quarter:
      return (start: DateTime(y, m - 2, 1), end: DateTime(y, m + 1, 0));
    case SpendingSpanKind.year:
      return (start: DateTime(y, 1, 1), end: DateTime(y, 12, 31));
    case SpendingSpanKind.custom:
      final a = dateOnly(from ?? DateTime(y, m, 1));
      final b = dateOnly(to ?? DateTime(y, m + 1, 0));
      return a.isAfter(b) ? (start: b, end: a) : (start: a, end: b);
  }
}

/// The span's name as the page says it: "November 2026", "September –
/// November 2026", "2026", or Custom…'s two dates.
String spendingSpanWords(
  Words t,
  SpendingSpanKind kind,
  ({DateTime start, DateTime end}) s,
) {
  switch (kind) {
    case SpendingSpanKind.month:
      return t.planMonthYear(monthName(t, s.start.month), '${s.start.year}');
    case SpendingSpanKind.quarter:
      final from = monthName(t, s.start.month), to = monthName(t, s.end.month);
      return s.start.year == s.end.year
          ? t.spendingMonthsSpan(from, to, '${s.end.year}')
          : t.spendingMonthsSpanYears(
              from,
              '${s.start.year}',
              to,
              '${s.end.year}',
            );
    case SpendingSpanKind.year:
      return '${s.start.year}';
    case SpendingSpanKind.custom:
      return t.spendingDatesSpan(fullDate(s.start), fullDate(s.end));
  }
}

/// The name under one stretch of a category's span: "1–7" for a week, the
/// month's short name for a month.
String spendingPartName(Words t, SpendingPart p) =>
    spendingCutName(t, p.start, p.end, p.byMonth);

/// [spendingPartName] for any stretch: "1–7" for a week, the month's short
/// name for a month.
String spendingCutName(Words t, DateTime start, DateTime end, bool byMonth) {
  if (byMonth) return t.monthShortNames.split('|')[start.month - 1];
  return start == end ? '${start.day}' : '${start.day}–${end.day}';
}
