import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multivault/core/constants/route_constants.dart';
import 'package:multivault/core/di/providers.dart';
import 'package:multivault/core/router/app_router.dart';
import 'package:multivault/features/auth/presentation/screens/login_screen.dart';
import 'package:multivault/features/auth/presentation/screens/setup_screen.dart';

void main() {
  testWidgets('a locked vault redirects attempts to open setup back to login', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);

    router.go(RouteConstants.setup);
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('a new vault goes to setup on startup', (tester) async {
    final container = ProviderContainer(
      overrides: [
        lockStatusProvider.overrideWith((ref) => LockStatus.setupRequired),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: container.read(routerProvider)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SetupScreen), findsOneWidget);
  });
}
