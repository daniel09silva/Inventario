import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';

class AuthService extends ChangeNotifier {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal() {
    // Si ya hay sesión activa al iniciar la app, cargar datos
    if (_supabase.auth.currentUser != null) {
      fetchUserData();
    }

    // Escuchar cambios de sesión
    _supabase.auth.onAuthStateChange.listen((data) async {
      final AuthChangeEvent event = data.event;
      if (event == AuthChangeEvent.signedIn || event == AuthChangeEvent.tokenRefreshed) {
        await fetchUserData();
      } else if (event == AuthChangeEvent.signedOut) {
        _currentRole = 'EMPLEADO';
        _currentEmpresaId = null;
        _currentEmpresaNombre = null;
        notifyListeners();
      }
    });
  }

  final _supabase = Supabase.instance.client;
  
  // Cache del Rol y Empresa
  bool _isInitializing = false;
  String _currentRole = 'EMPLEADO';
  String? _currentEmpresaId;
  String? _currentEmpresaNombre;

  bool get isInitializing => _isInitializing;
  String get currentRole => _currentRole;
  String? get currentEmpresaId => _currentEmpresaId;
  String? get currentEmpresaNombre => _currentEmpresaNombre;
  
  bool get isAdmin => _currentRole == 'ADMIN';
  bool get hasEmpresa => _currentEmpresaId != null;

  Stream<AuthState> get onAuthStateChange => _supabase.auth.onAuthStateChange;

  User? getCurrentUser() => _supabase.auth.currentUser;

  Future<AuthResponse> signInWithEmail(String email, String password) async {
    final res = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
    await fetchUserData();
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

Future<void> fetchUserData() async {
  final user = _supabase.auth.currentUser;
  if (user == null) {
    debugPrint('====== fetchUserData: user es NULL ======');
    return;
  }

  debugPrint('====== fetchUserData: buscando perfil para user.id=${user.id} ======');

  _isInitializing = true;
  notifyListeners();

  try {
    final response = await _supabase
        .from('profiles')
        .select('role_id, empresa_id, empresas(nombre), roles(name)')
        .eq('id', user.id)
        .single();

    debugPrint('====== fetchUserData response: $response ======');

    _currentRole = (response['roles']?['name'] as String?)?.toUpperCase() ?? 'EMPLEADO';
    _currentEmpresaId = response['empresa_id'] as String?;
    _currentEmpresaNombre = response['empresas']?['nombre'] as String?;

    debugPrint('====== SESSION: Empresa: $_currentEmpresaNombre ($_currentEmpresaId) | Rol: $_currentRole ======');
  } catch (e) {
    debugPrint('====== fetchUserData ERROR: $e ======');
  } finally {
    _isInitializing = false;
    notifyListeners();
  }
}
}
