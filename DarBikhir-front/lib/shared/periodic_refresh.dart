import 'dart:async';

import 'package:flutter/widgets.dart';

/// Calls [onTick] regularly, except while the app is in the background.
class PeriodicRefresh {
  PeriodicRefresh({required this._interval, required this._onTick});

  final Duration _interval;
  final VoidCallback _onTick;
  Timer? _timer;

  void start() {
    _timer ??= Timer.periodic(_interval, (_) {
      final state = WidgetsBinding.instance.lifecycleState;
      final isVisible = state == null ||
          state == AppLifecycleState.resumed ||
          state == AppLifecycleState.inactive;
      if (isVisible) {
        _onTick();
      }
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
