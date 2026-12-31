import 'package:material_ui/material_ui.dart';

class DrawerPartial extends StatelessWidget {
  final String currentPage;

  const DrawerPartial({super.key, required this.currentPage});

  static const _pages = [
    ('home_page', '/', Icons.home, 'Home'),
    ('meal_plan_page', '/mealPlan', Icons.calendar_month, 'Meal Plan'),
    ('spin_wheel_page', '/spinWheel', Icons.change_circle, 'Spin Wheel'),
    ('lists_page', '/lists', Icons.receipt_long, 'Lists'),
    ('recipes_page', '/recipes', Icons.fastfood, 'Recipes'),
    ('settings_page', '/settings', Icons.settings, 'Settings'),
  ];

  void _navigate(BuildContext context, String page, String route) {
    Navigator.pop(context);
    if (currentPage == page) return;
    // Let the drawer slide shut first.
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!context.mounted) return;
      Navigator.popUntil(context, (route) => route.isFirst);
      if (route != '/') Navigator.pushNamed(context, route);
    });
  }

  @override
  Widget build(BuildContext context) => Drawer(
    child: ListView(
      padding: EdgeInsets.zero,
      children: [
        DrawerHeader(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
          ),
          child: const Text(
            'Menu',
            style: TextStyle(color: Colors.white, fontSize: 24),
          ),
        ),
        for (final (page, route, icon, title) in _pages)
          ListTile(
            leading: Icon(icon),
            title: Text(title),
            selected: currentPage == page,
            onTap: () => _navigate(context, page, route),
          ),
      ],
    ),
  );
}
