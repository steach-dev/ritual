/// Capitalises each word of [text] and lowercases the rest, keeping spacing and punctuation.
String titleCase(String text) =>
    text.replaceAllMapped(RegExp(r"[A-Za-z0-9]+(?:'[A-Za-z]+)?"), (match) {
      final word = match.group(0)!.toLowerCase();
      return word[0].toUpperCase() + word.substring(1);
    });
