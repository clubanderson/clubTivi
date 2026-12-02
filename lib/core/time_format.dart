import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const use24HourTimeKey = 'use_24_hour_time';

/// Whether clocks use 24-hour time. Loaded from saved settings at startup.
class Use24HourTimeNotifier extends StateNotifier<bool> {
  Use24HourTimeNotifier() : super(false) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = prefs.getBool(use24HourTimeKey) ?? false;
  }

  /// Called after the setting has been saved, so watchers update at once.
  void update(bool value) => state = value;
}

final use24HourTimeProvider =
    StateNotifierProvider<Use24HourTimeNotifier, bool>((ref) {
  return Use24HourTimeNotifier();
});