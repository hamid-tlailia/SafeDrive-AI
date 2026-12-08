import 'package:intl/intl.dart' as intl;

const _arabicIndic = '٠١٢٣٤٥٦٧٨٩';

/// The approved design uses Western digits in Arabic UI (common in Qatar).
String westernDigits(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final i = _arabicIndic.indexOf(String.fromCharCode(r));
    b.write(i >= 0 ? '$i' : String.fromCharCode(r));
  }
  return b.toString();
}

/// Locale-aware date/time formatting with Western digits.
class Fmt {
  Fmt(this.locale);
  final String locale;

  String fullDate(DateTime d) => westernDigits(intl.DateFormat.yMMMMEEEEd(locale).format(d));
  String shortDate(DateTime d) => westernDigits(intl.DateFormat.MMMEd(locale).format(d));
  String time(DateTime d) => westernDigits(intl.DateFormat('hh:mm a', locale).format(d));
  String dateTime(DateTime d) => westernDigits(intl.DateFormat.yMMMd(locale).add_jm().format(d));
}
