import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import 'client.dart';
import 'fingerprint.dart';
import 'types.dart';

const _uuid = Uuid();

/// A resume re-sends the last [DeviceModule.identify] only if it is at least this old. Protegey
/// links a transaction to the customer's last identify() of the past ~15 minutes, so a refresh
/// after 5 minutes away keeps the link without a request on every app switch.
const identifyRefreshAfter = Duration(minutes: 5);

/// Device/session intelligence.
class DeviceModule with WidgetsBindingObserver {
  final ProtegeyHttpClient _http;
  final DateTime Function() _now;

  _LastIdentify? _last;
  bool _observing = false;
  bool _refreshing = false;

  DeviceModule(this._http, {@visibleForTesting DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  /// Computes a device/session fingerprint (real, stable per-device on Android/iOS via
  /// device_info_plus) and reports it to Protegey.
  ///
  /// [visitorId] overrides the auto-computed fingerprint — useful on a platform
  /// device_info_plus doesn't cover, or if you already maintain your own stable device id.
  /// [phoneNumber] is never read off the device — pass your own customer's phone number if you
  /// already have it (the SDK stores it encrypted, never in the clear).
  /// [eventId] is your own idempotency key for this event — defaults to a fresh random id.
  /// [location] is the device's GPS position, if your app has it — see [DeviceLocation]. A
  /// transaction reported for the same customer within ~15 minutes reuses it.
  ///
  /// [refreshOnResume] (default true): when the app comes back to the foreground at least
  /// [identifyRefreshAfter] after this call, the SDK sends identify() again with the same
  /// customer, phone number, visitorId and attributes (not the location, which would be stale),
  /// so a transaction made long after app start still gets the device data. Silent, never throws.
  /// Call [stopRefreshOnResume] on logout. For a payment made after a long time in the foreground,
  /// still call identify() right before it.
  Future<IdentifyResult> identify({
    String? externalCustomerId,
    String? phoneNumber,
    String? visitorId,
    DeviceAttributes? deviceAttributes,
    String? eventId,
    DeviceLocation? location,
    bool refreshOnResume = true,
  }) async {
    final computed = visitorId != null
        ? (visitorId: visitorId, attributes: const DeviceAttributes())
        : await computeFingerprint();
    final attributes = (deviceAttributes ?? const DeviceAttributes()).mergeOver(computed.attributes);

    final response = await _http.post('/partner-api/device-events', {
      'eventId': eventId ?? _uuid.v4(),
      if (externalCustomerId != null) 'externalCustomerId': externalCustomerId,
      'visitorId': computed.visitorId,
      'deviceAttributes': attributes.toJson(),
      if (phoneNumber != null) 'phoneNumber': phoneNumber,
      if (location != null) 'location': location.toJson(),
    });

    if (refreshOnResume) {
      _last = _LastIdentify(externalCustomerId, phoneNumber, visitorId, deviceAttributes, _now());
      _observeLifecycle();
    } else {
      stopRefreshOnResume();
    }

    return IdentifyResult(
      recorded: response['recorded'] as bool? ?? false,
      action: deviceActionFromWire(response['action'] as String?),
      riskScore: (response['riskScore'] as num?)?.toInt(),
      visitorId: computed.visitorId,
    );
  }

  /// Stops the automatic identify() on app resume (e.g. when the customer logs out).
  void stopRefreshOnResume() {
    _last = null;
    if (!_observing) return;
    WidgetsBinding.instance.removeObserver(this);
    _observing = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refreshIfStale());
  }

  /// Re-sends the last identify() if it is at least [identifyRefreshAfter] old. Never throws.
  @visibleForTesting
  Future<void> refreshIfStale() async {
    final last = _last;
    if (last == null || _refreshing || _now().difference(last.at) < identifyRefreshAfter) return;
    _refreshing = true;
    try {
      await identify(
        externalCustomerId: last.externalCustomerId,
        phoneNumber: last.phoneNumber,
        visitorId: last.visitorId,
        deviceAttributes: last.deviceAttributes,
      );
    } catch (_) {
      // Best effort: the next resume or identify() call tries again.
    } finally {
      _refreshing = false;
    }
  }

  void _observeLifecycle() {
    if (_observing) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _observing = true;
    } catch (_) {
      // No Flutter binding (pure Dart use): identify() still works, just without the refresh.
    }
  }
}

class _LastIdentify {
  final String? externalCustomerId;
  final String? phoneNumber;
  final String? visitorId;
  final DeviceAttributes? deviceAttributes;
  final DateTime at;

  const _LastIdentify(this.externalCustomerId, this.phoneNumber, this.visitorId, this.deviceAttributes, this.at);
}
