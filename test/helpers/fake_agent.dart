import 'dart:io';

/// A stand-in agent CLI named [name] in [dir]: records its arguments (one per line) in
/// `args.txt` and its stdin in `stdin.txt`, then prints [stdout] to stdout, [stderr] to stderr,
/// and exits with [exitCode].
File fakeAgent(
  Directory dir, {
  String name = 'claude',
  String stdout = '',
  String stderr = '',
  int exitCode = 0,
}) {
  File('${dir.path}/stdout.txt').writeAsStringSync(stdout);
  File('${dir.path}/stderr.txt').writeAsStringSync(stderr);
  final script = File('${dir.path}/$name')
    ..writeAsStringSync('''
#!/bin/sh
printf '%s\\n' "\$@" > "${dir.path}/args.txt"
cat > "${dir.path}/stdin.txt"
cat "${dir.path}/stdout.txt"
cat "${dir.path}/stderr.txt" >&2
exit $exitCode
''');
  Process.runSync('chmod', ['+x', script.path]);
  return script;
}
