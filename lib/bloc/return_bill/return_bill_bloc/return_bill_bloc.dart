import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/return_bill_dao.dart';
import 'package:pos_billing/helper/app_session.dart';
import 'package:pos_billing/helper/billing_calc.dart';
import 'package:pos_billing/models/billing/pos_sale_model.dart';
import 'package:pos_billing/models/return_bill/credit_note_model.dart';
import 'package:pos_billing/repository/billing_repository.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'return_bill_event.dart';
part 'return_bill_state.dart';

class ReturnBillBloc extends Bloc<ReturnBillEvent, ReturnBillState> {
  late ReturnBillDao returnBillDao;
  late BillingRepository repository;

  ReturnBillBloc() : super(ReturnBillInitial()) {
    returnBillDao = ReturnBillDao();
    repository = BillingRepository.instance;

    on<GetReturnBillListEvent>((event, emit) async {
      await mapGetReturnBillListEvent(event, emit);
    });

    on<GetReturnBillDetailEvent>((event, emit) async {
      await mapGetReturnBillDetailEvent(event, emit);
    });

    on<LoadBillForReturnEvent>((event, emit) async {
      await mapLoadBillForReturnEvent(event, emit);
    });

    on<CreateReturnBillEvent>((event, emit) async {
      await mapCreateReturnBillEvent(event, emit);
    });

    on<VoidReturnBillEvent>((event, emit) async {
      await mapVoidReturnBillEvent(event, emit);
    });
  }

  ///****************************************************
  Future<void> mapGetReturnBillListEvent(
    GetReturnBillListEvent event,
    Emitter<ReturnBillState> emit,
  ) async {
    try {
      emit(const GetReturnBillListLoadingState());
      final page = await repository.fetchCreditNotes(
        limit: event.limit,
        offset: event.offset,
      );
      emit(
        GetReturnBillListSuccessState(
          returns: page.items,
          limit: event.limit,
          offset: event.offset,
          total: page.total,
        ),
      );
    } on ApiException catch (e) {
      emit(GetReturnBillListFailedState(message: e.message));
    } catch (error) {
      AppLog.d("The error of GetReturnBillListFailedState : $error");
      emit(const GetReturnBillListFailedState(message: "Something went wrong"));
    }
  }

  ///****************************************************
  Future<void> mapGetReturnBillDetailEvent(
    GetReturnBillDetailEvent event,
    Emitter<ReturnBillState> emit,
  ) async {
    try {
      emit(const GetReturnBillDetailLoadingState());
      final detail = await repository.loadCreditNoteDetail(event.id);
      emit(GetReturnBillDetailSuccessState(detail: detail));
    } on ApiException catch (e) {
      emit(GetReturnBillDetailFailedState(message: e.message));
    } catch (error) {
      AppLog.d("The error of GetReturnBillDetailFailedState : $error");
      emit(
        const GetReturnBillDetailFailedState(message: "Something went wrong"),
      );
    }
  }

  ///****************************************************
  /// Checked against the server first – only one live return is allowed per bill.
  Future<void> mapLoadBillForReturnEvent(
    LoadBillForReturnEvent event,
    Emitter<ReturnBillState> emit,
  ) async {
    try {
      emit(LoadBillForReturnLoadingState(saleId: event.saleId));

      if (await repository.hasActiveReturn(event.saleId)) {
        emit(
          const LoadBillForReturnFailedState(
            message: "A return bill has already been created for this bill",
          ),
        );
        return;
      }

      final detail = await repository.loadSaleDetail(event.saleId);
      if (detail.sale.orderStatus != BillOrderStatus.completed) {
        emit(
          const LoadBillForReturnFailedState(
            message: "Only completed bills can be returned",
          ),
        );
        return;
      }
      emit(LoadBillForReturnSuccessState(detail: detail));
    } on ApiException catch (e) {
      emit(LoadBillForReturnFailedState(message: e.message));
    } catch (error) {
      AppLog.d("The error of LoadBillForReturnFailedState : $error");
      emit(
        const LoadBillForReturnFailedState(
          message: "Failed to load bill lines",
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapCreateReturnBillEvent(
    CreateReturnBillEvent event,
    Emitter<ReturnBillState> emit,
  ) async {
    try {
      emit(const CreateReturnBillLoadingState());

      final response = await returnBillDao.createCreditNote(
        body: {
          ...event.body,
          'warehouse_id': AppSession.warehouseId,
          'created_by': AppSession.userId,
        },
      );

      final json = BillingRepository.decode(response);
      if (BillingRepository.ok(response)) {
        final body = BillingRepository.dataMap(json) ?? {};
        final note = BillingRepository.mapOf(body['creditNote']) ?? body;
        emit(
          CreateReturnBillSuccessState(
            id: note['id']?.toString() ?? '',
            pcnNumber: note['pcn_number']?.toString() ?? '',
            totalAmount: BillingCalc.toDouble(note['total_amount']),
          ),
        );
      } else {
        emit(
          CreateReturnBillFailedState(
            message: BillingRepository.messageOf(
              json,
              "Failed to save return bill (${response.statusCode})",
            ),
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of CreateReturnBillFailedState : $error");
      emit(
        const CreateReturnBillFailedState(message: "Couldn't reach the server"),
      );
    }
  }

  ///****************************************************
  Future<void> mapVoidReturnBillEvent(
    VoidReturnBillEvent event,
    Emitter<ReturnBillState> emit,
  ) async {
    try {
      emit(const VoidReturnBillLoadingState());

      final response = await returnBillDao.voidCreditNote(
        id: event.id,
        body: {
          'warehouse_id': AppSession.warehouseId,
          'updated_by': AppSession.userId,
        },
      );

      if (BillingRepository.ok(response)) {
        emit(VoidReturnBillSuccessState(id: event.id));
      } else {
        emit(
          VoidReturnBillFailedState(
            message: BillingRepository.messageOf(
              BillingRepository.decode(response),
              "Failed to void return bill (${response.statusCode})",
            ),
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of VoidReturnBillFailedState : $error");
      emit(
        const VoidReturnBillFailedState(message: "Couldn't reach the server"),
      );
    }
  }
}
