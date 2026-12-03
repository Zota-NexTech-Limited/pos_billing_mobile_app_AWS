import 'package:pos_billing/models/billing/bill_row.dart';
import 'package:pos_billing/models/billing/billing_lookup_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';

/// What [BillRowBuilder] produced for one item.
class BuiltRows {
  final List<BillRow> rows;

  /// Quantity that couldn't be covered by stock (0 = all of it).
  final double shortBy;

  const BuiltRows(this.rows, {this.shortBy = 0});

  bool get isSplit => rows.length > 1;
}

class _Unit {
  final String uomId;
  final String groupLineId;
  final String name;
  const _Unit({
    required this.uomId,
    required this.groupLineId,
    required this.name,
  });
}

/// Turns "item + quantity" into bill rows – the web's commitDraftRow rules, shared by the item
/// sheet, Alternatives and Past Bills:
///
///  • out-of-stock items can't be billed (checked live)
///  • Auto batch → the warehouse's allocation strategy (FEFO); when the first batch can't cover the
///    quantity the line is split across batches (one row each, earliest expiry first)
///  • Manual batch → exactly that batch, from the location that holds its stock
///  • sale lines are keyed by the unit's line inside the item's UOM group
class BillRowBuilder {
  final BillingRepository repo = BillingRepository.instance;

  Future<BuiltRows> auto(
    ItemSearchModel item,
    double qty, {
    double discount = 0,
    List<BatchOptionModel> batches = const [],
  }) async {
    final ctx = await _prepare(item, qty);
    final allocations = await repo.batchSelection(
      itemId: item.id,
      quantity: qty,
      uomId: ctx.unit.uomId,
    );
    if (allocations.isEmpty) {
      throw ApiException(
        '${item.displayName}: no batch could be picked automatically – choose a batch.',
      );
    }

    final rows = <BillRow>[];
    final firstCovers = allocations.first.allocatedQuantityInUom;
    if (allocations.length > 1 && qty > firstCovers) {
      double remaining = qty;
      for (final a in allocations) {
        if (remaining <= 0) break;
        final take = a.allocatedQuantityInUom < remaining
            ? a.allocatedQuantityInUom
            : remaining;
        if (take <= 0) continue;
        final info = await _batchInfo(
          a.batchId,
          batches,
          fallbackExpiry: a.expiryDate,
        );
        rows.add(
          _row(ctx, a.batchId, info, a.locationId, take, discount, a.available),
        );
        remaining -= take;
      }
      _checkLocations(rows);
      return BuiltRows(rows, shortBy: remaining > 0 ? remaining : 0);
    }

    final a = allocations.first;
    final info = await _batchInfo(
      a.batchId,
      batches,
      fallbackExpiry: a.expiryDate,
    );
    rows.add(
      _row(ctx, a.batchId, info, a.locationId, qty, discount, a.available),
    );
    _checkLocations(rows);
    return BuiltRows(rows, shortBy: firstCovers < qty ? qty - firstCovers : 0);
  }

  Future<BuiltRows> manual(
    ItemSearchModel item,
    String batchId,
    double qty, {
    double discount = 0,
    List<BatchOptionModel> batches = const [],
  }) async {
    final ctx = await _prepare(item, qty);
    final loc = await repo.batchLocation(item.id, batchId);
    if (loc == null || loc.locationId.isEmpty)
      throw const ApiException('No location holds stock of this batch.');
    if (loc.available <= 0)
      throw const ApiException(
        'The selected batch has no available stock – pick another batch.',
      );
    final info = await _batchInfo(batchId, batches);
    return BuiltRows([
      _row(ctx, batchId, info, loc.locationId, qty, discount, loc.available),
    ]);
  }

  /// Same line, another batch – the location (and its stock) follows the batch.
  Future<BillRow> changeBatch(
    BillRow row,
    String batchId, {
    List<BatchOptionModel> batches = const [],
  }) async {
    final loc = await repo.batchLocation(row.itemId, batchId);
    if (loc == null || loc.locationId.isEmpty)
      throw const ApiException('No location holds stock of this batch.');
    if (loc.available <= 0)
      throw const ApiException('This batch has no available stock.');
    final info = await _batchInfo(batchId, batches);
    final locations = await repo.locationPaths();
    return row.withBatch(
      batchId: batchId,
      batchNumber: info.batchNumber,
      expiryDate: info.expiryDate,
      locationId: loc.locationId,
      locationPath: locations[loc.locationId] ?? '',
      mrp: info.mrp,
      availQty: loc.available,
    );
  }

  ///****************************************************

