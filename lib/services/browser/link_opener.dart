import 'package:web/web.dart' as web;

/// 20261225 - Opens [url] in a new tab, so the editor and its work stay open.
void openLink(String url) => web.window.open(url, '_blank', 'noopener');
