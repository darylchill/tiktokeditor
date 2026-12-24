import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Calls the local server. Throws an exception whose text is safe to show.
typedef ApiCall = Future<dynamic> Function(String path, [Object? body]);

/// 20261224 - Provides the server connection. Set in main.dart, because the
/// browser version cannot load in unit tests.
final apiProvider = Provider<ApiCall>(
  (ref) => throw UnimplementedError('Set apiProvider in main.dart'),
);
