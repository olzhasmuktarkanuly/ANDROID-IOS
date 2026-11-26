import 'package:flutter_bloc/flutter_bloc.dart';
import 'auth_state.dart';

/// Машина состояний авторизации:
/// AuthInitial -> AuthLoading -> AuthSuccess | AuthError
class AuthCubit extends Cubit<AuthState> {
  AuthCubit() : super(const AuthInitial());

  static const String _validEmail = 'student@narxoz.kz';
  static const String _validPassword = '123456';

  Future<void> login(String email, String password) async {
    emit(const AuthLoading());

    // имитация запроса на сервер
    await Future.delayed(const Duration(seconds: 2));
    if (isClosed) return;

    final cleanEmail = email.trim().toLowerCase();

    if (cleanEmail.isEmpty || password.isEmpty) {
      emit(const AuthError('Please enter email and password'));
    } else if (cleanEmail == _validEmail && password == _validPassword) {
      final name = cleanEmail.split('@').first;
      emit(AuthSuccess(
        username: '${name[0].toUpperCase()}${name.substring(1)}',
        email: cleanEmail,
      ));
    } else {
      emit(const AuthError('Invalid email or password'));
    }
  }

  void logout() => emit(const AuthInitial());
}
