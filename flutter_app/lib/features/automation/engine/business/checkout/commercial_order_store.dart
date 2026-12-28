// commercial_order_store.dart — Almacén durable de pedidos, métricas de caja y exportación CSV.
//
// QUÉ HACE:
// Persiste hasta 200 [CommercialOrder] en `SharedPreferences` (`nano_business_orders_v1`),
// calcula métricas reales de caja (cobrado hoy, por cobrar, mes actual) y genera un archivo
// CSV contable listo para compartir o abrir en Excel.
//
// CÓMO FUNCIONA:
// Hidrata una sola vez con lock `_initFuture`, notifica cambios a la UI vía [revision] y
// construye mensajes de cobro/estado reutilizando los medios de pago de [BusinessFacts].
//
// POR QUÉ EXISTE:
// Conecta el checkout real con la operación diaria de Nano Negocios (< 170 líneas, SRP).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../business_facts.dart';
import '../state/commercial_cart_item.dart';
import 'commercial_order.dart';

/// Resumen financiero en vivo del módulo comercial.
typedef CommercialSalesSummary = ({double todayPaid, double monthPaid, double pendingTotal, int pendingCount, int totalOrders});

/// Singleton durable para gestión de pedidos comerciales de Nano Negocio.
abstract final class CommercialOrderStore {
  static const _storageKey = 'nano_business_orders_v1';
  static const int _maxOrders = 200;

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static List<CommercialOrder> _orders = const [];
  static bool _loaded = false;
  static Future<void>? _initFuture;

  static Future<void> ensureLoaded() => _loaded ? Future<void>.value() : (_initFuture ??= _load());

  static Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _orders = decoded
              .whereType<Map>()
              .map((m) => CommercialOrder.fromJson(m.cast<String, dynamic>()))
              .where((o) => o.id.isNotEmpty)
              .toList(growable: false);
        }
      }
      _loaded = true;
      revision.value++;
    } catch (_) {
      _loaded = true;
    } finally {
      _initFuture = null;
    }
  }

  static List<CommercialOrder> get orders => _orders;

  /// Calcula totales reales de caja (hoy, mes y cuentas por cobrar).
  static CommercialSalesSummary summary() {
    final now = DateTime.now();
    var todayPaid = 0.0;
    var monthPaid = 0.0;
    var pendingTotal = 0.0;
    var pendingCount = 0;
    for (final o in _orders) {
      final isPaidState = o.status == OrderStatus.paid ||
          o.status == OrderStatus.shipped ||
          o.status == OrderStatus.delivered;
      if (o.status == OrderStatus.pendingPayment || o.status == OrderStatus.created) {
        pendingTotal += o.totalAmount;
        pendingCount++;
      } else if (isPaidState) {
        if (o.createdAt.year == now.year && o.createdAt.month == now.month) {
          monthPaid += o.totalAmount;
          if (o.createdAt.day == now.day) todayPaid += o.totalAmount;
        }
      }
    }
    return (
      todayPaid: todayPaid,
      monthPaid: monthPaid,
      pendingTotal: pendingTotal,
      pendingCount: pendingCount,
      totalOrders: _orders.length,
    );
  }

  /// Crea y persiste un nuevo pedido en estado `pendingPayment`.
  static Future<CommercialOrder> createOrder({
    required String customerName,
    required List<CommercialCartItem> items,
    String? deliveryAddress,
    String conversationId = 'manual',
  }) async {
    await ensureLoaded();
    final now = DateTime.now();
    final suffix = (now.millisecondsSinceEpoch % 100000).toString().padLeft(5, '0');
    final total = items.fold<double>(0.0, (s, i) => s + i.subtotal);
    final order = CommercialOrder(
      id: 'ord_${now.millisecondsSinceEpoch}',
      orderReference: 'ORD-$suffix',
      conversationId: conversationId,
      customerName: customerName.trim(),
      items: List<CommercialCartItem>.unmodifiable(items),
      totalAmount: total,
      deliveryAddress: deliveryAddress?.trim().isEmpty == true ? null : deliveryAddress?.trim(),
      status: OrderStatus.pendingPayment,
      createdAt: now,
    );
    _orders = [order, ..._orders].take(_maxOrders).toList(growable: false);
    revision.value++;
    await _persist();
    return order;
  }

  /// Actualiza el estado (y guía opcional) de un pedido existente.
  static Future<void> updateStatus(String orderId, OrderStatus next, {String? trackingCode}) async {
    await ensureLoaded();
    _orders = [
      for (final o in _orders)
        o.id == orderId ? o.copyWith(status: next, trackingCode: trackingCode) : o,
    ];
    revision.value++;
    await _persist();
  }

  static Future<void> deleteOrder(String orderId) async {
    await ensureLoaded();
    _orders = _orders.where((o) => o.id != orderId).toList(growable: false);
    revision.value++;
    await _persist();
  }

  static String _fmtMoney(double v) => v.toStringAsFixed(0).replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');

  /// Construye un mensaje claro de cobro o estado listo para enviar al cliente por WhatsApp.
  static String buildCustomerMessage(CommercialOrder o, BusinessFacts facts) {
    final buf = StringBuffer();
    if (o.status == OrderStatus.pendingPayment || o.status == OrderStatus.created) {
      buf.writeln('Resumen de tu pedido ${o.orderReference}${o.customerName.isNotEmpty ? " · ${o.customerName}" : ""}\n');
      for (final i in o.items) {
        buf.writeln('• ${i.quantity}x ${i.productName} — \$${_fmtMoney(i.subtotal)}');
      }
      buf.writeln('\nTotal a pagar: \$${_fmtMoney(o.totalAmount)}');
      if (o.deliveryAddress != null) buf.writeln('Entrega: ${o.deliveryAddress}');
      if (facts.payments.trim().isNotEmpty) buf.writeln('\nMedios de pago:\n${facts.payments.trim()}');
      buf.write('\nCompártenos tu comprobante para confirmar tu pedido.');
      return buf.toString().trim();
    }
    buf.write('Tu pedido ${o.orderReference} pasó a estado: ${o.status.label}.');
    if (o.trackingCode != null && o.trackingCode!.isNotEmpty) buf.write(' Guía: ${o.trackingCode}.');
    return buf.toString();
  }

  /// Genera un archivo CSV con todos los pedidos para abrir en Excel/contabilidad.
  static Future<File> exportCsvFile() async {
    await ensureLoaded();
    final buf = StringBuffer('Referencia,Fecha,Cliente,Estado,Total,Productos,Direccion\n');
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    for (final o in _orders) {
      final prods = o.items.map((i) => '${i.quantity}x ${i.productName}').join(' | ');
      buf.writeln('${esc(o.orderReference)},${esc(o.createdAt.toIso8601String())},${esc(o.customerName)},${esc(o.status.label)},${o.totalAmount.toStringAsFixed(2)},${esc(prods)},${esc(o.deliveryAddress ?? "")}');
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/nano_pedidos_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(buf.toString(), flush: true);
    return file;
  }

  /// Reemplaza el historial de pedidos al restaurar un respaldo validado.
  static Future<void> restoreOrders(List<CommercialOrder> incoming) async {
    _orders = incoming.take(_maxOrders).toList(growable: false);
    _loaded = true;
    await _persist();
    revision.value++;
  }

  static Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode([for (final o in _orders) o.toJson()]));
    } catch (_) {}
  }
}
