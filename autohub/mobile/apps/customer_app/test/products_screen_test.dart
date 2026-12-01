import 'package:autohub_core/autohub_core.dart';
import 'package:autohub_core/src/testing.dart';
import 'package:autohub_customer/features/parts/products_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> product(String id, String name) => {
      'id': id, 'name': name, 'brand': {'id': 1, 'name': 'Bosch'}, 'partNumber': 'X1', 'partType': 'oes',
      'mrpPaise': 180000, 'pricePaise': 149900, 'discountPercent': 16, 'thumbnailUrl': null, 'inStock': true,
      'fit': 'fits', 'deliveryEta': 'today', 'rating': {'avg': 0, 'count': 0},
      'vendor': {'id': 'v1', 'businessName': 'Shree Auto', 'distanceKm': 2.4},
    };

void main() {
  // Regression: the saved car arrives while the first search is still in flight. The list used to
  // get stuck on the spinner forever because the superseded request kept the "loading" flag set.
  testWidgets('a search started while another is in flight still shows results', (tester) async {
    final http = FakeAdapter()
      ..routes['GET /me/vehicles'] = ((_) => FakeReply(200, [
            {'id': 'veh1', 'modelName': 'Swift', 'manufactureYear': 2021, 'registrationNumber': 'MH12AB1234', 'isDefault': true},
          ], const {}, const Duration(milliseconds: 100)))
      ..routes['GET /products'] = ((req) => FakeReply(200, {
            'data': [product('p1', req.queryParameters['vehicleId'] == 'veh1' ? 'Front Brake Pad Set' : 'Generic part')],
            'nextCursor': null, 'hasMore': false,
          }, const {}, const Duration(milliseconds: 300)));
    final config = AppConfig.fixed('http://api.test/v1', 'customer');
    final tokens = MemoryTokenStore();
    final api = ApiClient(config: config, tokens: tokens, cache: MemoryResponseCache(), dio: Dio()..httpClientAdapter = http);

    await tester.pumpWidget(ProviderScope(
      overrides: [coreProvider.overrideWithValue(Core(config: config, api: api, session: SessionController(api, tokens)))],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ProductsScreen(),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 150));   // vehicles arrive → reload while first search pending
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Front Brake Pad Set'), findsOneWidget);   // the newer (vehicle-filtered) result wins
    expect(find.text('Generic part'), findsNothing);
    expect(http.calls.where((c) => c.path == '/products'), hasLength(2));
  });
}
