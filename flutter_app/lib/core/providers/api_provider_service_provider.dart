import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_provider_service.dart';
import '../services/api_credential_selection.dart';

final apiProviderSettingsStoreProvider = Provider<ApiProviderSettingsStore>(
  (ref) => ApiProviderSettingsStore.shared,
);

/// Resume el destino elegido para nuevos mensajes sin abrir una conexión.
final apiChatConnectionProvider =
    FutureProvider.autoDispose<ApiProviderConnection>((ref) async {
      final store = ref.watch(apiProviderSettingsStoreProvider);
      return describeApiConnection(store, await store.load());
    });

final apiProviderChatServiceProvider = Provider<ApiProviderChatService>((ref) {
  final service = ApiProviderChatService(
    store: ref.watch(apiProviderSettingsStoreProvider),
  );
  ref.onDispose(service.close);
  return service;
});
