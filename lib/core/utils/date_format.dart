const _months = [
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
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "5:53 PM" style local time.
String formatTime(DateTime t) {
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final minute = t.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// "13 Oct 2025".
String formatDate(DateTime t) => '${t.day} ${_months[t.month - 1]} ${t.year}';

/// "Mon 9 Mar 2026 - 10:21 PM".
String formatDateTime(DateTime t) =>
    '${_weekdays[t.weekday - 1]} ${formatDate(t)} - ${formatTime(t)}';

/// "Today", "Yesterday", or the weekday name, relative to [today].
String dayLabel(DateTime day, DateTime today) {
  final diff = dateOnly(today).difference(dateOnly(day)).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ][day.weekday - 1];
}

/// "just now", "2m ago", "3h ago", "2d ago".
String formatAgo(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
