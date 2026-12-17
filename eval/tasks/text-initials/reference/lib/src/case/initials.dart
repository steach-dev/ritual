import '../tokenize/words.dart';

/// The uppercase first letters of the words of [name], at most [max] of them.
String initials(String name, {int max = 3}) =>
    words(name).take(max).map((word) => word[0].toUpperCase()).join();
