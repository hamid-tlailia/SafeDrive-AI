/// Injectable time source so that time-dependent engines are testable.
typedef Clock = DateTime Function();

DateTime systemClock() => DateTime.now();
