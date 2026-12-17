# recipes_app

Browse recipes, mark favourites, scale nothing yet, and collect ingredients into a shopping list.

- State: Riverpod 3 (`Notifier` / `FutureProvider`), providers under `application/`.
- Models: freezed, under `domain/`. After changing a model run
  `dart run build_runner build --delete-conflicting-outputs`; never edit `*.freezed.dart` by hand.
- Navigation: go_router (`lib/app.dart`).
- Shared formatting and widgets: `lib/core`.

Screens must lay out on a 320 px wide phone.
