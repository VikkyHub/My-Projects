// Renders the customer app's main screens to PNG against a running API with demo data.
//   TZ=Asia/Kolkata SCREENSHOT_API=http://localhost:3000/v1 SCREENSHOT_OUT=/tmp/shots flutter test test/screenshots/customer_screens_test.dart
import 'dart:io';

import 'package:autohub_core/autohub_core.dart';
import 'package:autohub_customer/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'shots.dart';

const brakePads = 'd0000000-0000-4000-8000-000000000101';
const shree = 'd0000000-0000-4000-8000-0000000000b1';

void main() {
  testWidgets('customer app screens', (tester) async {
    HttpOverrides.global = null; // real HTTP to the local API and image server
    await loadFonts();
    phone(tester);

    final config = AppConfig.fixed(apiUrl!, 'customer');
    final tokens = MemoryTokenStore();
    final api = ApiClient(config: config, tokens: tokens, cache: MemoryResponseCache());
    final session = SessionController(api, tokens);
    await tester.runAsync(session.restore);

    await tester.pumpWidget(RepaintBoundary(
      key: rootKey,
      child: ProviderScope(
        overrides: [coreProvider.overrideWithValue(Core(config: config, api: api, session: session))],
        child: const CustomerApp(),
      ),
    ));
    await settle(tester);
    await shot(tester, '01-login');

    await tester.enterText(find.byKey(const Key('phone')), '9000000001');
    await tester.tap(find.byKey(const Key('send-otp')));
    await settle(tester);
    await shot(tester, '02-login-otp');

    await tester.tap(find.byType(ActionChip)); // "Test mode code: …"
    await settle(tester, rounds: 25);
    await shot(tester, '03-parts-for-my-swift');

    GoRouter router() => GoRouter.of(tester.element(find.byType(Scaffold).last));

    await tester.enterText(find.byType(TextField).first, 'brake');
    await tester.pump(const Duration(milliseconds: 400)); // search debounce
    await shot(tester, '04-search-brake');

    router().push('/products/$brakePads');
    await shot(tester, '05-product-detail');
    router().pop();
    await settle(tester);

    router().go('/services');
    await shot(tester, '06-nearby-service-centres');

    router().push('/shops/$shree/book?name=${Uri.encodeComponent('Shree Auto Parts & Service')}');
    await settle(tester, rounds: 20);
    await tester.tap(find.text('Basic Service (Hatchback / Sedan)'));
    await tester.tap(find.text('Suspension Noise Inspection'));
    await tester.pump();
    await shot(tester, '07-book-choose-services');

    final tomorrow = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30, days: 1));
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    await tester.tap(find.text('${days[tomorrow.weekday - 1]} ${tomorrow.day}'));
    await settle(tester);
    // Slot chips sit below the fold of a lazily built list: scroll until they're built and visible.
    await tester.scrollUntilVisible(find.text('11:30'), 300,
        scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
    await tester.tap(find.text('11:30'));
    await tester.pump();
    await shot(tester, '08-book-pick-slot');
    router().pop();
    await settle(tester);

    final prep = Platform.environment['SCREENSHOT_ESTIMATE_BOOKING'];
    if (prep != null) {
      router().push('/bookings/$prep');
      await shot(tester, '09-booking-estimate');
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await shot(tester, '10-booking-estimate-totals');
      router().pop();
      await settle(tester);
    }

    router().go('/bookings');
    await shot(tester, '11-my-bookings');

    await tester.runAsync(() => session.setLanguage('hi'));
    router().go('/parts');
    await shot(tester, '12-parts-hindi');
    await tester.runAsync(() => session.setLanguage('mr'));
    router().go('/services');
    await shot(tester, '13-services-marathi');

    await tester.pumpWidget(const SizedBox()); // dispose screens and their timers
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await tester.pump(const Duration(minutes: 1)); // let in-flight request timeouts expire
  }, skip: apiUrl == null);
}
