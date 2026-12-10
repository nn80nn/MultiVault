import 'package:flutter/material.dart';
import 'tortoise.dart';

class VaultCover extends StatelessWidget {
  const VaultCover({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final wide = bounds.maxWidth >= 820;
            final cover = ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    // Keep the tortoise below the title in the top-left corner.
                    child: const Padding(
                      padding: EdgeInsets.only(top: 52),
                      child: Tortoise(),
                    ),
                  ),
                  Positioned(
                    top: 20,
                    left: 28,
                    child: Text(
                      'TurtleVault',
                      style: TextStyle(
                        color: Theme.of(
                          context,
                        ).colorScheme.onSecondaryContainer,
                        fontSize: 24,
                        fontFamily: 'serif',
                        fontWeight: FontWeight.bold,
                        letterSpacing: -1,
                      ),
                    ),
                  ),
                ],
              ),
            );
            final form = Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: child,
              ),
            );
            if (wide) {
              return Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Align(
                        child: AspectRatio(aspectRatio: 1.15, child: cover),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: form,
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Column(
                    children: [
                      AspectRatio(aspectRatio: 2.1, child: cover),
                      const SizedBox(height: 24),
                      form,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
