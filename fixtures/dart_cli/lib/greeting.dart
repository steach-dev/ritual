String greeting(String name, {bool shout = false}) {
  final text = 'Hello, $name!';
  return shout ? text.toUpperCase() : text;
}
