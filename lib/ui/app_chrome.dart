import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// The shared page masthead: overline, serif title and optional subtitle,
/// separated from the body by a single hairline.
class AppPageHeader extends StatelessWidget {
  const AppPageHeader({
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    super.key,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.gutter,
            AppTheme.space5,
            AppTheme.gutter,
            AppTheme.space4,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (leading != null) ...<Widget>[
                leading!,
                const SizedBox(height: AppTheme.space2),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(eyebrow, style: AppType.eyebrow),
                        const SizedBox(height: AppTheme.space1),
                        Semantics(
                          header: true,
                          child: Text(title, style: textTheme.displaySmall),
                        ),
                        if (subtitle != null) ...<Widget>[
                          const SizedBox(height: AppTheme.space1),
                          Text(subtitle!, style: textTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) ...<Widget>[
                    const SizedBox(width: AppTheme.space3),
                    trailing!,
                  ],
                ],
              ),
            ],
          ),
        ),
        const Hairline(),
      ],
    );
  }
}

/// A quiet square icon control for page-level actions.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    super.key,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon),
    style: IconButton.styleFrom(
      backgroundColor: AppTheme.elevated,
      foregroundColor: AppTheme.ink,
      minimumSize: const Size(48, 48),
      side: const BorderSide(color: AppTheme.divider),
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.controlAll,
      ),
    ),
  );
}

/// A small violet marker followed by a title-case section name.
class SectionLabel extends StatelessWidget {
  const SectionLabel({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 3,
        height: 14,
        decoration: const BoxDecoration(
          color: AppTheme.accent,
          borderRadius: BorderRadius.all(Radius.circular(2)),
        ),
      ),
      const SizedBox(width: AppTheme.space3),
      Flexible(child: Text(label, style: AppType.section)),
    ],
  );
}

/// A status icon and its text, which carries the state in semantics.
class StatusLine extends StatelessWidget {
  const StatusLine({required this.text, required this.active, super.key});

  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(
            active
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 18,
            color: active ? AppTheme.accent : AppTheme.outline,
          ),
        ),
      ),
      const SizedBox(width: AppTheme.space3),
      Expanded(
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: active ? AppTheme.ink : AppTheme.muted,
          ),
        ),
      ),
    ],
  );
}

/// A bordered surface used to group one settings or voice section.
class AppPanel extends StatelessWidget {
  const AppPanel({
    required this.child,
    this.padding = const EdgeInsets.all(AppTheme.space5),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: AppTheme.surface,
      borderRadius: AppRadius.panelAll,
      border: Border.all(color: AppTheme.divider),
    ),
    child: child,
  );
}

/// A one-pixel rule used in place of repeated full-width dividers.
class Hairline extends StatelessWidget {
  const Hairline({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: AppTheme.divider);
}
