import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/datasources/auth_service.dart';

enum AuthGateStatus { checking, unauthenticated, signingIn, authenticated }

class AuthGateState extends Equatable {
  const AuthGateState({
    this.status = AuthGateStatus.checking,
    this.user,
    this.errorMessage,
  });

  final AuthGateStatus status;
  final AuthUserInfo? user;
  final String? errorMessage;

  bool get isAuthenticated =>
      status == AuthGateStatus.authenticated && user != null;

  AuthGateState copyWith({
    AuthGateStatus? status,
    AuthUserInfo? user,
    bool clearUser = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthGateState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, user, errorMessage];
}

/// Manages mandatory Google authentication before granting access to Studio features.
class AuthCubit extends Cubit<AuthGateState> {
  AuthCubit({required AuthService authService})
    : _authService = authService,
      super(
        authService.currentUser != null
            ? AuthGateState(
                status: AuthGateStatus.authenticated,
                user: authService.currentUser,
              )
            : const AuthGateState(status: AuthGateStatus.unauthenticated),
      ) {
    _sub = _authService.authStateChanges.listen((user) {
      if (state.status == AuthGateStatus.signingIn) return;
      if (user != null) {
        emit(AuthGateState(status: AuthGateStatus.authenticated, user: user));
      } else {
        emit(const AuthGateState(status: AuthGateStatus.unauthenticated));
      }
    });
  }

  final AuthService _authService;
  StreamSubscription<AuthUserInfo?>? _sub;

  Future<void> signInWithGoogle() async {
    if (state.status == AuthGateStatus.signingIn) return;
    emit(state.copyWith(status: AuthGateStatus.signingIn, clearError: true));
    try {
      final user = await _authService.signInWithGoogle();
      emit(AuthGateState(status: AuthGateStatus.authenticated, user: user));
    } catch (e) {
      final msg = e.toString().replaceFirst('Bad state: ', '').trim();
      emit(
        state.copyWith(
          status: AuthGateStatus.unauthenticated,
          clearUser: true,
          errorMessage: msg.isEmpty
              ? 'Google sign-in failed. Please retry.'
              : msg,
        ),
      );
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    emit(const AuthGateState(status: AuthGateStatus.unauthenticated));
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
