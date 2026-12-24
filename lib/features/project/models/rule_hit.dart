/// 20261224 - One risky phrase found by the skill's own rule check.
class RuleHit {
  /// 20261224 - Records what was found, and whether it blocks a queue export.
  const RuleHit(this.blocked, this.found, this.why);
  final bool blocked;
  final String found;
  final String why;
}
