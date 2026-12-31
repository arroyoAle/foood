import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the over-the-top 3D reorder animation is switched on.
class FunkyMonkeyModeNotifier extends Notifier<bool> {
  static const storageKey = 'funky_monkey_mode';

  bool _changed = false;

  @override
  bool build() {
    _load();
    return false;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Do not overwrite a choice made while the saved one was loading.
      if (ref.mounted && !_changed) state = prefs.getBool(storageKey) ?? false;
    } catch (e) {
      debugPrint('Could not load settings: $e');
    }
  }

  Future<void> set(bool enabled) async {
    _changed = true;
    state = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(storageKey, enabled);
    } catch (e) {
      debugPrint('Could not save settings: $e');
    }
  }
}
