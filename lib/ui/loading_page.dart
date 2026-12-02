import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Branded boot screen shown while the shell loads its local state.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) => AppSystemBars(
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('PHONE BIOGRAPHY', style: AppType.eyebrow),
                  const SizedBox(height: 12),
                  Text('Phone Biography', style: Theme.of(context).textTheme.displaySmall),
                  const SizedBox(height: 28),
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(height: 16),
                  Text("Preparing tonight's entry", style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      );
}
