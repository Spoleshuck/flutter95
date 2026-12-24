import 'package:material_ui/material_ui.dart';
import 'package:flutter95/flutter95.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final vertical = find.byKey(const Key('scrollbar95-vertical'));
  final horizontal = find.byKey(const Key('scrollbar95-horizontal'));

  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: Scrollbar95(child: child),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget content(double width, double height) =>
      SizedBox(width: width, height: height);

  testWidgets('no bars when the child fits', (tester) async {
    await pump(tester, SingleChildScrollView(child: content(100, 100)));

    expect(vertical, findsNothing);
    expect(horizontal, findsNothing);
  });

  testWidgets('vertical bar only', (tester) async {
    await pump(tester, SingleChildScrollView(child: content(100, 600)));

    expect(vertical, findsOneWidget);
    expect(horizontal, findsNothing);
  });

  testWidgets('horizontal bar only', (tester) async {
    await pump(
      tester,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: content(600, 100),
      ),
    );

    expect(vertical, findsNothing);
    expect(horizontal, findsOneWidget);
  });

  testWidgets('both bars for nested scroll views', (tester) async {
    await pump(
      tester,
      SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: content(600, 600),
        ),
      ),
    );

    expect(vertical, findsOneWidget);
    expect(horizontal, findsOneWidget);
  });

  testWidgets('arrow button scrolls one line', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await pump(
      tester,
      SingleChildScrollView(
        controller: controller,
        child: content(100, 600),
      ),
    );

    await tester.tapAt(
      tester.getRect(vertical).bottomCenter - const Offset(0, 8),
    );
    await tester.pumpAndSettle();

    expect(controller.offset, 40);
  });

  testWidgets('bar goes away when the content shrinks', (tester) async {
    await pump(tester, SingleChildScrollView(child: content(100, 600)));
    await pump(tester, SingleChildScrollView(child: content(100, 100)));

    expect(vertical, findsNothing);
  });

  testWidgets('bar goes away with its scroll view', (tester) async {
    await pump(tester, SingleChildScrollView(child: content(100, 600)));
    await pump(tester, const Text('empty'));

    expect(vertical, findsNothing);
  });

  testWidgets('ignores scrolling inside a text field', (tester) async {
    final text = TextEditingController(text: 'long ' * 100);
    addTearDown(text.dispose);
    await pump(tester, TextField(controller: text));

    expect(vertical, findsNothing);
    expect(horizontal, findsNothing);
  });
}
