import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';

import '../../support/pump_habits.dart';

void main() {
  test('undo', () async {
    final cubit = await loadedCubit([const Habit(id: 'h1', name: 'Read')]);
    await cubit.remove('h1');
    await cubit.undoRemove();
    expect(cubit.state.habits, hasLength(1));
  });
}
