import 'dart:convert';
import 'dart:math' as math;

/// Persists failed master-password attempts so that a lockout survives an
/// app restart, and lengthens the lockout after every further failure.
///
/// The first [freeAttempts] failures are free. Failure number
/// `freeAttempts + n` (n >= 0) locks the vault for `baseLockout * 2^n`,
/// capped at [maxLockout]: 30 s, 1 min, 2 min, 4 min ... 1 h.
class LoginThrottle {
  LoginThrottle(this._store, {DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  static const int freeAttempts = 5;
  static const Duration baseLockout = Duration(seconds: 30);
  static const Duration maxLockout = Duration(hours: 1);

  final ThrottleStore _store;
  final DateTime Function() _clock;

  static Duration lockoutFor(int failures) {
    if (failures < freeAttempts) return Duration.zero;
    final exponent = math.min(failures - freeAttempts, 20);
    final seconds = baseLockout.inSeconds * math.pow(2, exponent).toInt();
    return Duration(seconds: math.min(seconds, maxLockout.inSeconds));
  }

  Future<ThrottleState> load() async {
    final raw = await _store.read();
    if (raw == null) return const ThrottleState(failures: 0);
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final failures = (data['f'] as num).toInt();
      final last = data['t'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch((data['t'] as num).toInt());
      return ThrottleState(failures: failures, lastFailure: last);
    } catch (_) {
      // A record we cannot read must not unlock anything: treat it as a
      // fresh lockout rather than as zero failures.
      return ThrottleState(failures: freeAttempts, lastFailure: _clock());
    }
  }

  Future<ThrottleState> recordFailure() async {
    final current = await load();
    final next = ThrottleState(
      failures: current.failures + 1,
      lastFailure: _clock(),
    );
    await _store.write(jsonEncode({
      'f': next.failures,
      't': next.lastFailure!.millisecondsSinceEpoch,
    }));
    return next;
  }

  Future<void> reset() => _store.clear();

  /// Time left before the next attempt is allowed. Moving the device clock
  /// backwards does not shorten it: a last failure "in the future" counts
  /// as having just happened.
  Duration remaining(ThrottleState state) {
    final lockout = lockoutFor(state.failures);
    final last = state.lastFailure;
    if (lockout == Duration.zero || last == null) return Duration.zero;
    final now = _clock();
    if (now.isBefore(last)) return lockout;
    final left = last.add(lockout).difference(now);
    return left.isNegative ? Duration.zero : left;
  }
}

class ThrottleState {
  const ThrottleState({required this.failures, this.lastFailure});

  final int failures;
  final DateTime? lastFailure;

  /// Free attempts left before the first lockout.
  int get attemptsBeforeLockout =>
      math.max(0, LoginThrottle.freeAttempts - failures);
}

abstract class ThrottleStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}
