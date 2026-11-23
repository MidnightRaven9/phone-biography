/// Exact values shared by the facts layer, the story generator and the card.
///
/// Word limits follow the roughly 150 word story target. Card dimensions are
/// physical pixels for the exported PNG. The generation window opens at 21:00
/// and closes at 23:00 local time.
const int storyMinWords = 100;
const int storyMaxWords = 180;
const int cardWidthPx = 1080;
const int cardHeightPx = 1920;
const int windowStartHour = 21;
const int windowDeadlineHour = 23;
const String factsChannelName = 'com.phonebiography/facts';
