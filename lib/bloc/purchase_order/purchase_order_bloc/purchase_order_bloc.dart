import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/helper/app_log.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/purchase_order_repository.dart';

part 'purchase_order_event.dart';
part 'purchase_order_state.dart';

/// Purchase Order tab: list, detail, item tiles (below-min / search), vendor step and
/// placing / sending / cancelling the PO.
class PurchaseOrderBloc extends Bloc<PurchaseOrderEvent, PurchaseOrderState> {
  late PurchaseOrderRepository repository;

  PurchaseOrderBloc() : super(PurchaseOrderInitial()) {
    repository = PurchaseOrderRepository.instance;

    on<GetPurchaseOrderListEvent>(mapGetListEvent);
    on<GetPurchaseOrderDetailEvent>(mapGetDetailEvent);
    on<LoadBelowMinItemsEvent>(mapLoadBelowMinEvent);
    on<BrowsePoItemsEvent>(mapBrowseItemsEvent);
    on<LoadPoFilterOptionsEvent>(mapLoadFilterOptionsEvent);
    on<LoadPoVendorsEvent>(mapLoadVendorsEvent);
    on<SelectPoVendorEvent>(mapSelectVendorEvent);
    on<LookupPoGstinEvent>(mapLookupGstinEvent);
    on<PlacePurchaseOrderEvent>(mapPlaceOrderEvent);
    on<SendPurchaseOrderEvent>(mapSendOrderEvent);
    on<CancelPurchaseOrderEvent>(mapCancelOrderEvent);
  }

  static String _msg(Object e, String fallback) {
    if (e is ApiException) return e.message;
    AppLog.d('PurchaseOrderBloc error: $e');
    return fallback;
  }

  ///****************************************************
  Future<void> mapGetListEvent(
    GetPurchaseOrderListEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(GetPurchaseOrderListLoadingState(seq: event.seq));
    try {
      final orders = await repository.fetchOrders();
      emit(GetPurchaseOrderListSuccessState(orders: orders, seq: event.seq));
    } catch (e) {
      emit(
        GetPurchaseOrderListFailedState(
          message: _msg(e, "Couldn't reach the server"),
          seq: event.seq,
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapGetDetailEvent(
    GetPurchaseOrderDetailEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(const GetPurchaseOrderDetailLoadingState());
    try {
      final detail = await repository.loadOrderDetail(event.id);
      emit(GetPurchaseOrderDetailSuccessState(detail: detail));
    } catch (e) {
      emit(
        GetPurchaseOrderDetailFailedState(
          message: _msg(e, "Couldn't load the purchase order"),
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapLoadBelowMinEvent(
    LoadBelowMinItemsEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(LoadBelowMinLoadingState(seq: event.seq));
    try {
      final result = await repository.loadBelowMin(refresh: event.refresh);
      emit(
        LoadBelowMinSuccessState(
          items: result.items,
          hubItemCount: result.hubItemCount,
          seq: event.seq,
        ),
      );
    } catch (e) {
      emit(
        LoadBelowMinFailedState(
          message: _msg(e, "Couldn't load below-min items"),
          seq: event.seq,
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapBrowseItemsEvent(
    BrowsePoItemsEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(BrowsePoItemsLoadingState(offset: event.offset, seq: event.seq));
    try {
      final page = await repository.browseCatalog(
        term: event.term,
        field: event.field,
        filter: event.filter,
        limit: event.limit,
        offset: event.offset,
      );
      emit(BrowsePoItemsSuccessState(page: page, offset: event.offset, seq: event.seq));
    } catch (e) {
      emit(
        BrowsePoItemsFailedState(
          message: _msg(e, "Couldn't load items"),
          offset: event.offset,
          seq: event.seq,
        ),
      );
    }
  }

  ///****************************************************
  /// Never fails – a list that can't load is just empty in the sheet.
  Future<void> mapLoadFilterOptionsEvent(
    LoadPoFilterOptionsEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    try {
      emit(LoadPoFilterOptionsSuccessState(options: await repository.filterOptions()));
    } catch (e) {
      AppLog.d('filter options failed: $e');
    }
  }

  ///****************************************************
  Future<void> mapLoadVendorsEvent(
    LoadPoVendorsEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(const LoadPoVendorsLoadingState());
    try {
      final vendors = await repository.vendors(refresh: event.refresh);
      emit(LoadPoVendorsSuccessState(vendors: vendors));
    } catch (e) {
      emit(LoadPoVendorsFailedState(message: _msg(e, "Couldn't load vendors")));
    }
  }

  ///****************************************************
  Future<void> mapSelectVendorEvent(
    SelectPoVendorEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(SelectPoVendorLoadingState(vendorId: event.vendor.id));
    try {
      final setup = await repository.setupVendor(event.vendor);
      emit(SelectPoVendorSuccessState(setup: setup));
    } catch (e) {
      emit(
        SelectPoVendorFailedState(
          vendorId: event.vendor.id,
          message: _msg(e, "Couldn't load the vendor's details"),
        ),
      );
    }
  }

  ///****************************************************
  /// Never fails – an unknown GSTIN just comes back with no vendor and no name.
  Future<void> mapLookupGstinEvent(
    LookupPoGstinEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(LookupPoGstinLoadingState(seq: event.seq));
    GstinLookupResult result;
    try {
      result = await repository.lookupGstin(event.gstin);
    } catch (e) {
      AppLog.d('GSTIN lookup failed: $e');
      result = GstinLookupResult(gstin: event.gstin, vendor: null, registeredName: '');
    }
    emit(LookupPoGstinDoneState(result: result, seq: event.seq));
  }

  ///****************************************************
  Future<void> mapPlaceOrderEvent(
    PlacePurchaseOrderEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(PlacePurchaseOrderLoadingState(asDraft: event.asDraft));
    try {
      final placed = await repository.placeOrder(
        setup: event.setup,
        cart: event.cart,
        expectedDelivery: event.expectedDelivery,
        gstNumber: event.gstNumber,
        remarks: event.remarks,
        asDraft: event.asDraft,
      );
      emit(PlacePurchaseOrderSuccessState(placed: placed));
    } catch (e) {
      emit(
        PlacePurchaseOrderFailedState(
          message: _msg(
            e,
            event.asDraft
                ? "Couldn't reach the server – the draft was not saved"
                : "Couldn't reach the server – the order was not placed",
          ),
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapSendOrderEvent(
    SendPurchaseOrderEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(const SendPurchaseOrderLoadingState());
    try {
      final so = await repository.sendOrder(
        poId: event.order.id,
        supplierWarehouseId: event.order.sourceWarehouseId,
      );
      emit(SendPurchaseOrderSuccessState(salesOrderNumber: so));
    } catch (e) {
      emit(SendPurchaseOrderFailedState(message: _msg(e, "Couldn't reach the server")));
    }
  }

  ///****************************************************
  Future<void> mapCancelOrderEvent(
    CancelPurchaseOrderEvent event,
    Emitter<PurchaseOrderState> emit,
  ) async {
    emit(const CancelPurchaseOrderLoadingState());
    try {
      await repository.cancelOrder(event.id);
      emit(const CancelPurchaseOrderSuccessState());
    } catch (e) {
      emit(CancelPurchaseOrderFailedState(message: _msg(e, "Couldn't reach the server")));
    }
  }
}
