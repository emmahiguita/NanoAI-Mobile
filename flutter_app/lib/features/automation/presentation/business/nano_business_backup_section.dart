// nano_business_backup_section.dart
//
// QUÉ HACE:
// Sección de Respaldo y Portabilidad en la pestaña Negocio para exportar o restaurar
// todo el comercio (catálogo, pagos, reglas y pedidos/caja) en 1 archivo `.json`.
//
// CÓMO FUNCIONA:
// Usa [BusinessBackupService] + `SharePlus` para exportar y `FilePicker` + diálogo de
// confirmación antes de restaurar sobre `businessFactsNotifierProvider` y `CommercialOrderStore`.
//
// POR QUÉ EXISTE:
// Permite escalar, clonar sucursales o cambiar de teléfono sin perder datos (< 115 líneas, SRP).

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../engine/business/business_facts_providers.dart';
import '../../engine/business/checkout/business_backup_service.dart';
import '../../engine/business/checkout/commercial_order_store.dart';
import '../widgets/settings_row.dart';
import 'nano_business_sections.dart';

class NanoBusinessBackupSection extends ConsumerWidget {
  const NanoBusinessBackupSection({super.key});

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    try {
      final facts = ref.read(businessFactsNotifierProvider);
      final file = await BusinessBackupService.exportBackupFile(facts);
      if (!context.mounted) return;
      final box = context.findRenderObject();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          subject: 'Respaldo Nano Negocio (${facts.businessName})',
          sharePositionOrigin: box is RenderBox && box.hasSize
              ? box.localToGlobal(Offset.zero) & box.size
              : const Rect.fromLTWH(1, 1, 1, 1),
        ),
      );
    } catch (_) {
      if (context.mounted) {
        showBusinessNotice(context, 'No se pudo generar el respaldo del negocio.');
      }
    }
  }

  Future<void> _restoreBackup(BuildContext context, WidgetRef ref) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    final path = picked?.files.single.path;
    if (path == null || !context.mounted) return;

    final raw = await File(path).readAsString();
    final parsed = BusinessBackupService.parseBackupJson(raw);
    if (parsed == null) {
      if (context.mounted) {
        showBusinessNotice(context, 'El archivo no es un respaldo válido de Nano Negocio.');
      }
      return;
    }
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restaurar negocio'),
        content: Text(
          'Se restaurarán ${parsed.facts.products.length} producto(s) y '
          '${parsed.orders.length} pedido(s) de «${parsed.facts.businessName}».',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ref.read(businessFactsNotifierProvider.notifier).restoreFacts(parsed.facts);
    await CommercialOrderStore.restoreOrders(parsed.orders);
    if (context.mounted) {
      showBusinessNotice(context, 'Respaldo restaurado correctamente.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return NanoBusinessSection(
      'Respaldo',
      children: [
        SettingsRow(
          icon: CupertinoIcons.cloud_upload,
          title: 'Exportar respaldo (.json)',
          subtitle: 'Catálogo, pagos, reglas y pedidos.',
          onTap: () => _exportBackup(context, ref),
        ),
        SettingsRow(
          icon: CupertinoIcons.cloud_download,
          title: 'Restaurar respaldo',
          subtitle: 'Importa un archivo .json guardado.',
          onTap: () => _restoreBackup(context, ref),
        ),
      ],
    );
  }
}
