/// 20261225 - The colors that on-screen labels can name, in English and Tagalog.
library;

/// 20261225 - Colors for the letters and the outline around them.
typedef LabelColors = ({String fill, String edge});

/// 20261225 - For a label that names no color.
const LabelColors plainLabel = (fill: '#fff', edge: '#000');

// Two-word names come first, so "dark brown" is not taken for "brown".
const _names = {
  'light blue|sky blue': '#7fd3ff',
  'dark blue|navy blue|navy': '#1f3a8a',
  'light green': '#9be564',
  'dark green': '#14692f',
  'light brown|beige|cream': '#d9b382',
  'dark brown': '#5a3216',
  'red|pula': '#ff2b2b',
  'orange|kahel|dalandan': '#ff8a00',
  'yellow|dilaw': '#ffe11a',
  'green|berde|luntian': '#2fc14b',
  'blue|asul|bughaw': '#2f7bff',
  'purple|violet|lila|ube': '#a24bff',
  'pink|rosas': '#ff6fb5',
  'brown|kayumanggi': '#9a5b2c',
  'gold|ginto': '#f2c14e',
  'silver|pilak': '#cfd6dd',
  'gray|grey|abo': '#a3a3a3',
  'white|puti': '#fff',
  'black|itim': '#111',
};

const _dark = {'#1f3a8a', '#14692f', '#5a3216', '#111'};

final _patterns = [
  for (final MapEntry(:key, :value) in _names.entries)
    (
      RegExp('\\b(?:$key)\\b', caseSensitive: false),
      (fill: value, edge: _dark.contains(value) ? '#fff' : '#000'),
    ),
];

/// 20261225 - The colors for [label], from the color it names.
LabelColors labelColors(String label) {
  for (final (pattern, colors) in _patterns) {
    if (pattern.hasMatch(label)) return colors;
  }
  return plainLabel;
}
