/// 20261224 - The open tabs, and the queue that works through them.
class EditorState {
  /// 20261224 - Creates the state. [current] must be one of [projects].
  const EditorState({
    required this.projects,
    required this.current,
    this.queue,
    this.stopping = false,
    this.exporting = false,
  });

  /// Tab numbers, in tab order.
  final List<int> projects;

  /// The tab on screen.
  final int current;

  /// What the queue is doing, or null when it is not running.
  final String? queue;

  /// True once Stop is pressed, until the current project is finished.
  final bool stopping;

  /// True while any project is exporting. One at a time keeps the Mac usable.
  final bool exporting;

  /// 20261224 - Copies the state. Pass `() => null` to end the [queue].
  EditorState copyWith({
    List<int>? projects,
    int? current,
    String? Function()? queue,
    bool? stopping,
    bool? exporting,
  }) => EditorState(
    projects: projects ?? this.projects,
    current: current ?? this.current,
    queue: queue == null ? this.queue : queue(),
    stopping: stopping ?? this.stopping,
    exporting: exporting ?? this.exporting,
  );
}
