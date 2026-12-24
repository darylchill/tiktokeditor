/// The video styles in the Skills menu. Shared by the screen and the server,
/// so only these skills can ever be asked for.
library;

class VideoStyle {
  const VideoStyle({
    required this.id,
    required this.skillFolder,
    required this.planning,
    required this.titleRule,
    required this.detailHint,
    required this.titleTop,
    required this.titleSizes,
    required this.captionSize,
    required this.captionHeight,
    this.captionWidth = 0.8,
  });

  /// Also the name shown in the menu.
  final String id;
  final String skillFolder;

  /// How the AI should choose shots.
  final String planning;

  /// What the AI should put in the three title lines.
  final String titleRule;

  /// Field label for the third title line.
  final String detailHint;

  /// Position of the title and captions, as a share of the picture height.
  final double titleTop;
  final double captionHeight;

  /// Widest a caption may be, as a share of the picture width.
  final double captionWidth;

  /// Text sizes on a 1080 x 1920 picture: brand, product, detail.
  final (double, double, double) titleSizes;
  final double captionSize;
}

const videoStyles = [
  VideoStyle(
    id: 'swelas',
    skillFolder: 'swelas77-video-style',
    planning: '''
  Cuts are timed to those lines, so give every line at least one shot and never go back a line.
  Use two shots for a long line. Usually 2 to 4 seconds each.
  Open with the clearest label shot. Match each shot to what is being said.
  You may use a clip more than once with different times.''',
    titleRule:
        'brand, product and ingredients. Separate ingredients with " • ".',
    detailHint: 'Ingredients',
    titleTop: 0.13,
    titleSizes: (62, 128, 52),
    captionSize: 104,
    captionHeight: 0.71,
  ),
  VideoStyle(
    id: 'lucky7bodega',
    skillFolder: 'lucky7bodega-video-style',
    planning: '''
  This style is one continuous take, so use as few shots as possible, each as long as it stays useful.
  A shot may cover many lines: "line" is then the first line it covers. Never go back a line.
  One good clip that is long enough should be a single shot. Cut only to change product or view, or to
  skip unusable footage, never just to add pace. Keep shots from the same clip in their original order.
  Start with the item already in hand, not on an empty frame.''',
    titleRule:
        '"product" is the item name. "ingredients" is a short second line: its detail, year or '
        'occasion. Leave "brand" as "" unless the brand is needed to know the item.',
    detailHint: 'Second line, such as the occasion',
    titleTop: 0.155,
    titleSizes: (46, 60, 48),
    captionSize: 88,
    captionHeight: 0.78,
  ),
  VideoStyle(
    id: 'product-video',
    skillFolder: 'product-video-style',
    planning: '''
  Let the script and the footage set the pace, line by line:
  - A fact to read (ingredient, count, size, price): cut to a close view of it, about 2 to 4 seconds.
  - An action (opening, pouring, turning, texture): hold one shot until the action ends, up to about 12
    seconds, in filmed order. It may cover several lines: "line" is then the first line it covers.
  - Another product or view: cut to it. A disclaimer or the ending: hold a calm product shot.
  Every shot is trimmed to the time its lines take to say, about 2 to 3 words a second. So to hold an
  action, let one shot cover the two or three lines around it, and give no line two shots unless it
  takes over 5 seconds to say. No shot may end up under 2 seconds.
  Cut only when the next shot shows something new. If the views look alike, hold instead, and never
  repeat footage to fake pace. Never go back a line. Start with the product in hand and readable.''',
    titleRule:
        '"product" is the item name. "brand" only if it helps to identify it. "ingredients" is a short '
        'last line: up to 4 ingredients separated by " • " for food, supplements and beauty, or one '
        'detail or occasion for other items. Leave out anything the product line already says. For '
        'several products, name the set, not one brand.',
    detailHint: 'Ingredients, or a detail or occasion',
    titleTop: 0.15,
    titleSizes: (54, 96, 48),
    captionSize: 96,
    // High and narrow enough for the buttons of every platform. See the skill's style guide.
    captionHeight: 0.62,
    captionWidth: 0.65,
  ),
];

VideoStyle? styleById(Object? id) =>
    videoStyles.where((s) => s.id == id).firstOrNull;
