import 'package:material_ui/material_ui.dart';
import '../partials/drawer.dart';
import '../partials/top_bar.dart';

class SpinWheelPage extends StatelessWidget {
  const SpinWheelPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const TopBarPartial(title: 'Spin Wheel Page'),
    drawer: const DrawerPartial(currentPage: 'spin_wheel_page'),
    body: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('You have pushed the button this many times:'),
          Text('test', style: Theme.of(context).textTheme.headlineMedium),
        ],
      ),
    ),
  );
}
