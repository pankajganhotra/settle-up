import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:settle_up/widgets/app_text_field.dart';

// Same shape as the login and group-name forms: empty, wrong, right (TVC-292).
void main() {
  Future<GlobalKey<FormState>> pump(WidgetTester t) async {
    final key = GlobalKey<FormState>();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Form(
          key: key,
          child: Column(children: [
            AppTextField(
              hint: 'Email',
              validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email',
            ),
            AppTextField(hint: 'Group name', errorText: 'Give the group a name'),
          ]),
        ),
      ),
    ));
    return key;
  }

  testWidgets('empty: Save names the mistake beside the field', (t) async {
    final key = await pump(t);
    expect(key.currentState!.validate(), isFalse);
    await t.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Give the group a name'), findsOneWidget);
  });

  testWidgets('wrong, then right: mistake clears once fixed', (t) async {
    final key = await pump(t);
    await t.enterText(find.byType(TextFormField).first, 'nope');
    expect(key.currentState!.validate(), isFalse);
    await t.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'a@b.in');
    await t.pump();
    expect(key.currentState!.validate(), isTrue);
    await t.pump();
    expect(find.text('Enter a valid email'), findsNothing);
  });
}
