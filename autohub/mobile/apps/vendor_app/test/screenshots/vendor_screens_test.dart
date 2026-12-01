// Renders the partner (vendor) app's main screens to PNG against a running API with demo data.
//   TZ=Asia/Kolkata SCREENSHOT_API=http://localhost:3000/v1 SCREENSHOT_OUT=/tmp/shots \
//   SCREENSHOT_ESTIMATE_BOOKING=<id> SCREENSHOT_REQUESTED_BOOKING=<id> flutter test test/screenshots/vendor_screens_test.dart
import 'dart:io';

import 'package:autohub_core/autohub_core.dart';
import 'package:autohub_vendor/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'shots.dart';

void main() {
  testWidgets('partner app screens', (tester) async {
    HttpOverrides.global = null;
    await loadFonts();
    phone(tester);

    final config = AppConfig.fixed(apiUrl!, 'vendor');
    final tokens = MemoryTokenStore();
    final api = ApiClient(config: config, tokens: tokens, cache: MemoryResponseCache());
    final session = SessionController(api, tokens);
    await tester.runAsync(session.restore);

    await tester.pumpWidget(RepaintBoundary(
      key: rootKey,
      child: ProviderScope(
        overrides: [coreProvider.overrideWithValue(Core(config: config, api: api, session: session))],
        child: const VendorApp(),
      ),
    ));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('phone')), '9000000002');
    await tester.tap(find.byKey(const Key('send-otp')));
    await settle(tester);
    await shot(tester, '21-partner-login');
    await tester.tap(find.byType(ActionChip));
    await settle(tester, rounds: 25);
    await shot(tester, '22-partner-dashboard');
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await shot(tester, '23-partner-dashboard-chart');

    GoRouter router() => GoRouter.of(tester.element(find.byType(Scaffold).last));
    final requested = Platform.environment['SCREENSHOT_REQUESTED_BOOKING'];
    if (requested != null) {
      router().push('/bookings/$requested');
      await shot(tester, '24-partner-new-booking');
      router().pop();
      await settle(tester);
    }
    final estimate = Platform.environment['SCREENSHOT_ESTIMATE_BOOKING'];
    if (estimate != null) {
      router().push('/bookings/$estimate');
      await shot(tester, '25-partner-job-card');
      await tester.tap(find.text('Send estimate'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).at(0), 'Rear brake shoes');
      await tester.enterText(find.byType(TextField).at(1), '1,250');
      await tester.pump();
      await shot(tester, '26-partner-estimate-builder');
    }

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await tester.pump(const Duration(minutes: 1));
  }, skip: apiUrl == null);
}
