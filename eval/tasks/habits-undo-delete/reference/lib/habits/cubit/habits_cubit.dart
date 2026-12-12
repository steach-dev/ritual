import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/date/day.dart';
import '../../core/theme/habit_color.dart';
import '../data/habit_repository.dart';
import '../model/habit.dart';
import 'habits_state.dart';

/// Owns the habit list: loads it, changes it and saves every change.
class HabitsCubit extends Cubit<HabitsState> {
  HabitsCubit(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const HabitsState());

  final HabitRepository _repository;
  final DateTime Function() _clock;
  ({int index, Habit habit})? _lastRemoved;

  /// Today's date by this cubit's clock.
  DateTime get today => dayOf(_clock());

  Future<void> load() async {
    try {
      final habits = await _repository.load();
      emit(HabitsState(status: HabitsStatus.ready, habits: habits));
    } on Exception {
      emit(state.copyWith(status: HabitsStatus.failure));
    }
  }

  Future<void> add(
    String name, {
    HabitColor color = HabitColor.teal,
    int weeklyTarget = 7,
  }) {
    final next = state.habits.fold(0, (highest, habit) {
      return max(highest, int.tryParse(habit.id.substring(1)) ?? 0);
    });
    return _replaceAll([
      ...state.habits,
      Habit(
        id: 'h${next + 1}',
        name: name.trim(),
        color: color,
        weeklyTarget: weeklyTarget,
      ),
    ]);
  }

  Future<void> toggle(String id, DateTime day) =>
      _update(id, (habit) => habit.toggled(day));

  Future<void> toggleToday(String id) => toggle(id, today);

  Future<void> rename(String id, String name) =>
      _update(id, (habit) => habit.copyWith(name: name.trim()));

  Future<void> remove(String id) async {
    final index = state.habits.indexWhere((habit) => habit.id == id);
    if (index < 0) return;
    _lastRemoved = (index: index, habit: state.habits[index]);
    await _replaceAll([...state.habits]..removeAt(index));
  }

  /// Puts the most recently removed habit back where it was.
  Future<void> undoRemove() async {
    final last = _lastRemoved;
    if (last == null) return;
    _lastRemoved = null;
    final habits = [...state.habits];
    await _replaceAll(
      habits..insert(min(last.index, habits.length), last.habit),
    );
  }

  Future<void> _update(String id, Habit Function(Habit habit) change) =>
      _replaceAll([
        for (final habit in state.habits)
          habit.id == id ? change(habit) : habit,
      ]);

  Future<void> _replaceAll(List<Habit> habits) async {
    emit(state.copyWith(habits: habits));
    await _repository.save(habits);
  }
}
