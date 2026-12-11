import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'counter/counter_cubit.dart';
import 'counter/counter_page.dart';

void main() => runApp(
  MaterialApp(
    home: BlocProvider(
      create: (_) => CounterCubit(),
      child: const CounterPage(),
    ),
  ),
);
