import 'package:flutter_test/flutter_test.dart';
import 'package:multivault/features/auth/domain/login_throttle.dart';

class _MemoryStore implements ThrottleStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
  @override
  Future<void> clear() async => value = null;
}

void main() {
  late _MemoryStore store;
  late DateTime now;
  LoginThrottle throttle() => LoginThrottle(store, clock: () => now);

  setUp(() {
    store = _MemoryStore();
    now = DateTime(2026, 12, 10, 12);
  });

  test('first four failures do not lock', () async {
    for (var i = 1; i <= 4; i++) {
      final state = await throttle().recordFailure();
      expect(state.failures, i);
      expect(throttle().remaining(state), Duration.zero);
    }
  });

  test('fifth failure locks for 30 s, then the lock doubles', () async {
    ThrottleState state = const ThrottleState(failures: 0);
    for (var i = 0; i < 5; i++) {
      state = await throttle().recordFailure();
    }
    expect(throttle().remaining(state), const Duration(seconds: 30));
    state = await throttle().recordFailure();
    expect(throttle().remaining(state), const Duration(minutes: 1));
    state = await throttle().recordFailure();
    expect(throttle().remaining(state), const Duration(minutes: 2));
  });

  test('lockout is capped at one hour', () {
    expect(LoginThrottle.lockoutFor(40), LoginThrottle.maxLockout);
  });

  test('a new instance (app restart) keeps the count and the lock', () async {
    for (var i = 0; i < 5; i++) {
      await throttle().recordFailure();
    }
    now = now.add(const Duration(seconds: 10));
    final restarted = throttle();
    final state = await restarted.load();
    expect(state.failures, 5);
    expect(restarted.remaining(state), const Duration(seconds: 20));
  });

  test('the lock ends when its time has passed', () async {
    for (var i = 0; i < 5; i++) {
      await throttle().recordFailure();
    }
    now = now.add(const Duration(seconds: 31));
    final state = await throttle().load();
    expect(throttle().remaining(state), Duration.zero);
  });

  test('moving the clock back does not shorten the lock', () async {
    for (var i = 0; i < 5; i++) {
      await throttle().recordFailure();
    }
    now = now.subtract(const Duration(days: 1));
    final state = await throttle().load();
    expect(throttle().remaining(state), const Duration(seconds: 30));
  });

  test('a corrupted record locks instead of unlocking', () async {
    store.value = 'not json';
    final state = await throttle().load();
    expect(throttle().remaining(state), greaterThan(Duration.zero));
  });

  test('reset clears everything', () async {
    for (var i = 0; i < 6; i++) {
      await throttle().recordFailure();
    }
    await throttle().reset();
    final state = await throttle().load();
    expect(state.failures, 0);
    expect(throttle().remaining(state), Duration.zero);
  });
}
