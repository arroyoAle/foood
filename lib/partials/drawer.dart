import 'package:material_ui/material_ui.dart';

class DrawerPartial extends StatelessWidget {
  final String currentPage;

  const DrawerPartial({super.key, required this.currentPage});

  void _navigate(BuildContext context, String route, String page) {
    final navigator = Navigator.of(context);

    Navigator.pop(navigator.context);

    if (currentPage == page) {
      return;
    }
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!context.mounted) return;
      Navigator.popUntil(context, (route) => route.isFirst);
      if (page != 'home_page') {
        if (!context.mounted) return;
        Navigator.pushNamed(context, route);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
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
          ListTile(
            leading: const Icon(Icons.home),
            title: const Text('Home'),
            // Logic to highlight or disable the current page link
            selected: currentPage == 'home_page',
            onTap: () => _navigate(context, '/', 'home_page'),
          ),
          ListTile(
            leading: const Icon(Icons.calendar_month),
            title: const Text('Meal Plan'),
            selected: currentPage == 'meal_plan_page',
            onTap: () => _navigate(context, '/mealPlan', 'meal_plan_page'),
          ),
          ListTile(
            leading: const Icon(Icons.change_circle),
            title: const Text('Spin Wheel'),
            selected: currentPage == 'spin_wheel_page',
            onTap: () => _navigate(context, '/spinWheel', 'spin_wheel_page'),
          ),
          ListTile(
            leading: const Icon(Icons.receipt_long),
            title: const Text('Lists'),
            selected: currentPage == 'lists_page',
            onTap: () => _navigate(context, '/lists', 'lists_page'),
          ),
          ListTile(
            leading: const Icon(Icons.fastfood),
            title: const Text('Recipes'),
            selected: currentPage == 'recipes_page',
            onTap: () => _navigate(context, '/recipes', 'recipes_page'),
          ),
        ],
      ),
    );
  }
}
