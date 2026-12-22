/// Mirrors the backend's DeviceAttributesDto — a closed, all-optional list.
class DeviceAttributes {
  final String? platform;
  final String? osVersion;
  final String? deviceModel;
  final String? userAgent;
  final int? screenWidth;
  final int? screenHeight;
  final String? timezone;
  final String? language;
  final String? appVersion;
  final bool? isRooted;
  final bool? isEmulator;

  // ── Tier 1/2 enrichment (2026-09-23) — see fingerprint.dart for exactly which plugin backs
  // each field and why cpuCores/totalMemory/storage were deliberately left out for now (no
  // already-adopted plugin exposes them without pulling in an extra, less-maintained package).
  final String? manufacturer;

  /// Often fractional on real devices (e.g. 2.625, 3.5) — never assume an integer.
  final double? devicePixelRatio;

  /// "wifi" | "cellular" | "ethernet" | "vpn" | "unknown" per the backend docs (not enforced
  /// server-side) — from connectivity_plus, which can also report "none" when offline.
  final String? connectionType;

  /// True only when connectivity_plus itself reports the active transport as VPN — not a guess.
  final bool? isVpnActive;

  /// 0-100, from battery_plus.
  final int? batteryLevel;
  final bool? isCharging;

  // Accepted by the backend but never auto-collected by this SDK (no already-adopted plugin
  // exposes them — see fingerprint.dart). Pass them yourself via `deviceAttributes` if you have them.
  final int? cpuCores;
  final int? totalMemoryMb;
  final int? totalStorageMb;
  final int? freeStorageMb;

  const DeviceAttributes({
    this.platform,
    this.osVersion,
    this.deviceModel,
    this.userAgent,
    this.screenWidth,
    this.screenHeight,
    this.timezone,
    this.language,
    this.appVersion,
    this.isRooted,
    this.isEmulator,
    this.manufacturer,
    this.devicePixelRatio,
    this.connectionType,
    this.isVpnActive,
    this.batteryLevel,
    this.isCharging,
    this.cpuCores,
    this.totalMemoryMb,
    this.totalStorageMb,
    this.freeStorageMb,
  });

  DeviceAttributes mergeOver(DeviceAttributes base) {
    return DeviceAttributes(
      platform: platform ?? base.platform,
      osVersion: osVersion ?? base.osVersion,
      deviceModel: deviceModel ?? base.deviceModel,
      userAgent: userAgent ?? base.userAgent,
      screenWidth: screenWidth ?? base.screenWidth,
      screenHeight: screenHeight ?? base.screenHeight,
      timezone: timezone ?? base.timezone,
      language: language ?? base.language,
      appVersion: appVersion ?? base.appVersion,
      isRooted: isRooted ?? base.isRooted,
      isEmulator: isEmulator ?? base.isEmulator,
      manufacturer: manufacturer ?? base.manufacturer,
      devicePixelRatio: devicePixelRatio ?? base.devicePixelRatio,
      connectionType: connectionType ?? base.connectionType,
      isVpnActive: isVpnActive ?? base.isVpnActive,
      batteryLevel: batteryLevel ?? base.batteryLevel,
      isCharging: isCharging ?? base.isCharging,
      cpuCores: cpuCores ?? base.cpuCores,
      totalMemoryMb: totalMemoryMb ?? base.totalMemoryMb,
      totalStorageMb: totalStorageMb ?? base.totalStorageMb,
      freeStorageMb: freeStorageMb ?? base.freeStorageMb,
    );
  }

  Map<String, dynamic> toJson() => {
        if (platform != null) 'platform': platform,
        if (osVersion != null) 'osVersion': osVersion,
        if (deviceModel != null) 'deviceModel': deviceModel,
        if (userAgent != null) 'userAgent': userAgent,
        if (screenWidth != null) 'screenWidth': screenWidth,
        if (screenHeight != null) 'screenHeight': screenHeight,
        if (timezone != null) 'timezone': timezone,
        if (language != null) 'language': language,
        if (appVersion != null) 'appVersion': appVersion,
        if (isRooted != null) 'isRooted': isRooted,
        if (isEmulator != null) 'isEmulator': isEmulator,
        if (manufacturer != null) 'manufacturer': manufacturer,
        if (devicePixelRatio != null) 'devicePixelRatio': devicePixelRatio,
        if (connectionType != null) 'connectionType': connectionType,
        if (isVpnActive != null) 'isVpnActive': isVpnActive,
        if (batteryLevel != null) 'batteryLevel': batteryLevel,
        if (isCharging != null) 'isCharging': isCharging,
        if (cpuCores != null) 'cpuCores': cpuCores,
        if (totalMemoryMb != null) 'totalMemoryMb': totalMemoryMb,
        if (totalStorageMb != null) 'totalStorageMb': totalStorageMb,
        if (freeStorageMb != null) 'freeStorageMb': freeStorageMb,
      };
}

