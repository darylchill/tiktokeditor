import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// 20261224 - The browser's [ApiCall]: a GET, or a POST when there is a body.
Future<dynamic> callServer(String path, [Object? body]) => _send(
  path,
  body == null
      ? web.RequestInit()
      : _post('application/json', jsonEncode(body).toJS),
);

/// 20261224 - Hands a finished video to the server and returns where it is.
Future<String> uploadVideo(web.Blob video, String style, String name) async {
  final reply = await _send(
    '/api/export?style=$style&name=$name',
    _post('video/mp4', video),
  );
  return '${(reply as Map)['saved']}';
}

/// 20261224 - Describes a POST. The server only accepts these content types.
web.RequestInit _post(String type, web.BodyInit body) => web.RequestInit(
  method: 'POST',
  headers: {'content-type': type}.jsify()! as web.HeadersInit,
  body: body,
);

/// 20261224 - Sends a request and turns every failure into readable text.
Future<dynamic> _send(String path, web.RequestInit options) async {
  final web.Response response;
  final String text;
  try {
    response = await web.window.fetch(path.toJS, options).toDart;
    text = (await response.text().toDart).toDart;
  } catch (_) {
    throw 'The local server is not answering. Run ./start.sh again.';
  }
  final dynamic value;
  try {
    value = jsonDecode(text);
  } on FormatException {
    throw 'The local server sent an unreadable answer.';
  }
  if (!response.ok) throw value is Map ? '${value['error']}' : 'Server error';
  return value;
}
