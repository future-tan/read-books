import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader/widgets/app_bottom_navigation.dart';

void main() {
  testWidgets('slides one persistent capsule when the selected tab changes', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _TestShell()));

    final capsule = find.byKey(const ValueKey('bottom-nav-capsule'));
    final start = tester.getTopLeft(capsule).dx;
    await tester.tap(find.byKey(const ValueKey('bottom-nav-settings')));
    await tester.pump();
    expect(find.text('page-1'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 130));
    final middle = tester.getTopLeft(capsule).dx;
    expect(middle, greaterThan(start));

    await tester.pumpAndSettle();
    expect(tester.getTopLeft(capsule).dx, greaterThan(middle));
    expect(find.byType(AppBottomNavigation), findsOneWidget);
  });
}

class _TestShell extends StatefulWidget {
  const _TestShell();

  @override
  State<_TestShell> createState() => _TestShellState();
}

class _TestShellState extends State<_TestShell> {
  var _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(child: Text('page-$_index')),
      bottomNavigationBar: AppBottomNavigation(
        currentIndex: _index,
        onSelected: (index) => setState(() => _index = index),
      ),
    );
  }
}
