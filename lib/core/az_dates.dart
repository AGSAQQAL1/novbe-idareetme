class AzDates {
  AzDates._();

  static const List<String> months = [
    'Yanvar',
    'Fevral',
    'Mart',
    'Aprel',
    'May',
    'İyun',
    'İyul',
    'Avqust',
    'Sentyabr',
    'Oktyabr',
    'Noyabr',
    'Dekabr',
  ];

  static const List<String> shortMonths = [
    'Yan',
    'Fev',
    'Mar',
    'Apr',
    'May',
    'İyn',
    'İyl',
    'Avq',
    'Sen',
    'Okt',
    'Noy',
    'Dek',
  ];

  static const List<String> weekdaysShort = [
    'B.e',
    'Ç.a',
    'Ç',
    'C.a',
    'C',
    'Ş',
    'B',
  ];

  static const List<String> weekdaysFull = [
    'Bazar ertəsi',
    'Çərşənbə axşamı',
    'Çərşənbə',
    'Cümə axşamı',
    'Cümə',
    'Şənbə',
    'Bazar',
  ];

  static String monthYear(int year, int month) {
    return '${months[(month - 1).clamp(0, 11)]} $year';
  }

  static String shortDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')} ${shortMonths[date.month - 1]}';
  }

  static String fullNumeric(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  static String dayMonth(int month, int day) {
    return '${months[(month - 1).clamp(0, 11)]} $day';
  }

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static bool isWeekend(int year, int month, int day) {
    final wd = DateTime(year, month, day).weekday;
    return wd == DateTime.saturday || wd == DateTime.sunday;
  }

  static String relativeTime(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inSeconds < 60) return 'İndi';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dəq əvvəl';
    if (diff.inHours < 24) return '${diff.inHours} saat əvvəl';
    if (diff.inDays == 1) return 'Dünən';
    if (diff.inDays < 7) return '${diff.inDays} gün əvvəl';
    return fullNumeric(dateTime);
  }
}
