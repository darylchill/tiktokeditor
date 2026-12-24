import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Asks before a reload or closed tab throws away unsaved projects.
void warnBeforeLeaving(bool Function() hasWork) {
  web.window.addEventListener(
    'beforeunload',
    ((web.Event event) {
      if (hasWork()) event.preventDefault();
    }).toJS,
  );
}