/// The device's GPS position, as your app read it. The SDK never reads it itself, so it never
/// needs a location permission: get it from the optional `protegey_sdk_location` package, or from
/// your own location code. Protegey stores it rounded to about 100 m and erases it after 12 months.
class DeviceLocation {
  final double latitude;
  final double longitude;

  /// Accuracy radius reported by the OS, in meters.
  final double? accuracyMeters;

  /// When the OS took this position — a cached position can be minutes old.
  final DateTime? capturedAt;

  /// The OS reports a mock-location provider (Android only; always false on iOS).
  final bool? isMocked;

  const DeviceLocation({required this.latitude, required this.longitude, this.accuracyMeters, this.capturedAt, this.isMocked});

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        if (accuracyMeters != null) 'accuracyMeters': accuracyMeters,
        if (capturedAt != null) 'capturedAt': capturedAt!.toUtc().toIso8601String(),
        if (isMocked != null) 'isMocked': isMocked,
      };
}

enum DeviceAction { allow, softChallenge, hardChallenge, block }

/// Every status/decision/action-like field on partner-api moved to UPPER_SNAKE_CASE on
/// 2026-11-14 (backend commit f2b2375 and follow-ups) — this now expects 'ALLOW',
/// 'SOFT_CHALLENGE', 'HARD_CHALLENGE', 'BLOCK' on the wire, matching both the standalone
/// device-events response and the deviceAction field embedded in a transaction response.
DeviceAction? deviceActionFromWire(String? value) {
  switch (value) {
    case 'ALLOW':
      return DeviceAction.allow;
    case 'SOFT_CHALLENGE':
      return DeviceAction.softChallenge;
    case 'HARD_CHALLENGE':
      return DeviceAction.hardChallenge;
    case 'BLOCK':
      return DeviceAction.block;
    default:
      return null;
  }
}

class IdentifyResult {
  final bool recorded;
  final DeviceAction? action;
  final int? riskScore;

  /// The fingerprint the SDK computed (or the one you passed in) — save it if you want to correlate later.
  final String visitorId;

  const IdentifyResult({
    required this.recorded,
    required this.action,
    required this.riskScore,
    required this.visitorId,
  });
}

enum TransactionDirection { debit, credit }

extension on TransactionDirection {
  String get wireValue => this == TransactionDirection.debit ? 'DEBIT' : 'CREDIT';
}

/// How the transaction was initiated — lets a Pan Studio rule distinguish e.g. a USSD cash-out
/// from an API-initiated transfer. Omit if not meaningful for your integration.
enum TransactionChannel { branch, atm, pos, online, mobileApp, ussd, agent, api, callCenter }

/// Wire value of a [TransactionChannel] as the backend's request DTOs accept it (lower snake case,
/// e.g. 'mobile_app'). Responses echo the channel back UPPER_SNAKE_CASE ('MOBILE_APP').
extension TransactionChannelWire on TransactionChannel {
  String get wireValue => switch (this) {
        TransactionChannel.branch => 'branch',
        TransactionChannel.atm => 'atm',
        TransactionChannel.pos => 'pos',
        TransactionChannel.online => 'online',
        TransactionChannel.mobileApp => 'mobile_app',
        TransactionChannel.ussd => 'ussd',
        TransactionChannel.agent => 'agent',
        TransactionChannel.api => 'api',
        TransactionChannel.callCenter => 'call_center',
      };
}

/// Mirrors the backend's `CustomerSegment` enum (monitoring/enums/customer-segment.enum.ts) —
/// used by Pan Studio rules to apply different thresholds per customer tier.
enum CustomerSegment { kyc1, kyc2, agent, superAgent, merchant, corporate }

extension on CustomerSegment {
  String get wireValue => switch (this) {
        CustomerSegment.kyc1 => 'KYC1',
        CustomerSegment.kyc2 => 'KYC2',
        CustomerSegment.agent => 'AGENT',
        CustomerSegment.superAgent => 'SUPER_AGENT',
        CustomerSegment.merchant => 'MERCHANT',
        CustomerSegment.corporate => 'CORPORATE',
      };
}

class TransactionInput {
  final String externalTransactionId;
  final String externalCustomerId;

