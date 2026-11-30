/// Web dışı platformlarda çağrılmaz; çağrılırsa açık hata verir.
void redirectBrowserTo(String url) {
  throw UnsupportedError('Tarayıcı yönlendirmesi yalnızca web sürümünde var.');
}
