import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_event.dart';
import 'auth_state.dart' as local;

class AuthBloc extends Bloc<AuthEvent, local.AuthState> {
  final FlutterSecureStorage _storage;
  final FirebaseAuth _auth;
  static const String _apiKeyField = 'gemini_api_key';
  
  StreamSubscription<User?>? _authSubscription;

  AuthBloc({
    FlutterSecureStorage? storage,
    FirebaseAuth? firebaseAuth,
  })  : _storage = storage ?? const FlutterSecureStorage(),
        _auth = firebaseAuth ?? FirebaseAuth.instance,
        super(const local.AuthState()) {
    
    _authSubscription = _auth.authStateChanges().listen((user) {
      add(AuthStateChangedEvent(user != null));
    });

    on<AuthStateChangedEvent>((event, emit) {
      emit(state.copyWith(isAuthenticated: event.isAuthenticated, errorMessage: null));
    });

    on<ClearErrorEvent>((event, emit) {
      emit(state.copyWith(errorMessage: null));
    });

    on<LoadSettingsEvent>((event, emit) async {
      emit(state.copyWith(isLoading: true));
      final apiKey = await _storage.read(key: _apiKeyField);
      final user = _auth.currentUser;
      
      emit(state.copyWith(
        apiKey: apiKey, 
        isLoading: false,
        isAuthenticated: user != null,
      ));
    });

    on<UpdateApiKeyLibraryEvent>((event, emit) async {
      await _storage.write(key: _apiKeyField, value: event.apiKey);
      emit(state.copyWith(apiKey: event.apiKey));
    });

    on<ToggleBioAuthEvent>((event, emit) {
      emit(state.copyWith(bioAuthEnabled: !state.bioAuthEnabled));
    });

    on<LoginEvent>((event, emit) async {
      emit(state.copyWith(isLoading: true, errorMessage: null));
      try {
        await _auth.signInWithEmailAndPassword(
          email: event.email,
          password: event.password,
        );
      } on FirebaseAuthException catch (e) {
        String msg = 'Authentication failed. ';
        if (e.code == 'user-not-found') {
          msg += 'Definition: Account not found. Fix: Please check your email or sign up.';
        } else if (e.code == 'wrong-password') {
          msg += 'Definition: Invalid credentials. Fix: Verify your password or reset it.';
        } else if (e.code == 'network-request-failed') {
          msg += 'Definition: Connectivity issue. Fix: Please check your internet connection.';
        } else {
          msg += 'Definition: ${e.message}. Fix: Please try again later.';
        }
        emit(state.copyWith(isLoading: false, errorMessage: msg));
      } catch (e) {
        emit(state.copyWith(isLoading: false, errorMessage: 'An unexpected error occurred. Definition: System anomaly. Fix: Restart the app.'));
      }
    });

    on<SignOutEvent>((event, emit) async {
      await _auth.signOut();
      emit(state.copyWith(isAuthenticated: false, errorMessage: null));
    });

    on<CreateAccountEvent>((event, emit) async {
      emit(state.copyWith(isLoading: true, errorMessage: null));
      try {
        final credential = await _auth.createUserWithEmailAndPassword(
          email: event.email,
          password: event.password,
        );
        if (credential.user != null) {
          await credential.user!.updateDisplayName(event.name);
        }
      } on FirebaseAuthException catch (e) {
        String msg = 'Sign up failed. ';
        if (e.code == 'email-already-in-use') {
          msg += 'Definition: Account exists. Fix: Use a different email or sign in.';
        } else if (e.code == 'weak-password') {
          msg += 'Definition: Password too simple. Fix: Use at least 6 characters with numbers.';
        } else {
          msg += 'Definition: ${e.message}. Fix: Ensure your information is correct.';
        }
        emit(state.copyWith(isLoading: false, errorMessage: msg));
      } catch (e) {
        emit(state.copyWith(isLoading: false, errorMessage: 'Could not create account. Definition: Server rejection. Fix: Verify details and retry.'));
      }
    });

    on<DeleteAccountEvent>((event, emit) async {
      emit(state.copyWith(isLoading: true, errorMessage: null));
      try {
        await _auth.currentUser?.delete();
        await _storage.deleteAll();
        emit(const local.AuthState(
          isAuthenticated: false,
          isLoading: false,
        ));
      } on FirebaseAuthException catch (e) {
        String msg = 'Deletion blocked. ';
        if (e.code == 'requires-recent-login') {
          msg += 'Definition: Security barrier. Fix: Sign out and sign in again before deleting.';
        } else {
          msg += 'Definition: ${e.message}. Fix: Contact support if this persists.';
        }
        emit(state.copyWith(isLoading: false, errorMessage: msg));
      } catch (e) {
        emit(state.copyWith(isLoading: false, errorMessage: 'Could not delete account. Definition: API error. Fix: Check session status.'));
      }
    });

    on<ChangePasswordEvent>((event, emit) async {
      emit(state.copyWith(isLoading: true, errorMessage: null));
      try {
        await _auth.currentUser?.updatePassword(event.newPassword);
        emit(state.copyWith(isLoading: false));
      } on FirebaseAuthException catch (e) {
        String msg = 'Update failed. ';
        if (e.code == 'requires-recent-login') {
          msg += 'Definition: Security barrier. Fix: Re-authenticate to update your password.';
        } else {
          msg += 'Definition: ${e.message}. Fix: Try a more secure password.';
        }
        emit(state.copyWith(isLoading: false, errorMessage: msg));
      } catch (e) {
        emit(state.copyWith(isLoading: false, errorMessage: 'Could not update password. Definition: Session error. Fix: Sign in again.'));
      }
    });
  }

  @override
  Future<void> close() {
    _authSubscription?.cancel();
    return super.close();
  }
}
