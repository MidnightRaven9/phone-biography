import 'package:material_ui/material_ui.dart';

/// Warns before the owner allows the model download over mobile data.
///
/// Returns `true` only for the explicit **Use mobile data** action. Cancelling
/// or dismissing the dialog leaves the stored network choice untouched.
Future<bool> confirmMobileData(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => AlertDialog(
      title: const Text('Use mobile data?'),
      content: const Text(
        'Downloading the writing model uses about 500 MB and may incur '
        'carrier charges. Wi-Fi is recommended.',
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Use mobile data'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
