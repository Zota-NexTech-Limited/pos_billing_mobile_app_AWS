import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/helper/app_log.dart';
import 'package:pos_billing/models/grn/grn_models.dart';
import 'package:pos_billing/models/purchase_order/purchase_order_models.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/repository/grn_repository.dart';

part 'grn_event.dart';
part 'grn_state.dart';

/// Goods Receipt Note (GRN): list, detail, receiving against a PO or standalone, and
/// confirming / voiding a draft receipt.
class GrnBloc extends Bloc<GrnEvent, GrnState> {
  late GrnRepository repository;

  GrnBloc() : super(GrnInitial()) {
    repository = GrnRepository.instance;

    on<GetGrnListEvent>(mapGetListEvent);
    on<GetGrnDetailEvent>(mapGetDetailEvent);
    on<LoadGrnStoreEvent>(mapLoadStoreEvent);
    on<LoadGrnPoEvent>(mapLoadPoEvent);
    on<SelectGrnVendorEvent>(mapSelectVendorEvent);
    on<AddGrnProductEvent>(mapAddProductEvent);
    on<FindGrnStoreEvent>(mapFindStoreEvent);
    on<FetchGrnInvoiceEvent>(mapFetchInvoiceEvent);
    on<SaveGrnEvent>(mapSaveEvent);
    on<ConfirmGrnDraftEvent>(mapConfirmDraftEvent);
    on<VoidGrnEvent>(mapVoidEvent);
  }

  static String _msg(Object e, String fallback) {
    if (e is ApiException) return e.message;
    AppLog.d('GrnBloc error: $e');
    return fallback;
  }

  ///****************************************************
  Future<void> mapGetListEvent(GetGrnListEvent event, Emitter<GrnState> emit) async {
    emit(GetGrnListLoadingState(seq: event.seq));
    try {
      final result = await repository.fetchReceipts();
      emit(
        GetGrnListSuccessState(
          receipts: result.receipts,
          receivablePos: result.receivablePos,
          seq: event.seq,
        ),
      );
    } catch (e) {
      emit(GetGrnListFailedState(message: _msg(e, "Couldn't reach the server"), seq: event.seq));
    }
  }

  ///****************************************************
  Future<void> mapGetDetailEvent(GetGrnDetailEvent event, Emitter<GrnState> emit) async {
    emit(const GetGrnDetailLoadingState());
    try {
      final detail = await repository.loadReceipt(event.id);
      emit(GetGrnDetailSuccessState(detail: detail));
    } catch (e) {
      emit(GetGrnDetailFailedState(message: _msg(e, "Couldn't load the goods receipt")));
    }
  }

  ///****************************************************
  Future<void> mapLoadStoreEvent(LoadGrnStoreEvent event, Emitter<GrnState> emit) async {
    try {
      final store = await repository.storeContext(refresh: true);
      emit(LoadGrnStoreSuccessState(store: store));
    } catch (e) {
      AppLog.d('GrnBloc store context: $e');
    }
  }

  ///****************************************************
  Future<void> mapLoadPoEvent(LoadGrnPoEvent event, Emitter<GrnState> emit) async {
    emit(const LoadGrnPoLoadingState());
    try {
      final source = await repository.loadPoSource(event.poId);
      emit(LoadGrnPoSuccessState(source: source));
    } catch (e) {
      emit(LoadGrnPoFailedState(message: _msg(e, 'Failed to load purchase order')));
    }
  }

  ///****************************************************
  Future<void> mapSelectVendorEvent(SelectGrnVendorEvent event, Emitter<GrnState> emit) async {
    try {
      final store = await repository.storeContext();
      final same = await repository.vendorSameState(event.vendor.id, store);
      await repository.applyVendorState(event.rows, same);
      emit(SelectGrnVendorSuccessState(vendor: event.vendor, sameState: same));
    } catch (e) {
      AppLog.d('GrnBloc vendor state: $e');
      emit(SelectGrnVendorSuccessState(vendor: event.vendor, sameState: null));
    }
  }

  ///****************************************************
  Future<void> mapAddProductEvent(AddGrnProductEvent event, Emitter<GrnState> emit) async {
    emit(const AddGrnProductLoadingState());
    try {
      final row = await repository.standaloneRow(event.item, sameState: event.sameState);
      emit(AddGrnProductSuccessState(row: row));
    } catch (e) {
      emit(AddGrnProductFailedState(message: _msg(e, "Couldn't add the product")));
    }
  }

  ///****************************************************
  Future<void> mapFindStoreEvent(FindGrnStoreEvent event, Emitter<GrnState> emit) async {
    emit(FindGrnStoreLoadingState(seq: event.seq));
    try {
      final store = await repository.findStore(event.code);
      emit(FindGrnStoreDoneState(store: store, seq: event.seq));
    } catch (e) {
      emit(
        FindGrnStoreDoneState(
          store: null,
          seq: event.seq,
          error: _msg(e, 'Could not look up the store'),
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapFetchInvoiceEvent(FetchGrnInvoiceEvent event, Emitter<GrnState> emit) async {
    emit(const FetchGrnInvoiceLoadingState());
    try {
      final draft = await repository.fetchFromSalesInvoice(
        source: event.source,
        invoiceNumber: event.invoiceNumber,
      );
      emit(FetchGrnInvoiceSuccessState(draft: draft));
    } catch (e) {
      emit(FetchGrnInvoiceFailedState(message: _msg(e, 'Failed to fetch items for this sales invoice')));
    }
  }

  ///****************************************************
  Future<void> mapSaveEvent(SaveGrnEvent event, Emitter<GrnState> emit) async {
    emit(const SaveGrnLoadingState());
    try {
      final draft = event.invoiceDraft;
      if (event.mode == GrnMode.salesInvoice) {
        if (draft == null) throw const ApiException('Fetch the invoice items first');
        final result = await repository.saveInvoiceDraft(
          draft: draft,
          rows: event.rows,
          vendorDeliveryNumber: event.vendorDeliveryNumber,
          remarks: event.remarks,
        );
        emit(SaveGrnSuccessState(result: result));
        return;
      }
      final result = await repository.save(
        mode: event.mode,
        rows: event.rows,
        poId: event.poId,
        vendorId: event.vendorId,
        vendorDeliveryNumber: event.vendorDeliveryNumber,
        remarks: event.remarks,
      );
      emit(SaveGrnSuccessState(result: result));
    } catch (e) {
      emit(SaveGrnFailedState(message: _msg(e, "Couldn't reach the server")));
    }
  }

  ///****************************************************
  Future<void> mapConfirmDraftEvent(ConfirmGrnDraftEvent event, Emitter<GrnState> emit) async {
    emit(const ConfirmGrnDraftLoadingState());
    try {
      final warnings = await repository.confirmDraft(event.detail, event.qtyByLine);
      emit(ConfirmGrnDraftSuccessState(warnings: warnings));
    } catch (e) {
      emit(ConfirmGrnDraftFailedState(message: _msg(e, "Couldn't reach the server")));
    }
  }

  ///****************************************************
  Future<void> mapVoidEvent(VoidGrnEvent event, Emitter<GrnState> emit) async {
    emit(const VoidGrnLoadingState());
    try {
      await repository.voidDraft(event.id);
      emit(const VoidGrnSuccessState());
    } catch (e) {
      emit(VoidGrnFailedState(message: _msg(e, "Couldn't reach the server")));
    }
  }
}
