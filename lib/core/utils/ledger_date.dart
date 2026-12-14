String formatDay(DateTime value) => '${value.month} 月 ${value.day} 日';

String formatWeekday(DateTime value) {
  const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  return '周${weekdays[value.weekday - 1]}';
}