  /// The customer's display name, as you know it — self-declared, never verified by Protegey
  /// (same trust model as [isPep]). Shows up directly in the Pan Studio transactions table. Omit
  /// to reuse whatever name you sent on a previous transaction for this customer — once sent,
  /// it's remembered and keeps showing on their later transactions too.
  final String? customerName;
  final TransactionDirection direction;
  final num amount;
  final String? currency;
  final String transactionType;
  final String? counterpartyExternalId;

  /// How this transaction was initiated — see [TransactionChannel].
  final TransactionChannel? channel;

  /// SWIFT/BIC or a local bank/MNO code for the counterparty's institution — bank-wire and
  /// cross-institution mobile-money scenarios. Free-form: no single format fits every network.
  final String? counterpartyInstitutionCode;

  /// The counterparty's country (ISO 3166-1 recommended, not enforced) — compare against your
  /// customer's own [country] in a Pan Studio rule to flag cross-border activity.
  final String? counterpartyCountry;
  final bool? isCash;

  /// Defaults to now if omitted.
  final DateTime? occurredAt;

  /// This customer's segment/tier — see [CustomerSegment].
  final CustomerSegment? segment;
  final String? country;
  final bool? isPep;

  /// Same device-intelligence fields as [ProtegeyDevice.identify] — pass them here too and
  /// Protegey folds the device signal into this transaction's own decision automatically.
  final String? visitorId;
  final DeviceAttributes? deviceAttributes;
  final String? devicePhoneNumber;

  /// The device's GPS position, if your app has it — see [DeviceLocation]. Omit to let Protegey
  /// reuse the one sent with this customer's last [DeviceModule.identify] (~15 minutes).
  final DeviceLocation? location;

  /// When this customer's login password was last changed, if you track it — lets a Pan Studio
  /// rule flag a large transaction shortly after a credential change (a classic account-takeover
  /// pattern). Omit if unknown; the corresponding rule field then simply never fires — Protegey
  /// never guesses this.
  final DateTime? lastPasswordChangeAt;

  /// Same idea as [lastPasswordChangeAt], for the account's registered email address.
  final DateTime? lastEmailChangeAt;

  /// Same idea as [lastPasswordChangeAt], for the account's registered phone number — also
  /// covers a SIM swap for telcos, which is the same signal from your point of view.
  final DateTime? lastPhoneChangeAt;

  /// The account's balance immediately before this transaction, if you track it — lets a Pan
  /// Studio rule flag a withdrawal/transfer that drains most of the balance (a classic mule-
  /// account/account-drain signal). Only meaningful for a DEBIT. Omit if unknown.
  final num? accountBalanceBefore;

  /// Optional risk context — the card / wallet / bank account the money moved with. A rule on a
  /// field you never send simply never fires.
  final PaymentInstrument? paymentInstrument;

  /// Optional risk context — what happened on the customer's account around this transaction.
  final AccountActivity? accountActivity;

  /// Optional, betting only — the bet this transaction is (or pays out).
  final BetDetails? bet;

  const TransactionInput({
    required this.externalTransactionId,
    required this.externalCustomerId,
    this.customerName,
    required this.direction,
    required this.amount,
    this.currency,
    required this.transactionType,
    this.counterpartyExternalId,
    this.channel,
    this.counterpartyInstitutionCode,
    this.counterpartyCountry,
    this.isCash,
    this.occurredAt,
    this.segment,
    this.country,
    this.isPep,
    this.visitorId,
    this.deviceAttributes,
    this.devicePhoneNumber,
    this.location,
    this.lastPasswordChangeAt,
    this.lastEmailChangeAt,
    this.lastPhoneChangeAt,
    this.accountBalanceBefore,
    this.paymentInstrument,
    this.accountActivity,
    this.bet,
  });

