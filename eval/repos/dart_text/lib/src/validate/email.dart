final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[A-Za-z]{2,}$');

/// A plausible e-mail address: one `@`, no spaces, a dot in the domain.
bool isEmail(String value) => _email.hasMatch(value.trim());
