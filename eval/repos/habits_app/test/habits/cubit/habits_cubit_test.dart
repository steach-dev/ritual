import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/cubit/habits_cubit.dart';
import 'package:habits_app/habits/cubit/habits_state.dart';
import 'package:habits_app/habits/data/habit_repository.dart';
import 'package:habits_app/habits/model/habit.dart';

import '../../support/pump_habits.dart';

class _FailingRepository implements HabitRepository {
  @override
  Future<List<Habit>> load() => Future.error(Exception('disk'));

  @override
  Future<void> save(List<Habit> habits) async {}
}

void main() {
  late InMemoryHabitRepository repository;
  late HabitsCubit cubit;
  setUp(() async {
    repository = InMemoryHabitRepository([const Habit(id: 'h1', name: 'Read')]);
    cubit = HabitsCubit(repository, clock: () => testToday);
    await cubit.load();
  });

  test('load', () {
    expect(cubit.state.status, HabitsStatus.ready);
  });

  test('a failing load', () async {
    final failing = HabitsCubit(_FailingRepository());
    await failing.load();
    expect(failing.state.status, HabitsStatus.failure);
  });

  test('add takes the next id and saves', () async {
    await cubit.add('  Run ');
    expect((await repository.load()).last.name, 'Run');
    expect(cubit.state.habits.last.id, 'h2');
  });

  test('toggleToday ticks today by the clock', () async {
    await cubit.toggleToday('h1');
    expect(cubit.state.habit('h1')!.isDoneOn(testToday), isTrue);
  });

  test('rename and remove', () async {
    await cubit.rename('h1', 'Read a book');
    expect(cubit.state.habit('h1')!.name, 'Read a book');
    await cubit.remove('h1');
    expect(cubit.state.habits, isEmpty);
  });
}
