// Tarayıcı yönlendirmesi yalnızca web derlemesinde vardır. package:web
// mobil ve test (VM) derlemesine girerse yüzlerce "JSObject isn't a type"
// hatası verir; bu yüzden koşullu import ile ayrılır.
export 'browser_redirect_stub.dart'
    if (dart.library.js_interop) 'browser_redirect_web.dart';
