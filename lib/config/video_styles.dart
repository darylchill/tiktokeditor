/// The video styles that come with the app. Shared by the screen and the server.
/// Styles learned from example videos are kept in the skills folder instead.
library;

class VideoStyle {
  const VideoStyle({
    required this.id,
    required this.skillFolder,
    required this.summary,
    required this.planning,
    required this.titleRule,
    required this.detailHint,
    required this.titleTop,
    required this.titleSizes,
    required this.captionSize,
    required this.captionHeight,
    this.captionWidth = 0.8,
    this.colorLabels = false,
    String? rulesFolder,
  }) : rulesFolder = rulesFolder ?? skillFolder;

  /// 20261225 - Reads a learned style. Text is shortened and sizes are kept
  /// inside the picture, because an AI wrote them. Throws a [FormatException]
  /// when something needed is missing.
  factory VideoStyle.fromJson(Map<String, dynamic> json) {
    String text(String key, int longest) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('The style has no $key.');
      }
      final clean = value.trim();
      return clean.length > longest ? clean.substring(0, longest) : clean;
    }

    double size(String key, double least, double most) {
      final value = json[key];
      if (value is! num || value.isNaN) {
        throw FormatException('The style has no $key.');
      }
      return value.toDouble().clamp(least, most);
    }

    final id = text('id', 40)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (id.isEmpty || id == newStyle) {
      throw const FormatException('Give the style another name.');
    }
    return VideoStyle(
      id: id,
      skillFolder: '$id-style',
      // Never its own copy, so a learned style cannot loosen the rules.
      rulesFolder: 'product-video-style',
      summary: text('summary', 300).replaceAll(RegExp(r'\s+'), ' '),
      planning: text('planning', 2000),
      titleRule: text('titleRule', 600),
      detailHint: text('detailHint', 60),
      titleTop: size('titleTop', 0.08, 0.4),
      titleSizes: (
        size('brandSize', 30, 160),
        size('productSize', 30, 160),
        size('detailSize', 30, 160),
      ),
      captionSize: size('captionSize', 50, 160),
      captionHeight: size('captionHeight', 0.2, 0.85),
      captionWidth: size('captionWidth', 0.5, 0.9),
    );
  }

  /// 20261225 - What [VideoStyle.fromJson] reads back.
  Map<String, dynamic> toJson() => {
    'id': id,
    'summary': summary,
    'planning': planning,
    'titleRule': titleRule,
    'detailHint': detailHint,
    'titleTop': titleTop,
    'brandSize': titleSizes.$1,
    'productSize': titleSizes.$2,
    'detailSize': titleSizes.$3,
    'captionSize': captionSize,
    'captionHeight': captionHeight,
    'captionWidth': captionWidth,
  };

  /// Also the name shown on screen and the export folder.
  final String id;
  final String skillFolder;

  /// Where the content rules and claim checker are.
  final String rulesFolder;

  /// When to use it. The AI chooses a style by this.
  final String summary;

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

  /// Captions are labels that follow the shots, each in the color it names,
  /// instead of spoken words that follow the sound.
  final bool colorLabels;

  /// 20261225 - A style loaded twice is still the same style.
  @override
  bool operator ==(Object other) => other is VideoStyle && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// 20261225 - What the AI answers when no style fits. Never a style's name.
const newStyle = 'new';

/// 20261225 - Example videos one project may learn from.
const maxExamples = 5;

const videoStyles = [
  VideoStyle(
    id: 'swelas',
    skillFolder: 'swelas77-video-style',
    summary:
        'Fast handheld demos of one product with a label to read, such as '
        'supplements, beauty and food, cut on each spoken line.',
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
    summary:
        'One continuous handheld take of a small item, such as lucky '
        'charms, keychains, books and gadgets, with very few cuts.',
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
    summary:
        'Any other product or shop video, several products, or one video '
        'for several platforms. Mixes cuts and long shots. The choice when '
        'unsure.',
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
  VideoStyle(
    id: 'color-exchange',
    skillFolder: 'color-exchange-gift-style',
    summary:
        'Color exchange gifts: people give or open gifts in rounds, one '
        'color each, with the color named on screen.',
    planning: '''
  The video is a row of rounds, one color each. "line" is the label of the round a shot belongs to. Its
  label stays on screen for all shots of that line, so never put a shot under another color's label.
  Find the rounds by the color of the gifts you can see, and follow the script's order.
  Each round: start just before the gifts come out, hold through the swap, end on the reaction. Cut the
  waiting, such as reaching into bags. Usually one shot of 3 to 8 seconds, plus a close view of the gift
  of 1 to 2 seconds if there is one.
  If a color in the script cannot be seen, leave out its shots and say so in warnings.
  An opening shot of up to 3 seconds, and a last one of all the gifts together, use "line" 0 unless the
  script has a label for them.''',
    titleRule:
        '"product" is the hook, such as "Color exchange gift". "ingredients" is one heart emoji for each '
        'color, in round order, with no other text; skip colors that have no heart. "brand" is who joins, '
        'such as "With my barkada", only if the script says so.',
    detailHint: 'Color hearts, such as 💛💙💚',
    titleTop: 0.12,
    titleSizes: (54, 104, 72),
    captionSize: 150,
    // Just below the title, and above the faces in a shot of a group.
    captionHeight: 0.275,
    colorLabels: true,
  ),
];

/// 20261225 - Used until a style is suggested or chosen. It suits most videos and
/// flags the most claims.
final defaultStyle = styleById('product-video')!;

/// 20261224 - Finds a style that comes with the app.
VideoStyle? styleById(Object? id) =>
    videoStyles.where((s) => s.id == id).firstOrNull;
