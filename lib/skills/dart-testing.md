---
name: dart-testing
applies_when: {flutter: false}
stages: [plan, implement, repair]
prevents: "Tests that rely on machine state, sleeps, or mocks of internals, and tests that cannot fail on a real regression"
max_tokens: 700
---
# Dart testing

- **Test behavior through the public API.** Assert observable return values, files, stdout/stderr,
  or HTTP responses rather than private helpers, so refactoring does not break tests.
- **Keep tests hermetic and fast.** Use a fresh temp directory per test (`Directory.systemTemp`),
  never touch `$HOME`, never call the live network, and never wait with `Future.delayed`.
- **Prefer fakes over mocks.** Write a tiny fake implementation of a repository, clock, or client
  instead of stubbing every internal method call.
- **Cover edge cases and error paths.** Empty inputs, malformed files, boundary values, and non-zero
  exit codes are where real bugs hide.
- **Match criterion ids.** If a task contract has acceptance criteria, start each test name with
  its id (`'A1: ...'`) so Ritual's criteria gate links the test automatically.
