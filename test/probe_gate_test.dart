@Tags(['slow'])
library;

import 'dart:io';

import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/probe_gate.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _app = 'lib/app.dart';
const _todoResponse = """      return Response.ok(
        jsonEncode({'id': int.parse(id), 'title': 'Todo \$id', 'done': false}),""";

const _frogRoute = 'routes/todos/[id].dart';
const _frogLookup = '  final todoId = int.tryParse(id);';

const _getTodo = HttpProbe(
  method: HttpMethod.get,
  path: '/todos/1',
  status: 200,
  criterion: 'A1',
  jsonSubset: {'id': 1, 'done': false},
);

Future<GateResult> _probe(
  Directory root, {
  List<CommandProbe> probes = const [],
  List<HttpProbe> httpProbes = const [],
}) async {
  final results = await runGatesAt(root, [
    ProbesGate(detect(root), probes, httpProbes),
  ], baseline: AnalyzerBaseline.empty);
  return results.single;
}

/// Replaces the todo handler's response in the Shelf fixture with [replacement].
void _seedHandler(Directory root, String replacement) => writeFile(
  root,
  _app,
  readFile(root, _app).replaceFirst(_todoResponse, replacement),
);

const _page = HttpProbe(
  method: HttpMethod.get,
  path: '/',
  status: 200,
  criterion: 'A1',
  bodyContains: 'Hello from Jaspr',
);

void main() {
  group('Given a resolved, committed copy of the Jaspr fixture', () {
    final project = tempDirPerTest('ritual_probe_jaspr_');
    setUp(() async {
      copyFixture('jaspr_app', project());
      await resolveAndCommit(project());
    });

    group('When a probe asks for the server-rendered page', () {
      late GateResult result;
      setUp(() async => result = await _probe(project(), httpProbes: [_page]));

      test('Then G9 passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When the component is seeded to render the wrong text', () {
      late GateResult result;
      setUp(() async {
        const component = 'lib/greeting.dart';
        writeFile(
          project(),
          component,
          readFile(project(), component).replaceFirst('Hello', 'Goodbye'),
        );
        result = await _probe(project(), httpProbes: [_page]);
      });

      test('Then G9 fails on the missing text', () {
        expect(result.failures.single.code, 'body_missing');
      });
    });
  });

  group('Given a resolved, committed copy of the Shelf fixture', () {
    final project = tempDirPerTest('ritual_probe_shelf_');
    setUp(() async {
      copyFixture('shelf_server', project());
      await resolveAndCommit(project());
    });

    group('When a probe asks for a todo the handler serves', () {
      late GateResult result;
      setUp(
        () async => result = await _probe(project(), httpProbes: [_getTodo]),
      );

      test('Then G9 passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When a probe expects text the response body lacks', () {
      late GateResult result;
      setUp(
        () async => result = await _probe(
          project(),
          httpProbes: [
            const HttpProbe(
              method: HttpMethod.get,
              path: '/todos/1',
              status: 200,
              criterion: 'A1',
              bodyContains: 'Groceries',
            ),
          ],
        ),
      );

      test('Then G9 fails on the missing text', () {
        expect(result.failures.single.code, 'body_missing');
      });
    });

    group('When the handler is seeded to answer 404', () {
      late GateResult result;
      setUp(() async {
        _seedHandler(
          project(),
          '      return Response.notFound(\n        null,',
        );
        result = await _probe(project(), httpProbes: [_getTodo]);
      });

      test('Then G9 fails on the status', () {
        expect(
          result.detail,
          contains('- A1 (GET /todos/1): status 404, expected 200'),
        );
      });

      test('Then the server log is in the digest', () {
        expect(result.detail, contains('[404] /todos/1'));
      });
    });

    group('When the handler is seeded to throw', () {
      late GateResult result;
      setUp(() async {
        _seedHandler(
          project(),
          "      throw StateError('seeded');\n      return Response.ok(\n        '',",
        );
        result = await _probe(project(), httpProbes: [_getTodo]);
      });

      test('Then G9 reports the uncaught server error', () {
        expect(
          result.failures.map((failure) => failure.code),
          contains(ProbeIssue.serverError.code),
        );
      });

      test("Then the handler's exception is in the digest", () {
        expect(result.detail, contains('Bad state: seeded'));
      });
    });

    group('When a probe expects a different JSON body', () {
      late GateResult result;
      setUp(
        () async => result = await _probe(
          project(),
          httpProbes: const [
            HttpProbe(
              method: HttpMethod.get,
              path: '/todos/1',
              status: 200,
              jsonSubset: {'done': true},
            ),
          ],
        ),
      );

      test('Then G9 fails on the JSON', () {
        expect(result.failures.single.code, ProbeIssue.jsonMismatch.code);
      });
    });
  });

  group('Given a resolved, committed copy of the Dart Frog fixture', () {
    final project = tempDirPerTest('ritual_probe_frog_');
    setUp(() async {
      copyFixture('dart_frog_server', project());
      await resolveAndCommit(project());
    });

    void seedRoute(String statement) => writeFile(
      project(),
      _frogRoute,
      readFile(project(), _frogRoute).replaceFirst(
        _frogLookup,
        '  if (id.isNotEmpty) $statement\n$_frogLookup',
      ),
    );

    group('When a probe asks for a todo the route serves', () {
      late GateResult result;
      setUp(
        () async => result = await _probe(project(), httpProbes: [_getTodo]),
      );

      test('Then G9 passes after dart_frog build', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When the route is seeded to answer 404', () {
      late GateResult result;
      setUp(() async {
        seedRoute('return Response(statusCode: HttpStatus.notFound);');
        result = await _probe(project(), httpProbes: [_getTodo]);
      });

      test('Then G9 fails on the status', () {
        expect(
          result.detail,
          contains('- A1 (GET /todos/1): status 404, expected 200'),
        );
      });
    });

    group('When the route is seeded to throw', () {
      late GateResult result;
      setUp(() async {
        seedRoute("throw StateError('seeded');");
        result = await _probe(project(), httpProbes: [_getTodo]);
      });

      test('Then G9 reports the uncaught server error', () {
        expect(
          result.failures.map((failure) => failure.code),
          contains(ProbeIssue.serverError.code),
        );
      });

      test("Then the route's exception is in the digest", () {
        expect(result.detail, contains('Bad state: seeded'));
      });
    });
  });

  group('Given a resolved, committed copy of the CLI fixture', () {
    final project = tempDirPerTest('ritual_probe_cli_');
    setUp(() async {
      copyFixture('dart_cli', project());
      await resolveAndCommit(project());
    });

    group('When a probe expects success from the CLI run without a name', () {
      late GateResult result;
      setUp(
        () async => result = await _probe(
          project(),
          probes: const [
            CommandProbe(run: 'dart run bin/greet.dart', exitCode: 0),
          ],
        ),
      );

      test('Then G9 fails on the exit code', () {
        expect(
          result.detail,
          contains('- dart run bin/greet.dart: exit 64, expected 0'),
        );
      });
    });

    group('When a probe greets a name', () {
      late GateResult result;
      setUp(
        () async => result = await _probe(
          project(),
          probes: const [
            CommandProbe(
              run: 'dart run bin/greet.dart Ada',
              criterion: 'A1',
              exitCode: 0,
              stdoutContains: 'Hello, Ada!',
            ),
          ],
        ),
      );

      test('Then G9 passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });
  });
}
