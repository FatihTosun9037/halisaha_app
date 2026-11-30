import 'package:web/web.dart' as web;

/// Aynı sekmeyi verilen adrese götürür.
void redirectBrowserTo(String url) {
  web.window.location.href = url;
}
