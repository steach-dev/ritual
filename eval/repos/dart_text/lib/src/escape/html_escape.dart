const _entities = {
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;',
};

/// Escapes the five HTML-special characters of [text].
String escapeHtml(String text) =>
    text.split('').map((char) => _entities[char] ?? char).join();
