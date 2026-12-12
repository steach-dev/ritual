/// `1st`, `2nd`, `3rd`, `4th`, `11th`, `21st`, `102nd`, `113th`.
String ordinal(int number) {
  final lastTwo = number.abs() % 100;
  final suffix = lastTwo >= 11 && lastTwo <= 13
      ? 'th'
      : switch (number.abs() % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$number$suffix';
}
