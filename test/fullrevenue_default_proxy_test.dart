// FullRevenue fork: configure() uses https://up.vocostar.com as the proxy unless the app set one first.
// Written by the fork pipeline (https://github.com/fullappio/fullrevenue/tree/main/scripts/forks, rules/purchases-flutter.json).
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('purchases_flutter');
  final log = <MethodCall>[];

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      log.add(call);
      return null;
    });
  });

  tearDown(log.clear);

  // The tests share Purchases' static state and run in this order.
  test('configure sets the default proxy before setupPurchases', () async {
    await Purchases.configure(PurchasesConfiguration('goog_test'));
    expect(log.map((c) => c.method).toList(), ['setProxyURLString', 'setupPurchases']);
    expect(log.first.arguments, {'proxyURLString': 'https://up.vocostar.com'});
    expect(Purchases.defaultProxyURL, 'https://up.vocostar.com');
  });

  test('every configure without an explicit proxy sends the default again', () async {
    await Purchases.configure(PurchasesConfiguration('goog_test'));
    expect(log.map((c) => c.method).toList(), ['setProxyURLString', 'setupPurchases']);
  });

  test('an explicit setProxyURL wins over the default', () async {
    await Purchases.setProxyURL('https://iap.example.com');
    await Purchases.configure(PurchasesConfiguration('goog_test'));
    expect(log.map((c) => c.method).toList(), ['setProxyURLString', 'setupPurchases']);
    expect(log.first.arguments, {'proxyURLString': 'https://iap.example.com'});
  });
}
