import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:protegey_sdk/src/client.dart';
import 'package:protegey_sdk/src/transactions.dart';
import 'package:protegey_sdk/src/types.dart';

const _successBody = {
  'transactionId': 'tx-uuid-1',
  'decision': 'CLEAR',
  'riskScore': 0,
  'alerts': [],
  'deviceAction': null,
};

TransactionInput _baseInput({String? visitorId, DeviceAttributes? deviceAttributes, DateTime? occurredAt}) {
  return TransactionInput(
    externalTransactionId: 'tx-1',
    externalCustomerId: 'cust-1',
    direction: TransactionDirection.debit,
    amount: 1000,
    transactionType: 'cashout',
    visitorId: visitorId,
    deviceAttributes: deviceAttributes,
    occurredAt: occurredAt,
  );
}

void main() {
  group('TransactionsModule.report', () {
    test('posts a faithful mapping of the input to /partner-api/transactions', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(_baseInput());

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['externalTransactionId'], 'tx-1');
      expect(body['externalCustomerId'], 'cust-1');
      expect(body['direction'], 'DEBIT');
      expect(body['amount'], 1000);
      expect(body['transactionType'], 'cashout');
    });

    test('defaults occurredAt to now when not provided', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(_baseInput());

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(DateTime.tryParse(body['occurredAt'] as String), isNotNull);
    });

    test('preserves a caller-supplied occurredAt instead of overriding it', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      final fixed = DateTime.utc(2026, 1, 1);
      await transactions.report(_baseInput(occurredAt: fixed));

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['occurredAt'], fixed.toIso8601String());
    });

    test('passes device-intelligence fields through when given', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(_baseInput(visitorId: 'v1', deviceAttributes: const DeviceAttributes(isRooted: true)));

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['visitorId'], 'v1');
      expect(body['deviceAttributes'], {'isRooted': true});
    });

    test('passes channel/counterpartyInstitutionCode/counterpartyCountry through when given', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(const TransactionInput(
        externalTransactionId: 'tx-1',
        externalCustomerId: 'cust-1',
        direction: TransactionDirection.debit,
        amount: 2000000,
        transactionType: 'wire',
        channel: TransactionChannel.online,
        counterpartyInstitutionCode: 'ECOBKTGTG',
        counterpartyCountry: 'SN',
      ));

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['channel'], 'online');
      expect(body['counterpartyInstitutionCode'], 'ECOBKTGTG');
      expect(body['counterpartyCountry'], 'SN');
    });

    test('passes lastPasswordChangeAt/lastEmailChangeAt/lastPhoneChangeAt through when given', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(TransactionInput(
        externalTransactionId: 'tx-1',
        externalCustomerId: 'cust-1',
        direction: TransactionDirection.debit,
        amount: 500000,
        transactionType: 'cashout',
        lastPasswordChangeAt: DateTime.utc(2026, 1, 15, 10),
        lastEmailChangeAt: DateTime.utc(2026, 1, 13, 12),
        lastPhoneChangeAt: DateTime.utc(2026, 1, 14, 8),
      ));

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['lastPasswordChangeAt'], DateTime.utc(2026, 1, 15, 10).toIso8601String());
      expect(body['lastEmailChangeAt'], DateTime.utc(2026, 1, 13, 12).toIso8601String());
      expect(body['lastPhoneChangeAt'], DateTime.utc(2026, 1, 14, 8).toIso8601String());
    });

    test('omits lastPasswordChangeAt/lastEmailChangeAt/lastPhoneChangeAt when not given', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(_baseInput());

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body.containsKey('lastPasswordChangeAt'), isFalse);
      expect(body.containsKey('lastEmailChangeAt'), isFalse);
      expect(body.containsKey('lastPhoneChangeAt'), isFalse);
    });

    test('passes accountBalanceBefore through when given, omits it otherwise', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(const TransactionInput(
        externalTransactionId: 'tx-1',
        externalCustomerId: 'cust-1',
        direction: TransactionDirection.debit,
        amount: 80000,
        transactionType: 'cashout',
        accountBalanceBefore: 100000,
      ));
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['accountBalanceBefore'], 100000);

      await transactions.report(_baseInput());
      final body2 = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body2.containsKey('accountBalanceBefore'), isFalse);
    });

    test('parses the location Protegey used, and null when there was none', () async {
      final withLocation = {
        ..._successBody,
        'location': {'latitude': 5.36, 'longitude': -4.008, 'accuracyMeters': 12, 'isMocked': true, 'gpsIpDistanceKm': 3, 'impliedTravelSpeedKmh': null, 'isNewGpsArea': true},
      };
      var body = withLocation;
      final mock = MockClient((_) async => http.Response(jsonEncode(body), 200));
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      final location = (await transactions.report(_baseInput())).location!;
      expect(location.latitude, 5.36);
      expect(location.accuracyMeters, 12);
      expect(location.isMocked, isTrue);
      expect(location.gpsIpDistanceKm, 3);
      expect(location.impliedTravelSpeedKmh, isNull);
      expect(location.isNewGpsArea, isTrue);

      body = {..._successBody, 'location': null};
      expect((await transactions.report(_baseInput())).location, isNull);
    });

    test('passes location through when given, omits it otherwise', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(const TransactionInput(
        externalTransactionId: 'tx-1',
        externalCustomerId: 'cust-1',
        direction: TransactionDirection.debit,
        amount: 1000,
        transactionType: 'cashout',
        location: DeviceLocation(latitude: 14.7167, longitude: -17.4677, isMocked: true),
      ));
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['location'], {'latitude': 14.7167, 'longitude': -17.4677, 'isMocked': true});

      await transactions.report(_baseInput());
      final body2 = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body2.containsKey('location'), isFalse);
    });

    test('passes customerName through when given, omits it otherwise', () async {
      http.Request? captured;
      final mock = MockClient((request) async {
        captured = request;
        return http.Response(jsonEncode(_successBody), 200);
      });
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      await transactions.report(const TransactionInput(
        externalTransactionId: 'tx-1',
        externalCustomerId: 'cust-1',
        customerName: 'Awa Diallo',
        direction: TransactionDirection.debit,
        amount: 80000,
        transactionType: 'cashout',
      ));
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['customerName'], 'Awa Diallo');

      await transactions.report(_baseInput());
      final body2 = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body2.containsKey('customerName'), isFalse);
    });

    test('parses the response into a ReportTransactionResult', () async {
      final mock = MockClient((request) async => http.Response(
            jsonEncode({
              'transactionId': 'tx-uuid-2',
              'decision': 'REVIEW',
              'riskScore': 35,
              'alerts': [
                {'id': 'alert-1', 'ruleCode': 'IND012-KYC1', 'status': 'open'}
              ],
              'deviceAction': 'HARD_CHALLENGE',
            }),
            200,
          ));
      final transactions = TransactionsModule(ProtegeyHttpClient('key', baseUrl: 'https://api.example.com', httpClient: mock));

      final result = await transactions.report(_baseInput());

      expect(result.transactionId, 'tx-uuid-2');
      expect(result.decision, 'REVIEW');
      expect(result.riskScore, 35);
      expect(result.alerts, hasLength(1));
      expect(result.deviceAction, DeviceAction.hardChallenge);
    });
  });

  test('TransactionInput sends the optional risk context only when given', () {
    final json = TransactionInput(
      externalTransactionId: 'tx',
      externalCustomerId: 'c',
      direction: TransactionDirection.debit,
      amount: 10,
      transactionType: 'bet',
      paymentInstrument: const PaymentInstrument(type: 'card', id: 'fp_1', holderMatchesCustomer: false, country: 'GH'),
      accountActivity: AccountActivity(failedLoginsLast24h: 3, lastPayoutDetailsChangeAt: DateTime.utc(2026, 12, 21, 9)),
      bet: const BetDetails(sport: 'football', odds: 2.5, status: 'placed'),
    ).toJson();

    expect(json['paymentInstrument'], {'type': 'card', 'id': 'fp_1', 'holderMatchesCustomer': false, 'country': 'GH'});
    expect(json['accountActivity'], {'lastPayoutDetailsChangeAt': '2026-12-21T09:00:00.000Z', 'failedLoginsLast24h': 3});
    expect(json['bet'], {'sport': 'football', 'odds': 2.5, 'status': 'placed'});
    expect(_baseInput().toJson().containsKey('paymentInstrument'), isFalse);
  });
}
