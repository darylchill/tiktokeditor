class TimedWord {
  const TimedWord(this.text, this.start, this.end);

  final String text;
  final double start;
  final double end;
}

/// One caption shown on screen, with a time for each word's highlight.
class CaptionCue {
  const CaptionCue(this.words);

  final List<TimedWord> words;

  double get start => words.first.start;
  double get end => words.last.end;
}
