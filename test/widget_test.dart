import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/app/app.dart';
import 'package:novel_reader/database/app_database.dart';
import 'package:novel_reader/providers/bookshelf_provider.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('empty bookshelf presents the import path', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: const NovelReaderApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppBar), findsNothing);
    expect(find.text('我的书架'), findsNothing);
    expect(find.text('暂无书籍'), findsOneWidget);
    expect(find.text('导入 TXT / EPUB'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('bottom-nav-settings')));
    await tester.pumpAndSettle();
    expect(find.byType(AppBar), findsNothing);
  });
}
