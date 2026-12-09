/// `09 Dec 2026, 14:05:09` — no intl dependency needed for one format.
String formatOrderTime(DateTime t) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)} ${months[t.month - 1]} ${t.year}, '
      '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}
