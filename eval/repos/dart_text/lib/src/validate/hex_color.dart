final _hex = RegExp(r'^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$');

/// `#abc`, `#aabbcc` or `#aabbccdd`.
bool isHexColor(String value) => _hex.hasMatch(value);
