import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:pos_billing/dao/auth_dao.dart';
import 'package:pos_billing/models/auth/auth_session_model.dart';
import 'package:pos_billing/helper/app_log.dart';

part 'login_event.dart';
part 'login_state.dart';

class LoginBloc extends Bloc<LoginEvent, LoginState> {
  late AuthDao authDao;

  LoginBloc() : super(LoginInitial()) {
    authDao = AuthDao();

    on<LoginSubmitEvent>((event, emit) async {
      await mapLoginSubmitEvent(event, emit);
    });
  }

  /// Invisible characters (zero-width space / joiners, BOM) picked up when an address is
  /// copy-pasted make the backend see a different email – strip them, same as the web.
  static String cleanEmail(String v) =>
      v.replaceAll(RegExp('[​-‍⁠﻿]'), '').trim();

  ///****************************************************
  Future<void> mapLoginSubmitEvent(
    LoginSubmitEvent event,
    Emitter<LoginState> emit,
  ) async {
    try {
      emit(const LoginLoadingState());

      final response = await authDao.login(
        email: cleanEmail(event.email),
        password: event.password,
        warehouseCode: event.warehouseCode.trim(),
      );

      dynamic json;
      try {
        json = jsonDecode(response.body);
      } catch (_) {
        json = null;
      }
      final data = json is Map && json['data'] is Map
          ? Map<String, dynamic>.from(json['data'])
          : null;

      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          data != null &&
          data['token'] != null) {
        emit(LoginSuccessState(session: AuthSessionModel.fromLogin(data)));
      } else {
        final m = json is Map ? (json['error'] ?? json['message']) : null;
        emit(
          LoginFailedState(
            message: m is String && m.isNotEmpty
                ? m
                : response.statusCode == 401
                ? 'Invalid email or password'
                : 'Login failed (${response.statusCode})',
          ),
        );
      }
    } catch (error) {
      AppLog.d("The error of LoginFailedState : $error");
      emit(
        const LoginFailedState(
          message: "Couldn't reach the server. Check your internet connection.",
        ),
      );
    }
  }
}
