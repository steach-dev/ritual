/// `1st`, `2nd`, `3rd`, `4th`, `21st`, `102nd`.
String ordinal(int number) {
  final suffix = switch (number.abs() % 10) {
    1 => 'st',
    2 => 'nd',
    3 => 'rd',
    _ => 'th',
  };
  return '$number$suffix';
}
