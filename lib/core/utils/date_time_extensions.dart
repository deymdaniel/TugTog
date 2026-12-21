import 'package:intl/intl.dart';

extension DateTimeX on DateTime? {
  // 24 July 2016, 14:44
  String formattedDateTime(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat(
      'd MMMM yyyy, HH:mm',
      languageCode,
    ).format(this!.toLocal());
  }

  // 24 Jul 2016
  String formattedDate(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat('d MMM yyyy', languageCode).format(this!.toLocal());
  }

  // Jul 2016 (for "Member since" display)
  String formattedMonthYear(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat('MMM yyyy', languageCode).format(this!.toLocal());
  }

  // Friday, 24 July
  String formattedWeekdayDate(String languageCode) {
    if (this == null) return 'N/A';

    return DateFormat('EEEE, d MMMM', languageCode).format(this!.toLocal());
  }

  // 14:44
  String get formattedTime {
    if (this == null) return 'N/A';

    return DateFormat('HH:mm').format(this!.toLocal());
  }

  // Today · Yesterday · 24 Jul 2016
  String formattedDayOrDate(String languageCode) {
    if (this == null) return 'N/A';

    if (isToday) return 'Today';
    if (isYesterday) return 'Yesterday';

    return formattedDate(languageCode);
  }

  // 2016-07-24, for requests only
  String get formattedForBackend {
    if (this == null) return '';

    return DateFormat('yyyy-MM-dd').format(this!);
  }

  bool get isToday {
    if (this == null) return false;

    final DateTime local = this!.toLocal();
    final DateTime now = DateTime.now();

    return local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
  }

  bool get isYesterday {
    if (this == null) return false;

    final DateTime local = this!.toLocal();
    final DateTime yesterday = DateTime.now().subtract(
      const Duration(days: 1),
    );

    return local.year == yesterday.year &&
        local.month == yesterday.month &&
        local.day == yesterday.day;
  }
}
