/// MESSAGING-CONTACTS-VIEW — Lista y explorador de contactos de WhatsApp.
///
/// **QUÉ HACE:**
/// Muestra los contactos reales de WhatsApp guardados en el dispositivo con opción de búsqueda,
/// gestión de permisos de lectura de contactos y apertura directa de conversación.
///
/// **CÓMO FUNCIONA:**
/// Escucha [contactsPermissionProvider] y [filteredWhatsAppContactsProvider].
/// Al pulsar un contacto, crea un [ConversationSummaryItem] fidedigno con el JID y número
/// y despliega [ConversationDetailSheet] con el historial y capacidades de envío listas.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/nano_runtime_api.dart';
import '../../../../core/theme/design_tokens.dart';
import '../../application/whatsapp_contacts_provider.dart';
import 'messaging_center_banners.dart';
import 'messaging_center_providers.dart';
import 'messaging_error_card.dart';
import 'messaging_contact_selection_list.dart';
import 'messaging_contacts_policy_bar.dart';

class MessagingContactsView extends ConsumerWidget {
  const MessagingContactsView({super.key});

  /// Presenta permisos, agenda y resultados de búsqueda como estados distintos.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasPermissionAsync = ref.watch(contactsPermissionProvider);
    final allContactsAsync = ref.watch(allWhatsAppContactsProvider);

    return hasPermissionAsync.when(
      data: (hasPermission) {
        if (!hasPermission) {
          return SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MessagingPermissionBanner(
                  icon: Icons.contacts_rounded,
                  color: const Color(0xFF25D366),
                  title: 'Permiso de Contactos requerido',
                  subtitle: Platform.isIOS
                      ? 'Permite usar la agenda del iPhone para elegir destinatarios.'
                      : 'NanoAI necesita acceso a los contactos para encontrar tus chats de WhatsApp.',
                  actionLabel: 'Permitir acceso',
                  onAction: () async {
                    await ref
                        .read(whatsappContactsServiceProvider)
                        .requestPermission();
                    if (!context.mounted) return;
                    ref.invalidate(contactsPermissionProvider);
                  },
                ),
                if (Platform.isIOS)
                  TextButton(
                    onPressed: () =>
                        NanoRuntimeApi.instance.openAppPermissionSettings(),
                    child: const Text('Abrir Ajustes'),
                  ),
              ],
            ),
          );
        }

        if (allContactsAsync.isLoading) {
          final colors = NanoThemeExtension.of(context).colors;
          return SliverToBoxAdapter(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: CircularProgressIndicator(color: colors.primary),
              ),
            ),
          );
        }

        if (allContactsAsync.hasError) {
          return SliverToBoxAdapter(
            child: MessagingErrorCard(
              error: allContactsAsync.error.toString(),
              onRetry: () => ref.invalidate(allWhatsAppContactsProvider),
            ),
          );
        }

        final contacts = ref.watch(filteredWhatsAppContactsProvider);
        return SliverMainAxisGroup(
          slivers: [
            const SliverToBoxAdapter(child: MessagingContactsPolicyBar()),
            MessagingContactSelectionList(contacts: contacts),
            if (contacts.isEmpty)
              _buildEmptyContacts(
                context,
                ref,
                hasContacts: allContactsAsync.value?.isNotEmpty ?? false,
              ),
          ],
        );
      },
      loading: () => const SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (e, _) => SliverToBoxAdapter(
        child: MessagingErrorCard(
          error: e.toString(),
          onRetry: () => ref.invalidate(contactsPermissionProvider),
        ),
      ),
    );
  }

  /// Permite limpiar un filtro sin recargar la agenda ni cambiar de pestaña.
  Widget _buildEmptyContacts(
    BuildContext context,
    WidgetRef ref, {
    required bool hasContacts,
  }) {
    final hasQuery = ref.watch(messagingSearchQueryProvider).trim().isNotEmpty;
    if (hasQuery && hasContacts) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text('Ningún contacto coincide con la búsqueda.'),
              TextButton(
                onPressed: () =>
                    ref.read(messagingSearchQueryProvider.notifier).state = '',
                child: const Text('Limpiar búsqueda'),
              ),
            ],
          ),
        ),
      );
    }

    final theme = Theme.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
        child: Column(
          children: [
            Icon(
              Icons.contact_phone_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              'No hay contactos disponibles',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Guarda un contacto en la agenda de Android y actualiza la lista.',
              textAlign: TextAlign.center,
            ),
            TextButton.icon(
              onPressed: () => ref.invalidate(allWhatsAppContactsProvider),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Actualizar contactos'),
            ),
          ],
        ),
      ),
    );
  }
}
