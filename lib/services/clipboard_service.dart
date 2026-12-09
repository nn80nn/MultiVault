import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Copies vault data and clears it after the configured delay when readable.
class ClipboardService {
  static const _androidClipboard = MethodChannel('com.multivault/clipboard');

  Timer? _clearTimer;
  String? _copiedText;
  int _copyVersion = 0;
  int clearAfterSeconds;

  ClipboardService({this.clearAfterSeconds = 30});

  Future<void> copyAndScheduleClear(String text) async {
    final version = ++_copyVersion;
    _clearTimer?.cancel();
    _copiedText = null;
    if (Platform.isAndroid) {
      await _androidClipboard.invokeMethod<void>('copySensitiveText', text);
    } else {
      await Clipboard.setData(ClipboardData(text: text));
    }
    if (version != _copyVersion) return;

    _copiedText = text;
    _clearTimer = Timer(Duration(seconds: clearAfterSeconds), () async {
      try {
        final data = await Clipboard.getData(Clipboard.kTextPlain);
        if (version == _copyVersion && data?.text == _copiedText) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } on PlatformException {
        // Clipboard access may be restricted while the app is in background.
      } finally {
        if (version == _copyVersion) _copiedText = null;
      }
    });
  }

  void dispose() {
    _copyVersion++;
    _clearTimer?.cancel();
    _copiedText = null;
  }
}
