import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:skycast/main.dart';
import 'package:skycast/widgets/floating_tab_bar.dart';

void main() {
  testWidgets('Uygulama açılır ve sekmeler arasında gezinilebilir', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    // Testlerde ağ istekleri başarısız olur; uygulama örnek veriye düşmeli.
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(FloatingTabBar), findsOneWidget);
    expect(find.text('Bugün'), findsWidgets);

    for (final label in ['Tahmin', 'Konumlar', 'Detaylar', 'Ayarlar']) {
      await tester.tap(find.text(label).last);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    }

    // Ayarlar: koyu tema seçilince uygulama koyu temaya geçer.
    expect(find.text('Uygulama teması'), findsOneWidget);
    await tester.tap(find.text('Koyu'));
    await tester.pump(const Duration(seconds: 1));
    expect(
      Theme.of(tester.element(find.text('Uygulama teması'))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);

    // flutter_animate gecikme zamanlayıcılarının tamamlanmasını bekle.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
