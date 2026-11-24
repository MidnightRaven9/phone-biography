import 'package:phone_biography/config/app_config.dart';

/// Decides whether tonight's story should be generated at this instant.
///
/// This is a pure function: [now] is read exactly as given. The hour decisions
/// use [now.hour] directly so a device-local clock yields device-local window
/// boundaries, and a UTC clock keeps its UTC hour instead of being silently
/// reinterpreted.
///
/// Caller contract (Task 12): pass a device-local [DateTime] — normally
/// `DateTime.now()` — so that `now.hour` is the device's local hour and the
/// window matches the user's 22:00/23:00 local time. Deliberately no
/// `toLocal()` is applied here: converting a UTC input inside this pure
/// function would change the decision for that input and hide a caller bug.
///
/// Rules, using [windowStartHour]:
///  * already generated today -> never (exactly one story per local day);
///  * before 22:00 (including the hours just after midnight) -> never;
///  * 22:00 onward -> generate, regardless of charging or idle state.
bool shouldGenerateNow({
  required DateTime now,
  required bool alreadyGenerated,
}) {
  if (alreadyGenerated) return false;
  if (now.hour < windowStartHour) return false;
  return true;
}
