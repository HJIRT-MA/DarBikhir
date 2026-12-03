import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../shared/widgets/loading_indicator.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: DarBikhirColors.lightGreen,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.home_work_rounded,
                  size: 40,
                  color: DarBikhirColors.primaryGreen,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'DarBikhir',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: DarBikhirColors.darkGreen,
                ),
              ),
              const SizedBox(height: 24),
              const LoadingIndicator(
                message: 'Vérification de votre session...',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
