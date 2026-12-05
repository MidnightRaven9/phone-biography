import 'package:material_ui/material_ui.dart';

import '../domain/tone.dart';
import 'app_theme.dart';

/// The grouped narrator-voice control shared by all three screens.
///
/// Selection is carried by fill, label weight and a check icon, so it never
/// depends on color alone.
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
    final baseLabel = Theme.of(context).textTheme.labelLarge!;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Container(
      padding: const EdgeInsets.all(AppTheme.space1),
      decoration: BoxDecoration(
        color: AppTheme.page,
        border: Border.all(color: AppTheme.divider, width: 1),
        borderRadius: BorderRadius.circular(16),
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
                    borderRadius: AppRadius.controlAll,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: AnimatedContainer(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tone == value
                              ? AppTheme.accent
                              : AppTheme.page,
                          borderRadius: AppRadius.controlAll,
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (tone == value) ...<Widget>[
                                  const ExcludeSemantics(
                                    child: Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: AppTheme.page,
                                    ),
                                  ),
                                  const SizedBox(width: AppTheme.space1),
                                ],
                                Text(
                                  tone.label,
                                  style: baseLabel.copyWith(
                                    fontSize: 13,
                                    fontWeight: tone == value
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: tone == value
                                        ? AppTheme.page
                                        : AppTheme.muted,
                                  ),
                                ),
                              ],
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
