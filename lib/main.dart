import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foood/pages/all_lists.dart';
import 'package:foood/pages/home.dart';
import 'package:foood/pages/all_recipes.dart';
import 'package:foood/pages/settings.dart';
import 'package:foood/pages/spin_wheel.dart';
import 'package:foood/pages/week.dart';

void main() {
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.amber,
      brightness: brightness,
    ),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Foood',
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    onGenerateRoute: (settings) => PageRouteBuilder(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => switch (settings.name) {
        '/spinWheel' => const SpinWheelPage(),
        '/lists' => const AllListsPage(),
        '/recipes' => const AllRecipesPage(),
        '/mealPlan' => const WeekPage(),
        '/settings' => const SettingsPage(),
        _ => const MyHomePage(),
      },
    ),
  );
}
