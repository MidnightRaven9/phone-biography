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
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ?leading,
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(eyebrow, style: AppType.eyebrow),
                        Semantics(
                          header: true,
                          child: Text(title, style: textTheme.displaySmall),
                        ),
                        if (subtitle != null)
                          Text(subtitle!, style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                  ?trailing,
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

/// A small brass marker followed by a title-case section name.
class SectionLabel extends StatelessWidget {
  const SectionLabel({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 4,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.accent,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
      const SizedBox(width: 8),
      Flexible(child: Text(label, style: AppType.section)),
    ],
  );
}

/// A decorative status dot and its text, which carries the state in semantics.
class StatusLine extends StatelessWidget {
  const StatusLine({required this.text, required this.active, super.key});

  final String text;
  final bool active;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ExcludeSemantics(
        child: Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: active ? AppTheme.accent : AppTheme.outline,
            shape: BoxShape.circle,
          ),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}

/// A one-pixel rule used in place of repeated full-width dividers.
class Hairline extends StatelessWidget {
  const Hairline({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: AppTheme.divider);
}
