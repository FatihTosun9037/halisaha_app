import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:halisaha_app/widgets/paged_list_view.dart';

void main() {
  testWidgets('ekrana sığmayan devam varsa sonraki sayfa istenir', (
    tester,
  ) async {
    var loads = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PagedListView(
            itemCount: 1,
            hasMore: true,
            loadingMore: false,
            onRefresh: () async {},
            onLoadMore: () => loads++,
            itemBuilder: (_, _) =>
                const SizedBox(height: 48, child: Text('satır')),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(loads, 1);
  });

  testWidgets('son sayfada ek istek gitmez', (tester) async {
    var loads = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PagedListView(
            itemCount: 1,
            hasMore: false,
            loadingMore: false,
            onRefresh: () async {},
            onLoadMore: () => loads++,
            itemBuilder: (_, _) =>
                const SizedBox(height: 48, child: Text('satır')),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(loads, 0);
    expect(find.text('satır'), findsOneWidget);
  });
}
