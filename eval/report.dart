// Writes <dir>/report.md from <dir>/results.jsonl (eval/run.dart output).
// Run: dart run eval/report.dart eval/results/smoke
import 'dart:convert';
import 'dart:io';

import 'src/report.dart';
import 'src/score.dart';

void main(List<String> arguments) {
  final dir = arguments.isEmpty ? 'eval/results/latest' : arguments.first;
  final records = [
    for (final line in File('$dir/results.jsonl').readAsLinesSync())
      if (line.isNotEmpty)
        EvalRecord.fromJson(jsonDecode(line) as Map<String, Object?>),
  ];
  File('$dir/report.md').writeAsStringSync('${reportMarkdown(records)}\n');
  stdout.writeln('Wrote $dir/report.md (${records.length} runs).');
}
