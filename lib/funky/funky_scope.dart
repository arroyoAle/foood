import 'package:flutter/widgets.dart';

import 'funky_stage.dart';

/// Tells the shopping list that funky monkey mode is on.
///
/// This is an [InheritedTheme] so that a row still finds it while it is being
/// dragged, when it lives in the overlay instead of the list.
class FunkyScope extends InheritedTheme {
  final FunkyStageState stage;
  final bool reorderMode;

  const FunkyScope({
    super.key,
    required this.stage,
    required this.reorderMode,
    required super.child,
  });

  /// Whether the 3D scene is standing in for the list.
  ///
  /// Rebuilding all rows takes longer than a frame, so [updateShouldNotify]
  /// leaves this out. Listen to [FunkyStageState.inFlight] instead.
  bool get transitioning => stage.inFlight.value;

  static FunkyScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FunkyScope>();

  @override
  Widget wrap(BuildContext context, Widget child) =>
      FunkyScope(stage: stage, reorderMode: reorderMode, child: child);

  @override
  bool updateShouldNotify(FunkyScope old) => reorderMode != old.reorderMode;
}
