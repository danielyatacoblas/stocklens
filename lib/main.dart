import 'package:material_ui/material_ui.dart';

/// Project scaffold. The app shell lands in feature/app-shell.
void main() => runApp(const StockLensScaffold());

class StockLensScaffold extends StatelessWidget {
  const StockLensScaffold({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    title: 'StockLens',
    home: Scaffold(body: Center(child: Text('StockLens'))),
  );
}
