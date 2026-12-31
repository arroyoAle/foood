import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

extension AsyncView<T> on AsyncValue<T> {
  /// Shows [data], or a spinner or an error message until there is any.
  Widget view(Widget Function(T data) data) => when(
    data: data,
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => Center(child: Text('Error: $error')),
  );
}
