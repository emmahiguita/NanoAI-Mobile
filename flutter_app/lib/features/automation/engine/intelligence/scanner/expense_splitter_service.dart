import 'document_scanner_contracts.dart';

/// QUÉ HACE: Calcula la división exacta de gastos de un recibo o factura entre
///   múltiples personas (partes iguales, por ítems o ítems compartidos).
/// CÓMO FUNCIONA: Asigna ítems a participantes, prorratea impuestos y descuentos
///   proporcionalmente al consumo de cada persona y verifica cuadre con el total.
/// POR QUÉ EXISTE: Materializa el flujo real del usuario para repartir cuentas
///   desde recibos escaneados sin errores de redondeo ni datos inventados.
enum ExpenseSplitMode { equal, byItem }

/// Desglose individual de pago por participante.
final class PersonSplitShare {
  const PersonSplitShare({
    required this.personName,
    required this.assignedItemNames,
    required this.itemsSubtotal,
    required this.taxAndDiscountShare,
    required this.totalDue,
  });

  final String personName;
  final List<String> assignedItemNames;
  final double itemsSubtotal;
  final double taxAndDiscountShare;
  final double totalDue;

  Map<String, Object?> toJson() => {
    'person': personName,
    'items': assignedItemNames,
    'items_subtotal': itemsSubtotal,
    'tax_and_discount_share': taxAndDiscountShare,
    'total_due': totalDue,
  };
}

/// Resultado consolidado de la división de gastos con verificación de cuadre.
final class ExpenseSplitSummary {
  const ExpenseSplitSummary({
    required this.mode,
    required this.shares,
    required this.assignedTotal,
    required this.receiptTotal,
    required this.unassignedAmount,
    required this.isBalanced,
  });

  final ExpenseSplitMode mode;
  final List<PersonSplitShare> shares;
  final double assignedTotal;
  final double receiptTotal;
  final double unassignedAmount;
  final bool isBalanced;

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'receipt_total': receiptTotal,
    'assigned_total': assignedTotal,
    'unassigned_amount': unassignedAmount,
    'is_balanced': isBalanced,
    'shares': shares.map((s) => s.toJson()).toList(),
  };
}

/// Servicio puro de dominio para división de recibos.
final class ExpenseSplitterService {
  const ExpenseSplitterService();

  /// Divide el recibo en partes iguales conciliando centavos en la última persona.
  ExpenseSplitSummary splitEqually({
    required StructuredDocumentData data,
    required List<String> participants,
  }) {
    final total = _effectiveTotal(data);
    final people = _cleanParticipants(participants);
    if (people.isEmpty || total <= 0) {
      return ExpenseSplitSummary(
        mode: ExpenseSplitMode.equal,
        shares: const [],
        assignedTotal: 0,
        receiptTotal: total,
        unassignedAmount: total,
        isBalanced: total == 0,
      );
    }

    final base = _round2(total / people.length);
    final shares = <PersonSplitShare>[];
    var accumulated = 0.0;

    for (var i = 0; i < people.length; i++) {
      final isLast = i == people.length - 1;
      final due = isLast ? _round2(total - accumulated) : base;
      accumulated = _round2(accumulated + due);
      shares.add(PersonSplitShare(
        personName: people[i],
        assignedItemNames: const ['División equitativa'],
        itemsSubtotal: due,
        taxAndDiscountShare: 0,
        totalDue: due,
      ));
    }

    return ExpenseSplitSummary(
      mode: ExpenseSplitMode.equal,
      shares: shares,
      assignedTotal: accumulated,
      receiptTotal: total,
      unassignedAmount: _round2(total - accumulated),
      isBalanced: (total - accumulated).abs() <= 0.02,
    );
  }

  /// Divide asignando cada ítem a una o varias personas (compartido) con prorrateo.
  ExpenseSplitSummary splitByItems({
    required StructuredDocumentData data,
    required List<String> participants,
    required Map<String, Set<String>> itemAssignments,
  }) {
    final total = _effectiveTotal(data);
    final people = _cleanParticipants(participants);
    if (people.isEmpty) {
      return ExpenseSplitSummary(
        mode: ExpenseSplitMode.byItem,
        shares: const [],
        assignedTotal: 0,
        receiptTotal: total,
        unassignedAmount: total,
        isBalanced: false,
      );
    }

    final subByPerson = {for (final p in people) p: 0.0};
    final namesByPerson = {for (final p in people) p: <String>[]};
    var assignedItemsSum = 0.0;

    for (final item in data.items) {
      final owners = (itemAssignments[item.id] ?? const <String>{})
          .where(subByPerson.containsKey)
          .toList();
      if (owners.isEmpty) continue;
      final portion = item.totalPrice / owners.length;
      assignedItemsSum += item.totalPrice;
      for (final owner in owners) {
        subByPerson[owner] = subByPerson[owner]! + portion;
        namesByPerson[owner]!.add(
          owners.length > 1 ? '${item.name} (1/${owners.length})' : item.name,
        );
      }
    }

    final extraDelta = (data.tax ?? 0) - (data.discount ?? 0);
    final itemsBase = data.itemsSum > 0 ? data.itemsSum : assignedItemsSum;
    final shares = <PersonSplitShare>[];
    var assignedTotal = 0.0;

    for (final p in people) {
      final sub = _round2(subByPerson[p]!);
      final ratio = itemsBase > 0 ? (subByPerson[p]! / itemsBase) : 0.0;
      final extra = _round2(extraDelta * ratio);
      final due = _round2(sub + extra);
      assignedTotal = _round2(assignedTotal + due);
      shares.add(PersonSplitShare(
        personName: p,
        assignedItemNames: namesByPerson[p]!,
        itemsSubtotal: sub,
        taxAndDiscountShare: extra,
        totalDue: due,
      ));
    }

    final unassigned = _round2(total - assignedTotal);
    return ExpenseSplitSummary(
      mode: ExpenseSplitMode.byItem,
      shares: shares,
      assignedTotal: assignedTotal,
      receiptTotal: total,
      unassignedAmount: unassigned,
      isBalanced: unassigned.abs() <= 0.05,
    );
  }

  double _effectiveTotal(StructuredDocumentData data) =>
      data.total ?? _round2(data.itemsSum + (data.tax ?? 0) - (data.discount ?? 0));

  List<String> _cleanParticipants(List<String> raw) =>
      raw.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet().toList();

  double _round2(double v) => double.parse(v.toStringAsFixed(2));
}
