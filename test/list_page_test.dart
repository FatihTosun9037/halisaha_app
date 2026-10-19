import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/data/list_page.dart';
import 'package:halisaha_app/utils/field_search.dart';

void main() {
  test('sayfa boyutundan bir fazla satır sonraki sayfayı işaretler', () {
    final page = ListPage.fromFetched(List.generate(21, (index) => index));

    expect(page.items, List.generate(20, (index) => index));
    expect(page.hasMore, isTrue);
    expect(inclusiveRangeEnd(0), 20);
    expect(inclusiveRangeEnd(20), 40);
  });

  test('tam sayfa ve boş sonuç yeni sayfa istemez', () {
    expect(ListPage.fromFetched(List.filled(20, 'saha')).hasMore, isFalse);
    expect(ListPage.fromFetched(<String>[]).hasMore, isFalse);
  });

  test('yenileme eski isteğin sonucunu geçersiz kılar', () {
    final first = PagedSnapshot<int>.initial().startReload();
    final second = first.startReload();

    expect(second.generation, greaterThan(first.generation));
    expect(second.loading, isTrue);
  });

  test('saha araması ad ve konum için tırnaklı ilike üretir', () {
    expect(fieldSearchOrFilter('  '), isNull);
    expect(
      fieldSearchOrFilter('Kampüs'),
      'name.ilike."%Kampüs%",location.ilike."%Kampüs%"',
    );
    expect(
      fieldSearchOrFilter('100%_'),
      'name.ilike."%100\\%\\_%",location.ilike."%100\\%\\_%"',
    );
  });
}
