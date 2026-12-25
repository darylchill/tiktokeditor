import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 20261225 - Provides a way to open a web page beside the editor. Set in
/// main.dart.
final linkOpenerProvider = Provider<void Function(String url)>(
  (ref) => throw UnimplementedError('Set linkOpenerProvider in main.dart'),
);
