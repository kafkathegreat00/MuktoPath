import 'package:flutter_test/flutter_test.dart';
import 'package:rongtuli/main.dart';
void main() {
  testWidgets('editor opens with tools', (t) async {
    await t.pumpWidget(const RongTuliApp());
    expect(find.text('RongTuli'), findsOneWidget);
    expect(find.text('Brush'), findsOneWidget);
    expect(find.text('Layers'), findsOneWidget);
    expect(find.text('Export'), findsOneWidget);
  });
  test('adjustment matrix identity-ish', () {
    final m = adjustmentMatrix(0, 0, 0, 0);
    expect(m[0], closeTo(1, 0.001));
    expect(m[18], 1);
  });
}
