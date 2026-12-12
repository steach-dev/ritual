import 'package:freezed_annotation/freezed_annotation.dart';

part 'shopping_item.freezed.dart';

/// One line of the shopping list.
@freezed
abstract class ShoppingItem with _$ShoppingItem {
  const factory ShoppingItem({
    required String name,
    required double quantity,
    @Default('') String unit,
    @Default(false) bool checked,
  }) = _ShoppingItem;
}
