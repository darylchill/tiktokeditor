/// 20261224 - One AI the local server can use, and whether it is ready.
class AiOption {
  /// 20261224 - Reads one entry of the server's list.
  AiOption.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      label = json['label'] as String,
      ready = json['ready'] == true,
      needsKey = json['needsKey'] == true,
      note = '${json['note'] ?? ''}',
      signIn = json['signIn'] as String?,
      models = [for (final m in json['models'] as List? ?? []) '$m'];

  final String id;
  final String label;
  final bool ready;
  final bool needsKey;

  /// Why it is not ready, in words for the person.
  final String note;

  /// The Terminal command that signs in, when that is all that is missing.
  final String? signIn;
  final List<String> models;
}