  Future<_Ctx> _prepare(ItemSearchModel item, double qty) async {
    if (qty <= 0) throw const ApiException('Enter a quantity');
    final stock = await repo.availableQty(item.id);
    if (stock != null && stock <= 0) {
      throw ApiException(
        "${item.displayName} has no available stock – it can't be added to the bill.",
      );
    }
    final detail = await repo.item(item.id);
    final unit = await _resolveUnit(item, detail);
    final locations = await repo.locationPaths();
    final mfgId = item.manufacturerId.isNotEmpty
        ? item.manufacturerId
        : (detail?.manufacturerId ?? '');
    var mfg = await repo.manufacturerName(mfgId);
    if (mfg.isEmpty)
      mfg = item.mfgBy.isNotEmpty ? item.mfgBy : (detail?.mfgBy ?? '');
    return _Ctx(
      item: item,
      detail: detail,
      unit: unit,
      locations: locations,
      mfgName: mfg,
    );
  }

  Future<_Unit> _resolveUnit(
    ItemSearchModel it,
    ItemSearchModel? detail,
  ) async {
    final groupId = it.uomGroupId.isNotEmpty
        ? it.uomGroupId
        : (detail?.uomGroupId ?? '');
    if (groupId.isEmpty)
      throw ApiException(
        '${it.displayName} has no unit group set up in Product Info.',
      );
    final lines = await repo.uomGroupLines(groupId);
    final names = await repo.uomNames();

    var uomId = it.baseUomId.isNotEmpty
        ? it.baseUomId
        : (detail?.baseUomId ?? '');
    final uomName = it.uomName.isNotEmpty
        ? it.uomName
        : (detail?.uomName ?? '');
    if (uomId.isEmpty && uomName.isNotEmpty) {
      final match = names.entries.where(
        (e) => e.value.toLowerCase() == uomName.toLowerCase(),
      );
      if (match.isNotEmpty) uomId = match.first.key;
    }
    UomGroupLineModel? line;
    for (final l in lines) {
      if (l.uomId == uomId) line = l;
    }
    if (line == null && lines.length == 1) line = lines.first;
    if (line == null)
      throw ApiException(
        '${it.displayName} has no valid unit – check its unit group in Product Info.',
      );
    return _Unit(
      uomId: line.uomId,
      groupLineId: line.id,
      name: names[line.uomId] ?? uomName,
    );
  }

  Future<BatchInfoModel> _batchInfo(
    String batchId,
    List<BatchOptionModel> batches, {
    DateTime? fallbackExpiry,
  }) async {
    for (final b in batches) {
      if (b.id == batchId && b.batchNumber.isNotEmpty) {
        return BatchInfoModel(
          batchNumber: b.batchNumber,
          expiryDate: b.expiryDate ?? fallbackExpiry,
          mrp: b.mrp,
        );
      }
    }
    final info = await repo.batchInfo(batchId);
    return info ??
        BatchInfoModel(batchNumber: '', expiryDate: fallbackExpiry, mrp: 0);
  }

  void _checkLocations(List<BillRow> rows) {
    if (rows.any((r) => r.locationId.isEmpty)) {
      throw const ApiException(
        "This item has no stock location – it can't be billed.",
      );
    }
  }

  BillRow _row(
    _Ctx c,
    String batchId,
    BatchInfoModel info,
    String locationId,
    double qty,
    double discount,
    double? avail,
  ) {
    final it = c.item;
    final d = c.detail;
    return BillRow(
      itemId: it.id,
      itemCode: it.itemCode.isNotEmpty ? it.itemCode : (d?.itemCode ?? ''),
      itemName: it.itemName.isNotEmpty ? it.itemName : (d?.itemName ?? ''),
      genericName: it.genericName.isNotEmpty
          ? it.genericName
          : (d?.genericName ?? ''),
      batchId: batchId,
      batchNumber: info.batchNumber,
      expiryDate: info.expiryDate,
      locationId: locationId,
      locationPath: c.locations[locationId] ?? '',
      uomGroupLineId: c.unit.groupLineId,
      uomName: c.unit.name,
      hsnCode: it.hsnCode.isNotEmpty ? it.hsnCode : (d?.hsnCode ?? ''),
      mfgName: c.mfgName,
      schedule: (d?.schedule ?? '').isNotEmpty ? d!.schedule : it.schedule,
      availQty: avail,
      qty: qty,
      price: it.unitPrice > 0 ? it.unitPrice : (d?.unitPrice ?? 0),
      mrp: info.mrp > 0 ? info.mrp : it.unitPrice,
      discountPercentage: discount,
    );
  }
}

class _Ctx {
  final ItemSearchModel item;
  final ItemSearchModel? detail;
  final _Unit unit;
  final Map<String, String> locations;
  final String mfgName;

  const _Ctx({
    required this.item,
    required this.detail,
    required this.unit,
    required this.locations,
    required this.mfgName,
  });
}
