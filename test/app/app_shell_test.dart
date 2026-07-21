import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:novel_reader/app/app_shell.dart';
import 'package:novel_reader/widgets/app_bottom_navigation.dart';

void main() {
  testWidgets('keeps one bottom bar and preserves branch state', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              AppShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (context, state) => const _BookshelfTab(),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/settings',
                  builder: (context, state) => const _SettingsTab(),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'kept query');

    final bottomBarElement = tester.element(find.byType(AppBottomNavigation));
    await tester.tap(find.byKey(const ValueKey('bottom-nav-settings')));
    await tester.pump();

    expect(find.text('settings-page'), findsOneWidget);
    expect(find.byType(AppBottomNavigation), findsOneWidget);
    expect(
      tester.element(find.byType(AppBottomNavigation)),
      same(bottomBarElement),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bottom-nav-bookshelf')));
    await tester.pumpAndSettle();

    expect(find.text('kept query'), findsOneWidget);
    expect(
      tester.element(find.byType(AppBottomNavigation)),
      same(bottomBarElement),
    );
  });
}

class _BookshelfTab extends StatelessWidget {
  const _BookshelfTab();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: TextField()));
  }
}

class _SettingsTab extends StatelessWidget {
  const _SettingsTab();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: Text('settings-page')));
  }
}