  Map<String, dynamic> toJson() => {
        'externalTransactionId': externalTransactionId,
        'externalCustomerId': externalCustomerId,
        if (customerName != null) 'customerName': customerName,
        'direction': direction.wireValue,
        'amount': amount,
        if (currency != null) 'currency': currency,
        'transactionType': transactionType,
        if (counterpartyExternalId != null) 'counterpartyExternalId': counterpartyExternalId,
        if (channel != null) 'channel': channel!.wireValue,
        if (counterpartyInstitutionCode != null) 'counterpartyInstitutionCode': counterpartyInstitutionCode,
        if (counterpartyCountry != null) 'counterpartyCountry': counterpartyCountry,
        if (isCash != null) 'isCash': isCash,
        'occurredAt': (occurredAt ?? DateTime.now().toUtc()).toIso8601String(),
        if (segment != null) 'segment': segment!.wireValue,
        if (country != null) 'country': country,
        if (isPep != null) 'isPep': isPep,
        if (visitorId != null) 'visitorId': visitorId,
        if (deviceAttributes != null) 'deviceAttributes': deviceAttributes!.toJson(),
        if (devicePhoneNumber != null) 'devicePhoneNumber': devicePhoneNumber,
        if (location != null) 'location': location!.toJson(),
        if (lastPasswordChangeAt != null) 'lastPasswordChangeAt': lastPasswordChangeAt!.toUtc().toIso8601String(),
        if (lastEmailChangeAt != null) 'lastEmailChangeAt': lastEmailChangeAt!.toUtc().toIso8601String(),
        if (lastPhoneChangeAt != null) 'lastPhoneChangeAt': lastPhoneChangeAt!.toUtc().toIso8601String(),
        if (accountBalanceBefore != null) 'accountBalanceBefore': accountBalanceBefore,
        if (paymentInstrument != null) 'paymentInstrument': paymentInstrument!.toJson(),
        if (accountActivity != null) 'accountActivity': accountActivity!.toJson(),
        if (bet != null) 'bet': bet!.toJson(),
      };
}

/// The instrument the money moved with. Every field optional.
class PaymentInstrument {
  /// card, mobile_money, bank_transfer, e_wallet, voucher, crypto… — free text, max 32.
  final String? type;

  /// A stable identifier of the instrument on YOUR side (card fingerprint/token, wallet or account
  /// number), max 128. Hashed on receipt, never stored as sent — it only lets Protegey recognise
  /// the same instrument again.
  final String? id;

  /// false when the name on the instrument is not your customer's (third-party card, someone
  /// else's wallet). Leave null when you don't know.
  final bool? holderMatchesCustomer;

  /// Country that issued the instrument (card BIN country, wallet operator country) — ISO 3166-1 alpha-2.
  final String? country;

  const PaymentInstrument({this.type, this.id, this.holderMatchesCustomer, this.country});

  Map<String, dynamic> toJson() => {
        if (type != null) 'type': type,
        if (id != null) 'id': id,
        if (holderMatchesCustomer != null) 'holderMatchesCustomer': holderMatchesCustomer,
        if (country != null) 'country': country,
      };
}

/// Account events around the transaction, as your systems saw them. Every field optional.
class AccountActivity {
  final DateTime? lastAddressChangeAt;

  /// Last change of where the customer withdraws to (payout account, beneficiary wallet).
  final DateTime? lastPayoutDetailsChangeAt;
  final int? failedLoginsLast24h;
  final int? failedPaymentsLast24h;

  /// Requests to raise a deposit/spending limit over the last 30 days.
  final int? limitIncreaseRequestsLast30d;

  /// The customer is self-excluded or in a cooling-off period (responsible gaming).
  final bool? selfExcluded;

  const AccountActivity({
    this.lastAddressChangeAt,
    this.lastPayoutDetailsChangeAt,
    this.failedLoginsLast24h,
    this.failedPaymentsLast24h,
    this.limitIncreaseRequestsLast30d,
    this.selfExcluded,
  });

  Map<String, dynamic> toJson() => {
        if (lastAddressChangeAt != null) 'lastAddressChangeAt': lastAddressChangeAt!.toUtc().toIso8601String(),
        if (lastPayoutDetailsChangeAt != null) 'lastPayoutDetailsChangeAt': lastPayoutDetailsChangeAt!.toUtc().toIso8601String(),
        if (failedLoginsLast24h != null) 'failedLoginsLast24h': failedLoginsLast24h,
        if (failedPaymentsLast24h != null) 'failedPaymentsLast24h': failedPaymentsLast24h,
        if (limitIncreaseRequestsLast30d != null) 'limitIncreaseRequestsLast30d': limitIncreaseRequestsLast30d,
        if (selfExcluded != null) 'selfExcluded': selfExcluded,
      };
}

/// Betting only. Every field optional.
class BetDetails {
  /// football, basketball, tennis, virtual, casino… — free text, max 32.
  final String? sport;

  /// match_result, over_under, correct_score, handicap, live… — free text, max 32.
  final String? marketType;

  /// Decimal odds, at least 1 (2.50 = stake × 2.5 if won).
  final num? odds;

  /// placed, won, lost, void, cashed_out, refunded — free text, max 32.
  final String? status;

