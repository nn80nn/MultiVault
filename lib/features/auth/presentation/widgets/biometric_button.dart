import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

class BiometricButton extends StatelessWidget {
  final List<BiometricType> availableBiometrics;
  final VoidCallback? onPressed;

  const BiometricButton({
    super.key,
    required this.availableBiometrics,
    this.onPressed,
  });

  IconData _getIcon() {
    if (availableBiometrics.contains(BiometricType.face)) {
      return Icons.face;
    }
    if (availableBiometrics.contains(BiometricType.fingerprint)) {
      return Icons.fingerprint;
    }
    if (availableBiometrics.contains(BiometricType.iris)) {
      return Icons.remove_red_eye_outlined;
    }
    return Icons.fingerprint;
  }

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      onPressed: onPressed,
      tooltip: 'Unlock with biometrics',
      style: IconButton.styleFrom(minimumSize: const Size.square(78)),
      icon: Icon(_getIcon(), size: 40),
    );
  }
}
