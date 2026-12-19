import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:protegey_sdk/src/client.dart';
import 'package:protegey_sdk/src/device.dart';
import 'package:protegey_sdk/src/types.dart';

const _successBody = {'recorded': true, 'action': 'ALLOW', 'riskScore': 0};

void main() {
  group('DeviceModule.identify', () {
    test('uses the provided visitorId override instead of computing one', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      final result = await device.identify(visitorId: 'my-own-stable-id', externalCustomerId: 'cust-1');

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['visitorId'], 'my-own-stable-id');
      expect(body['externalCustomerId'], 'cust-1');
      expect(result.visitorId, 'my-own-stable-id');
    });

    test('falls back to computeFingerprint() when no visitorId override is given (random id on a non-Android/iOS test host)', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      final result = await device.identify();

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['visitorId'], isNotEmpty);
      expect(result.visitorId, body['visitorId']);
    });

    test('merges caller-supplied deviceAttributes on top of the computed ones', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await device.identify(visitorId: 'v1', deviceAttributes: const DeviceAttributes(isRooted: true));

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['deviceAttributes'], {'isRooted': true});
    });

    test('passes phoneNumber through untouched', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await device.identify(visitorId: 'v1', phoneNumber: '+22890000001');

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['phoneNumber'], '+22890000001');
    });

    test('uses the caller-supplied eventId when given', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await device.identify(visitorId: 'v1', eventId: 'my-idempotency-key');

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['eventId'], 'my-idempotency-key');
    });

    test('parses the backend action into the DeviceAction enum', () async {
      final mock = MockClient((request) async => http.Response(jsonEncode({'recorded': true, 'action': 'SOFT_CHALLENGE', 'riskScore': 15}), 200));
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      final result = await device.identify(visitorId: 'v1');

      expect(result.action, DeviceAction.softChallenge);
      expect(result.riskScore, 15);
      expect(result.recorded, isTrue);
    });

    test('sends caller-supplied hardware fields the SDK does not collect itself', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 201);
      });
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await device.identify(
        visitorId: 'v1',
        deviceAttributes: const DeviceAttributes(cpuCores: 8, totalMemoryMb: 4096, totalStorageMb: 65536, freeStorageMb: 1024),
      );

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(captured!.url.path, '/partner-api/device-events');
      expect(body['deviceAttributes'], {'cpuCores': 8, 'totalMemoryMb': 4096, 'totalStorageMb': 65536, 'freeStorageMb': 1024});
    });

    test('sends the location when given, and omits it otherwise', () async {
      final bodies = <Map<String, dynamic>>[];
      final mock = MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(jsonEncode(_successBody), 201);
      });
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await device.identify(
        visitorId: 'v1',
        location: DeviceLocation(latitude: 5.3599, longitude: -4.0083, accuracyMeters: 25, capturedAt: DateTime.utc(2026, 11, 26, 10), isMocked: false),
      );
      await device.identify(visitorId: 'v1');

      expect(bodies[0]['location'], {'latitude': 5.3599, 'longitude': -4.0083, 'accuracyMeters': 25.0, 'capturedAt': '2026-11-26T10:00:00.000Z', 'isMocked': false});
      expect(bodies[1].containsKey('location'), isFalse);
    });
  });

  group('DeviceModule refresh on resume', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    late List<Map<String, dynamic>> bodies;
    late DateTime now;
    DeviceModule make() {
      bodies = [];
      now = DateTime.utc(2026, 12, 19, 10);
      final mock = MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(jsonEncode(_successBody), 200);
      });
      return DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock), clock: () => now);
    }

    test('a resume re-sends the last identify only once it is 5 minutes old, without the location', () async {
      final device = make();
      await device.identify(
        visitorId: 'v1',
        externalCustomerId: 'cust-1',
        phoneNumber: '+237600000000',
        location: DeviceLocation(latitude: 4.05, longitude: 9.7, capturedAt: DateTime.utc(2026, 12, 19, 10)),
      );

      now = now.add(const Duration(minutes: 2));
      device.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(bodies, hasLength(1));

      now = now.add(const Duration(minutes: 4));
      await device.refreshIfStale();
      expect(bodies, hasLength(2));
      expect(bodies[1]['externalCustomerId'], 'cust-1');
      expect(bodies[1]['visitorId'], 'v1');
      expect(bodies[1]['phoneNumber'], '+237600000000');
      expect(bodies[1].containsKey('location'), isFalse);
      expect(bodies[1]['eventId'], isNot(bodies[0]['eventId']));

      // The refresh itself counts as the latest identify.
      now = now.add(const Duration(minutes: 1));
      await device.refreshIfStale();
      expect(bodies, hasLength(2));
      device.stopRefreshOnResume();
    });

    test('the resume event triggers the refresh', () async {
      final device = make();
      await device.identify(visitorId: 'v1', externalCustomerId: 'cust-1');
      now = now.add(const Duration(minutes: 20));
      device.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bodies, hasLength(2));
      device.stopRefreshOnResume();
    });

    test('refreshOnResume: false and stopRefreshOnResume() turn it off', () async {
      final device = make();
      await device.identify(visitorId: 'v1', externalCustomerId: 'cust-1', refreshOnResume: false);
      now = now.add(const Duration(minutes: 20));
      await device.refreshIfStale();
      expect(bodies, hasLength(1));

      await device.identify(visitorId: 'v1', externalCustomerId: 'cust-1');
      device.stopRefreshOnResume();
      now = now.add(const Duration(minutes: 20));
      await device.refreshIfStale();
      expect(bodies, hasLength(2));
    });

    test('a failed refresh never throws', () async {
      final mock = MockClient((request) async => http.Response('{"message":"down"}', 503));
      var now = DateTime.utc(2026, 12, 19, 10);
      final device = DeviceModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock), clock: () => now);
      await expectLater(device.identify(visitorId: 'v1', externalCustomerId: 'cust-1'), throwsA(anything));
      // Nothing remembered from a failed identify, so nothing to refresh either.
      now = now.add(const Duration(minutes: 20));
      await device.refreshIfStale();
    });
  });
}
