import 'package:material_ui/material_ui.dart';

import '../domain/tone.dart';
import 'app_theme.dart';

/// The grouped narrator-voice control shared by all three screens.
class ToneSelector extends StatelessWidget {
  const ToneSelector({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final Tone value;
  final ValueChanged<Tone> onChanged;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelLarge!.copyWith(
      fontSize: 13,
    );
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: Border.all(color: AppTheme.divider, width: 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final tone in Tone.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: tone == value,
                // The 48px box is the tap target; the 44px pill is centered
                // inside it with 2px of clearance above and below.
                child: SizedBox(
                  height: 48,
                  child: InkWell(
                    onTap: () => onChanged(tone),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: AnimatedContainer(
                        duration: duration,
                        curve: Curves.easeOut,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color:
                              tone == value ? AppTheme.accent : AppTheme.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tone.label,
                            style: labelStyle.copyWith(
                              color: tone == value
                                  ? AppTheme.page
                                  : AppTheme.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
