/// Exact values shared by the facts layer, the story generator and the card.
///
/// Word limits follow the roughly 150 word story target. Card dimensions are
/// physical pixels for the exported PNG. The generation gate opens at 22:00
/// local time and has no closing deadline: later periodic checks keep retrying.
const int storyMinWords = 100;
const int storyMaxWords = 180;
const int cardWidthPx = 1080;
const int cardHeightPx = 1920;
const int windowStartHour = 22;
/// Retained for plan/spec compatibility only; the generation gate has no
/// deadline, so checks after 22:00 remain retry opportunities.
const int windowDeadlineHour = 23;
const String factsChannelName = 'com.phonebiography/facts';
