import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AutofillSettingsService {
  static const _channel = MethodChannel('com.multivault/autofill');

  Future<bool> openAutofillSettings() async {
    return await _channel.invokeMethod<bool>('openAutofillSettings') ?? false;
  }
}

enum AutofillMode { fill, generate, save }

class AutofillRequest {
  AutofillRequest({
    required this.mode,
    required this.origin,
    required this.label,
    required this.username,
    required this.maxPasswordLength,
  });

  final AutofillMode mode;
  final Uri origin;
  final String label;
  final String username;
  final int maxPasswordLength;

  int get generatedPasswordLength =>
      maxPasswordLength > 0 && maxPasswordLength < 24 ? maxPasswordLength : 24;

  bool matchesWebsite(String? website) {
    if (website == null || website.trim().isEmpty) return false;
    final value = website.trim();
    if (origin.scheme == 'androidapp') return value == origin.toString();

    final candidate = Uri.tryParse(
      value.contains('://') ? value : 'https://$value',
    );
    return candidate != null &&
        candidate.scheme == 'https' &&
        candidate.hasAuthority &&
        candidate.userInfo.isEmpty &&
        (!candidate.hasPort || candidate.port == 443) &&
        _host(candidate.host) == _host(origin.host);
  }

  String _host(String value) =>
      (value.endsWith('.') ? value.substring(0, value.length - 1) : value)
          .toLowerCase();
}

final autofillRequestProvider = Provider<AutofillRequest?>((ref) => null);

class AutofillSessionService {
  static const _channel = MethodChannel('com.multivault/autofill_session');

  Future<AutofillRequest> request() async {
    final values = await _channel.invokeMapMethod<String, Object?>('request');
    if (values == null) throw StateError('No Autofill request');
    final origin = Uri.parse(values['origin'] as String);
    if (!origin.hasAuthority ||
        origin.host.isEmpty ||
        !const ['https', 'androidapp'].contains(origin.scheme)) {
      throw const FormatException('Unknown Autofill origin');
    }
    return AutofillRequest(
      mode: AutofillMode.values.byName(values['mode'] as String),
      origin: origin,
      label: values['label'] as String,
      username: (values['username'] as String?) ?? '',
      maxPasswordLength: values['maxPasswordLength'] as int,
    );
  }

  Future<String?> passwordToSave() =>
      _channel.invokeMethod<String>('passwordToSave');

  Future<void> fill(String username, String password) => _channel
      .invokeMethod<void>('fill', {'username': username, 'password': password});

  Future<void> saved() => _channel.invokeMethod<void>('saved');

  Future<void> cancel() => _channel.invokeMethod<void>('cancel');
}
