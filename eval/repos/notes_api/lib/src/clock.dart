/// The current time, injected so routes and tests agree on "now".
class Clock {
  const Clock(this.now);

  final DateTime Function() now;
}
