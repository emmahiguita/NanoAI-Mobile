import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'runtime_channels.dart';

/// Notificaciones locales, DurableInbox y puerta de automatización en
/// segundo plano (`com.nanoai/notifications`, `com.nanoai/automation_background`).
mixin RuntimeNotificationsMixin on RuntimeChannelSupport {
  static const _notifications = MethodChannel(
    NanoRuntimeChannels.notifications,
  );
  static const _automationBackground = MethodChannel(
    'com.nanoai/automation_background',
  );
  static const _automationConfirmationEvents = EventChannel(
    'com.nanoai/automation_confirmation_events',
  );
  static const _notificationEvents = EventChannel(
    'com.nanoai/notification_events',
  );
  static const _notificationHistoryEvents = EventChannel(
    'com.nanoai/notification_history_events',
  );

  static bool get _isDesktop =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS;

  // El bridge nativo admite un único EventSink por engine; fan-out en Dart.
  static final Stream<Map<dynamic, dynamic>> _notificationEventStream = _isDesktop
      ? const Stream<Map<dynamic, dynamic>>.empty()
      : _notificationEvents.receiveBroadcastStream().map(
          (e) => Map<dynamic, dynamic>.from(e as Map),
        );

  Future<Map<dynamic, dynamic>> notificationStatus() => _isDesktop
      ? Future.value(const {'enabled': false, 'desktop': true})
      : invokeMapOrEmpty(_notifications, 'status');

  Future<bool> requestNotificationAccess() =>
      _isDesktop ? Future.value(false) : invokeBool(_notifications, 'requestAccess');

  Future<List<dynamic>> listActiveNotifications({int limit = 30}) => _isDesktop
      ? Future.value(const [])
      : invokeListOrEmpty(_notifications, 'list', {'limit': limit.clamp(1, 100)});

  Future<bool> showAutomationConfirmation() => _isDesktop
      ? Future.value(false)
      : invokeBool(_notifications, 'showAutomationConfirmation');

  Future<void> dismissAutomationConfirmation() async {
    if (_isDesktop) return;
    try {
      await _notifications.invokeMethod<void>('dismissAutomationConfirmation');
    } catch (e) {
      debugPrint('[runtime] dismissAutomationConfirmation error: $e');
    }
  }

  Stream<String> get automationConfirmationActions => _isDesktop
      ? const Stream<String>.empty()
      : _automationConfirmationEvents
            .receiveBroadcastStream()
            .where((event) => event is String)
            .cast<String>();

  Stream<Map<dynamic, dynamic>> get notificationEvents =>
      _notificationEventStream;

  Stream<int> get notificationHistoryEvents => _isDesktop
      ? const Stream<int>.empty()
      : _notificationHistoryEvents
            .receiveBroadcastStream()
            .where((event) => event is int)
            .cast<int>();

  Future<void> completeNotificationEvent(Map<dynamic, dynamic> event) async {
    if (_isDesktop) return;
    final eventId = event['inboxEventId'] ?? event['eventId'];
    final ok = await _notifications
        .invokeMethod<bool>('completeEvent', {
          if (eventId != null) 'eventId': eventId,
          'package': event['package'],
          'key': event['key'],
          'postTime': event['postTime'],
        })
        .timeout(const Duration(seconds: 10));
    if (ok != true) throw StateError('Notification completion rejected');
  }

  Future<List<Map<dynamic, dynamic>>> claimInbox({
    int limit = 30,
    int staleClaimMs = 30000,
  }) async {
    if (_isDesktop) return const [];
    try {
      final raw = await _notifications.invokeMethod<List<dynamic>>(
        'claimInbox',
        {'limit': limit, 'staleClaimMs': staleClaimMs},
      );
      if (raw == null) return const [];
      return raw.whereType<Map>().map(Map<dynamic, dynamic>.from).toList();
    } catch (e) {
      debugPrint('[runtime] claimInbox error: $e');
      return const [];
    }
  }

  Future<int> cleanupInbox({int maxAgeMs = 86400000}) async {
    if (_isDesktop) return 0;
    try {
      return await _notifications.invokeMethod<int>('cleanupInbox', {
            'maxAgeMs': maxAgeMs,
          }) ??
          0;
    } catch (e) {
      debugPrint('[runtime] cleanupInbox error: $e');
      return 0;
    }
  }

  Future<List<Map<dynamic, dynamic>>> listNotifications({
    int limit = 30,
  }) async {
    if (_isDesktop) return const [];
    try {
      final raw = await _notifications.invokeMethod<List<dynamic>>('list', {
        'limit': limit,
      });
      if (raw == null) return const [];
      return raw.whereType<Map>().map(Map<dynamic, dynamic>.from).toList();
    } catch (e) {
      debugPrint('[runtime] listNotifications error: $e');
      return const [];
    }
  }

  Future<Map<dynamic, dynamic>> replyToNotification({
    required String key,
    required String text,
    required bool confirmed,
    int? actionIndex,
    String? remoteInputKey,
    String? contextFingerprint,
    int? postTime,
  }) async {
    if (_isDesktop) {
      return const {'ok': false, 'code': 'DESKTOP_UNSUPPORTED'};
    }
    if (!confirmed) {
      return const {'ok': false, 'code': 'CONFIRMATION_REQUIRED'};
    }
    try {
      return await _notifications.invokeMethod<Map<dynamic, dynamic>>('reply', {
            'key': key,
            'text': text,
            'confirmed': true,
            if (actionIndex != null) 'actionIndex': actionIndex,
            if (remoteInputKey != null) 'remoteInputKey': remoteInputKey,
            if (contextFingerprint != null)
              'contextFingerprint': contextFingerprint,
            if (postTime != null && postTime > 0) 'postTime': postTime,
          }) ??
          const {'ok': false, 'code': 'EMPTY_RESPONSE'};
    } catch (e) {
      debugPrint('[runtime] replyToNotification error: $e');
      return {'ok': false, 'code': e.toString()};
    }
  }

  Future<bool> notifyRuleEvent({
    required String title,
    required String body,
  }) => _isDesktop
      ? Future.value(false)
      : invokeBool(_notifications, 'notifyRuleEvent', {
          'title': title,
          'body': body,
        });

  Future<Map<dynamic, dynamic>?> automationBackgroundStatus() => _isDesktop
      ? Future.value(const {'enabled': false, 'desktop': true})
      : invokeMapNullable(_automationBackground, 'status');

  Future<bool> setBackgroundAutomation(bool enabled) => _isDesktop
      ? Future.value(false)
      : invokeBool(_automationBackground, 'setEnabled', {'enabled': enabled});

  Future<bool> requestBatteryExemption() => _isDesktop
      ? Future.value(false)
      : invokeBool(_automationBackground, 'requestBatteryExemption');
}
