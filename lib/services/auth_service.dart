import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    // Escuchar cambios de sesión
    _supabase.auth.onAuthStateChange.listen((data) async {
      final AuthChangeEvent event = data.event;
      if (event == AuthChangeEvent.signedIn || event == AuthChangeEvent.tokenRefreshed) {
        await fetchUserRole();
      } else if (event == AuthChangeEvent.signedOut) {
        _currentRole = 'EMPLEADO'; // Reset
        notifyListeners();
      }
    });
  }

  final _supabase = Supabase.instance.client;
  
  // Cache del Rol
  String _currentRole = 'EMPLEADO'; // Default cauteloso
  String get currentRole => _currentRole;
  
  bool get isAdmin => _currentRole == 'ADMIN';

  Stream<AuthState> get onAuthStateChange => _supabase.auth.onAuthStateChange;

  User? getCurrentUser() => _supabase.auth.currentUser;

  Future<AuthResponse> signInWithEmail(String email, String password) async {
    final res = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
    await fetchUserRole();
    return res;
  }

  Future<AuthResponse> signUpWithEmail(String email, String password) async {
    return await _supabase.auth.signUp(
      email: email,
      password: password,
    );
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  Future<void> fetchUserRole() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    try {
      final response = await _supabase
          .from('profiles')
          .select('roles(name)')
          .eq('id', user.id)
          .single();
      
      final roleName = response['roles']?['name'] as String?;
      if (roleName != null) {
        _currentRole = roleName;
        debugPrint('====== ROL DEL USUARIO ACTUAL: $_currentRole ======');
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error obteniendo el rol del usuario: $e');
    }
  }
}
