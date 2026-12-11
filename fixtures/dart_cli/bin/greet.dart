import 'dart:io';

import 'package:args/args.dart';
import 'package:dart_cli/greeting.dart';

void main(List<String> args) {
  final parser = ArgParser()
    ..addFlag('shout', abbr: 's', help: 'Uppercase the greeting.')
    ..addFlag('help', abbr: 'h', negatable: false);
  final ArgResults opts;
  try {
    opts = parser.parse(args);
  } on FormatException catch (e) {
    stderr.writeln(
      '${e.message}\nUsage: greet [--shout] <name>\n${parser.usage}',
    );
    exitCode = 64;
    return;
  }
  if (opts.flag('help') || opts.rest.isEmpty) {
    print('Usage: greet [--shout] <name>\n${parser.usage}');
    exitCode = opts.flag('help') ? 0 : 64;
    return;
  }
  print(greeting(opts.rest.join(' '), shout: opts.flag('shout')));
}
