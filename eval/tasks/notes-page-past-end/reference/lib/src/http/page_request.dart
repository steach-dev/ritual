import 'dart:math';

import '../models/validation_exception.dart';

/// Which slice of a list a client asked for: `?limit=` (1-100, default 20) and `?offset=`.
class PageRequest {
  const PageRequest({this.limit = defaultLimit, this.offset = 0});

  /// Reads `limit` and `offset` from [query]. Throws [ValidationException] when out of range.
  factory PageRequest.fromQuery(Map<String, String> query) {
    final limit = _int(query, 'limit') ?? defaultLimit;
    final offset = _int(query, 'offset') ?? 0;
    final errors = {
      if (limit < 1 || limit > maxLimit) 'limit': 'must be 1 to $maxLimit',
      if (offset < 0) 'offset': 'must not be negative',
    };
    if (errors.isNotEmpty) throw ValidationException('Invalid page', errors);
    return PageRequest(limit: limit, offset: offset);
  }

  static const defaultLimit = 20;
  static const maxLimit = 100;

  final int limit;
  final int offset;

  /// The page as JSON: `items` (each through [toJson]), `total`, `limit`, `offset`.
  Map<String, Object?> pageOf<T>(
    List<T> items,
    Object? Function(T item) toJson,
  ) {
    final start = min(offset, items.length);
    final end = min(offset + limit, items.length);
    return {
      'items': [for (final item in items.sublist(start, end)) toJson(item)],
      'total': items.length,
      'limit': limit,
      'offset': offset,
    };
  }

  static int? _int(Map<String, String> query, String name) {
    final text = query[name];
    if (text == null) return null;
    return int.tryParse(text) ??
        (throw ValidationException('Invalid page', {name: 'must be a number'}));
  }
}
