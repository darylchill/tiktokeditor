import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Asks before a reload or closed tab loses work that is not saved.
void warnBeforeLeaving(bool Function() wouldLoseWork) {
  web.window.addEventListener(
    'beforeunload',
    ((web.Event event) {
      if (wouldLoseWork()) event.preventDefault();
    }).toJS,
  );
}
