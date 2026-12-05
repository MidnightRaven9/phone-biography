import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Branded boot screen shown while the shell loads its local state.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context) => AppSystemBars(
    child: Scaffold(
      body: AppBackdrop(
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppTheme.accentWash,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.accent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(
                    Icons.auto_stories_outlined,
                    size: 28,
                    color: AppTheme.accent,
                  ),
                ),
                const SizedBox(height: AppTheme.space5),
                Text('PHONE BIOGRAPHY', style: AppType.eyebrow),
                const SizedBox(height: AppTheme.space3),
                Text(
                  'Phone Biography',
                  style: Theme.of(context).textTheme.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppTheme.space8),
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(height: AppTheme.space4),
                Text(
                  "Preparing tonight's entry",
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
