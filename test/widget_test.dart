import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/app/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('empty bookshelf presents the import path', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const ProviderScope(child: NovelReaderApp()));
    await tester.pumpAndSettle();

    expect(find.text('我的书架'), findsOneWidget);
    expect(find.text('暂无书籍'), findsOneWidget);
    expect(find.text('导入 TXT 小说'), findsOneWidget);
  });
}
