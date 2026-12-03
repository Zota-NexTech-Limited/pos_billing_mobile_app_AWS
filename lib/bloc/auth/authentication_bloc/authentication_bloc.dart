import 'dart:async';
import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/auth_dao.dart';
import 'package:pos_billing/dao/warehouse_dao.dart';
import 'package:pos_billing/helper/session_store.dart';
import 'package:pos_billing/models/auth/auth_session_model.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'authentication_event.dart';
part 'authentication_state.dart';

/// App-wide sign-in state – provided above MaterialApp.
///
///   AppStarted → saved token? → GET /auth/me → (bound store?) GET /warehouse/:id → Authenticated
///   LoggedIn   → (bound store?) GET /warehouse/:id → save → Authenticated
///   Logout / 401 → clear → Unauthenticated
class AuthenticationBloc
    extends Bloc<AuthenticationEvent, AuthenticationState> {
  late AuthDao authDao;
  late WarehouseDao warehouseDao;
  StreamSubscription<void>? _expirySub;

  AuthenticationBloc() : super(const AuthCheckingState()) {
    authDao = AuthDao();
    warehouseDao = WarehouseDao();

    on<AppStartedEvent>((event, emit) async {
      await mapAppStartedEvent(event, emit);
    });

    on<LoggedInEvent>((event, emit) async {
      await mapLoggedInEvent(event, emit);
    });

    on<LogoutEvent>((event, emit) async {
      await SessionStore.clear();
      emit(const UnauthenticatedState(message: 'You have been logged out'));
    });

    on<SessionExpiredEvent>((event, emit) async {
      if (state is UnauthenticatedState) return;
      await SessionStore.clear();
      emit(
        const UnauthenticatedState(
          message: 'Your session has expired. Please sign in again.',
        ),
      );
    });

    _expirySub = SessionStore.onExpired.listen(
      (_) => add(const SessionExpiredEvent()),
    );
  }

  @override
  Future<void> close() {
    _expirySub?.cancel();
    return super.close();
  }

  ///****************************************************
  Future<void> mapAppStartedEvent(
    AppStartedEvent event,
    Emitter<AuthenticationState> emit,
  ) async {
    emit(const AuthCheckingState());
    final saved = await SessionStore.load();
    if (saved == null) {
      emit(const UnauthenticatedState());
      return;
    }
    try {
      final response = await authDao.me();
      if (response.statusCode == 401) {
        await SessionStore.clear();
        emit(
          const UnauthenticatedState(
            message: 'Your session has expired. Please sign in again.',
          ),
        );
        return;
      }
      final json = _decode(response.body);
      final data = json is Map && json['data'] is Map
          ? Map<String, dynamic>.from(json['data'])
          : null;
      if (response.statusCode != 200 || data == null) {
        emit(
          AuthFailedState(
            title: 'Unable to load session',
            message: _message(json) ?? 'Server error (${response.statusCode})',
          ),
        );
        return;
      }
      var session = saved.withMe(data);
      session = await _withWarehouse(session);
      await SessionStore.update(session);
      emit(AuthenticatedState(session: session));
    } on _WarehouseException catch (e) {
      emit(
        AuthFailedState(title: "Couldn't load your store", message: e.message),
      );
    } catch (error) {
      AppLog.d("The error of AppStarted : $error");
      emit(
        const AuthFailedState(
          title: 'Unable to load session',
          message: 'Check your internet connection and try again.',
        ),
      );
    }
  }

  ///****************************************************
  Future<void> mapLoggedInEvent(
    LoggedInEvent event,
    Emitter<AuthenticationState> emit,
  ) async {
    emit(const AuthCheckingState());
    try {
      SessionStore.apply(event.session); // token needed for the store lookup
      final session = await _withWarehouse(event.session);
      await SessionStore.save(session, persist: event.persist);
      emit(AuthenticatedState(session: session));
    } on _WarehouseException catch (e) {
      emit(
        AuthFailedState(title: "Couldn't load your store", message: e.message),
      );
    } catch (error) {
      AppLog.d("The error of LoggedIn : $error");
      emit(
        const AuthFailedState(
          title: "Couldn't load your store",
          message: 'Check your internet connection and try again.',
        ),
      );
    }
  }

  /// A store-bound session loads its store (GET /warehouse/:id). Back-office sessions have none –
  /// never auto-pick one (same as the web).
  Future<AuthSessionModel> _withWarehouse(AuthSessionModel s) async {
    if (s.activeWarehouseId.isEmpty)
      return s.copyWith(warehouseName: '', warehouseCode: '');
    final response = await warehouseDao.getWarehouseById(
      warehouseId: s.activeWarehouseId,
    );
    final json = _decode(response.body);
    final data = json is Map && json['data'] is Map
        ? json['data'] as Map
        : null;
    if (response.statusCode != 200 || data == null) {
      throw _WarehouseException(
        _message(json) ?? 'Server error (${response.statusCode})',
      );
    }
    return s.copyWith(
      warehouseName: data['warehouse_name']?.toString() ?? '',
      warehouseCode: data['warehouse_code']?.toString() ?? '',
    );
  }

  static dynamic _decode(String body) {
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  static String? _message(dynamic json) {
    if (json is! Map) return null;
    final m = json['error'] ?? json['message'];
    return m is String && m.isNotEmpty ? m : null;
  }
}

class _WarehouseException implements Exception {
  final String message;
  const _WarehouseException(this.message);
}
