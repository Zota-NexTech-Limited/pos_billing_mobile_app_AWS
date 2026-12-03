import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/billing_dao.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'billing_event.dart';
part 'billing_state.dart';

class BillingBloc extends Bloc<BillingEvent, BillingState> {
  late BillingDao billingDao;
  late BillingRepository repository;

  BillingBloc() : super(BillingInitial()) {
    billingDao = BillingDao();
    repository = BillingRepository.instance;

    on<GetBillListEvent>((event, emit) async {
      await mapGetBillListEvent(event, emit);
    });

    on<GetBillDetailEvent>((event, emit) async {
      await mapGetBillDetailEvent(event, emit);
    });

    on<CreateDraftBillEvent>((event, emit) async {
      await mapCreateDraftBillEvent(event, emit);
    });

    on<UpdateDraftBillEvent>((event, emit) async {
      await mapUpdateDraftBillEvent(event, emit);
    });

    on<PayBillEvent>((event, emit) async {
      await mapPayBillEvent(event, emit);
    });
  }

  ///****************************************************
  Future<void> mapGetBillListEvent(
    GetBillListEvent event,
    Emitter<BillingState> emit,
  ) async {
    try {
      emit(const GetBillListLoadingState());

      final page = await repository.fetchSales(
        limit: event.limit,
        offset: event.offset,
      );

      emit(
        GetBillListSuccessState(
          bills: page.items,
          limit: event.limit,
          offset: event.offset,
          total: page.total,
        ),
      );
    } on ApiException catch (e) {
      emit(GetBillListFailedState(message: e.message));
    } catch (error) {
      AppLog.d("The error of GetBillListFailedState : $error");
      emit(const GetBillListFailedState(message: "Something went wrong"));
    }
  }

  ///****************************************************
  Future<void> mapGetBillDetailEvent(
    GetBillDetailEvent event,
    Emitter<BillingState> emit,
  ) async {
    try {
      emit(const GetBillDetailLoadingState());
      final detail = await repository.loadSaleDetail(event.saleId);
      emit(GetBillDetailSuccessState(detail: detail));
    } on ApiException catch (e) {
      emit(GetBillDetailFailedState(message: e.message));
    } catch (error) {
      AppLog.d("The error of GetBillDetailFailedState : $error");
      emit(const GetBillDetailFailedState(message: "Something went wrong"));
    }
  }

  ///****************************************************
  Future<void> mapCreateDraftBillEvent(
    CreateDraftBillEvent event,
    Emitter<BillingState> emit,
  ) async {
    try {
      emit(const CreateDraftBillLoadingState());

      final warehouseId = AppSession.warehouseId;
      if (warehouseId.isEmpty) {
        emit(
          const CreateDraftBillFailedState(
            message: "No active store found for this login",
          ),
        );
        return;
      }

      // A new draft has no customer yet, so it starts on the org's default price list.
      final priceListId = await repository.defaultPriceListId();

      final response = await billingDao.createDraft(
        body: {
          'warehouse_id': warehouseId,
          'price_list_id': priceListId,
          'is_store_pick_up': false,
          'invoice_discount_amount': 0,
          'remarks': 'Thanks for allowing us to serve you',
          'lines': [],
          'created_by': AppSession.userId,
        },
      );

      final json = BillingRepository.decode(response);
      final data = json is Map ? json['data'] : null;
      final sale = data is Map ? data['sale'] : null;

      if (BillingRepository.ok(response) && sale is Map && sale['id'] != null) {
        emit(
          CreateDraftBillSuccessState(
            saleId: sale['id'].toString(),
            invoiceNumber: sale['invoice_number']?.toString() ?? '',
            priceListId: priceListId ?? '',
          ),
        );
      } else {
        emit(
          CreateDraftBillFailedState(
            message: BillingRepository.messageOf(
              json,
              "Failed to start a new bill (${response.statusCode})",
            ),
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of CreateDraftBillFailedState : $error");
      emit(const CreateDraftBillFailedState(message: "Something went wrong"));
    }
  }

  ///****************************************************
  Future<void> mapUpdateDraftBillEvent(
    UpdateDraftBillEvent event,
    Emitter<BillingState> emit,
  ) async {
    try {
      emit(UpdateDraftBillLoadingState(requestId: event.requestId));

      final response = await billingDao.updateDraft(
        saleId: event.saleId,
        body: {...event.body, 'updated_by': AppSession.userId},
      );

      final json = BillingRepository.decode(response);
      final data = json is Map ? json['data'] : null;

      if (BillingRepository.ok(response)) {
        final lines = BillingRepository.listOf(
          data is Map ? data['lines'] : null,
        ).map(PosSaleLineModel.fromJson).toList();
        final sale = data is Map ? data['sale'] : null;
        emit(
          UpdateDraftBillSuccessState(
            requestId: event.requestId,
            lines: lines,
            totalAmount: sale is Map
                ? BillingCalc.toDoubleOrNull(sale['total_amount'])
                : null,
          ),
        );
      } else {
        emit(
          UpdateDraftBillFailedState(
            requestId: event.requestId,
            message: BillingRepository.messageOf(
              json,
              "Couldn't save the bill (${response.statusCode})",
            ),
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of UpdateDraftBillFailedState : $error");
      emit(
        UpdateDraftBillFailedState(
          requestId: event.requestId,
          message: "Couldn't reach the server",
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapPayBillEvent(
    PayBillEvent event,
    Emitter<BillingState> emit,
  ) async {
    try {
      emit(const PayBillLoadingState());

      final response = await billingDao.saveSale(
        saleId: event.saleId,
        body: {...event.body, 'updated_by': AppSession.userId},
      );

      final json = BillingRepository.decode(response);
      final data = json is Map ? json['data'] : null;
      final sale = data is Map ? data['sale'] : null;

      if (BillingRepository.ok(response)) {
        emit(
          PayBillSuccessState(
            saleId: sale is Map
                ? (sale['id']?.toString() ?? event.saleId)
                : event.saleId,
            invoiceNumber: sale is Map
                ? (sale['invoice_number']?.toString() ?? '')
                : '',
            totalAmount: sale is Map
                ? BillingCalc.toDouble(sale['total_amount'])
                : 0,
          ),
        );
      } else {
        emit(
          PayBillFailedState(
            message: BillingRepository.messageOf(
              json,
              "Payment couldn't be saved (${response.statusCode})",
            ),
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of PayBillFailedState : $error");
      emit(const PayBillFailedState(message: "Couldn't reach the server"));
    }
  }
}
