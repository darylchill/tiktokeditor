import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../config/video_styles.dart';
import '../../features/project/models/edit.dart';
import '../../features/project/models/title_text.dart';
import '../video_exporter.dart';
import 'api.dart';
import 'media_js.dart';
import 'text_drawing.dart';

/// 20261224 - Builds the MP4 in the browser and saves it through the server.
class BrowserVideoExporter implements VideoExporter {
  /// 20261224 - Falls back to a download when saving fails, so a finished video
  /// is never lost.
  @override
  Future<String> export(
    Edit edit,
    VideoStyle style, {
    required bool Function(double) onProgress,
    required void Function() onSaving,
  }) async {
    final web.Blob video;
    try {
      video = await editorMedia
          .exportMp4(
            ExportJob(
              segments: [
                for (final s in edit.segments)
                  Shot(
                    file: handleOf(edit.clips[s.media]).file,
                    start: s.start,
                    end: s.end,
                  ),
              ].toJS,
              audio: audioItems(edit).toJS,
              duration: edit.duration,
              overlay: ((web.CanvasRenderingContext2D g, double t) {
                drawText(g, t, style, edit.title, edit.cues);
              }).toJS,
              progress: ((double value) => onProgress(value)).toJS,
            ),
          )
          .toDart;
    } catch (e) {
      throw jsMessage(e);
    }
    final name = _fileName(edit.title);
    onSaving();
    try {
      return await uploadVideo(video, style.id, name);
    } catch (e) {
      _download(video, '$name.mp4');
      throw VideoSaveException(
        '${jsMessage(e)} The video went to your Downloads folder instead.',
      );
    }
  }

  /// 20261224 - Saves through the browser's own downloads.
  void _download(web.Blob blob, String name) {
    final url = web.URL.createObjectURL(blob);
    web.HTMLAnchorElement()
      ..href = url
      ..download = name
      ..click();
    Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  }

  /// 20261224 - A short name the server accepts, from the brand and product.
  String _fileName(TitleText title) {
    final name = '${title.brand} ${title.product}'
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (name.isEmpty) return 'tiktok-edit';
    return name.length > 60 ? name.substring(0, 60) : name;
  }
}