  /// When the event starts — a bet placed after it is an in-play bet.
  final DateTime? eventStartAt;

  const BetDetails({this.sport, this.marketType, this.odds, this.status, this.eventStartAt});

  Map<String, dynamic> toJson() => {
        if (sport != null) 'sport': sport,
        if (marketType != null) 'marketType': marketType,
        if (odds != null) 'odds': odds,
        if (status != null) 'status': status,
        if (eventStartAt != null) 'eventStartAt': eventStartAt!.toUtc().toIso8601String(),
      };
}

class ReportTransactionResult {
  final String transactionId;

  /// 'CLEAR' | 'REVIEW' | 'BLOCKED'. If rule evaluation times out (3 s fail-safe) the backend
  /// answers 'REVIEW' with riskScore 50.
  final String decision;

  /// 0-100.
  final int riskScore;

  /// Raw alert objects as returned by the backend (`status` e.g. 'OPEN', `decisionVerdict`
  /// 'BLOCK' | 'STEP_UP' | 'ESCALATE' | 'ALERT' | null) — left untyped on purpose, since triaging
  /// alerts is a server-side job.
  final List<Map<String, dynamic>> alerts;
  final DeviceAction? deviceAction;

  /// The GPS position this transaction was scored with, or `null` when it had none.
  final TransactionLocation? location;

  const ReportTransactionResult({
    required this.transactionId,
    required this.decision,
    required this.riskScore,
    required this.alerts,
    required this.deviceAction,
    this.location,
  });

  factory ReportTransactionResult.fromJson(Map<String, dynamic> json) {
    final location = json['location'];
    return ReportTransactionResult(
      transactionId: json['transactionId'] as String,
      decision: json['decision'] as String,
      riskScore: (json['riskScore'] as num).toInt(),
      alerts: (json['alerts'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>(),
      deviceAction: deviceActionFromWire(json['deviceAction'] as String?),
      location: location is Map<String, dynamic> ? TransactionLocation.fromJson(location) : null,
    );
  }
}

/// The GPS position Protegey used for a transaction — the one sent with it, or the one from a
/// `device.identify(location:)` of the same customer in the previous 15 minutes — and the signals
/// derived from it.
class TransactionLocation {
  /// Rounded to about 100 m (3 decimals); `null` once erased after 12 months.
  final double? latitude;
  final double? longitude;
  final int? accuracyMeters;

  /// The device reported a fake-GPS (mock location) provider.
  final bool isMocked;

  /// Distance between the GPS position and the IP address position.
  final int? gpsIpDistanceKm;

  /// Speed needed to come from this customer's previous GPS position.
  final int? impliedTravelSpeedKmh;

  /// No GPS-located transaction of this customer within 50 km over the last 90 days.
  final bool? isNewGpsArea;

  const TransactionLocation({
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    required this.isMocked,
    this.gpsIpDistanceKm,
    this.impliedTravelSpeedKmh,
    this.isNewGpsArea,
  });

  factory TransactionLocation.fromJson(Map<String, dynamic> json) => TransactionLocation(
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        accuracyMeters: (json['accuracyMeters'] as num?)?.toInt(),
        isMocked: json['isMocked'] as bool? ?? false,
        gpsIpDistanceKm: (json['gpsIpDistanceKm'] as num?)?.toInt(),
        impliedTravelSpeedKmh: (json['impliedTravelSpeedKmh'] as num?)?.toInt(),
        isNewGpsArea: json['isNewGpsArea'] as bool?,
      );
}

/// A page of results — the partner API's `{ data, total, page, limit, totalPages }` envelope.
class ProtegeyPage<T> {
  final List<T> data;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const ProtegeyPage({required this.data, required this.total, required this.page, required this.limit, required this.totalPages});

  factory ProtegeyPage.fromJson(Map<String, dynamic> json, T Function(Map<String, dynamic>) parse) {
    return ProtegeyPage(
      data: (json['data'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>().map(parse).toList(),
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 20,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Thrown for any non-2xx response from the Protegey API.
class ProtegeyApiException implements Exception {
  final int status;
  final String message;

  /// Machine-readable code when the backend sends one — currently 'PARTNER_SUSPENDED' or
  /// 'PARTNER_CONTRACT_REQUIRED' (both 403, mutating calls only). Null otherwise.
  final String? errorCode;

  const ProtegeyApiException(this.status, this.message, {this.errorCode});

  @override
  String toString() => 'ProtegeyApiException($status${errorCode != null ? ', $errorCode' : ''}): $message';
}
