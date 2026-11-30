/// Aramada büyük/küçük harf ve Türkçe i/ı/İ/I farkını yok sayar:
/// "istanbul" yazan kullanıcı "İstanbul" kaydını da bulur.
String foldForSearch(String value) => value
    .replaceAll('İ', 'i')
    .replaceAll('I', 'i')
    .replaceAll('ı', 'i')
    .toLowerCase();
