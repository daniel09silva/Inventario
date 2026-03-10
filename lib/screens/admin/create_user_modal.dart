import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../core/supabase_config.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreateUserModal extends StatefulWidget {
  const CreateUserModal({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const CreateUserModal(),
    );
  }

  @override
  State<CreateUserModal> createState() => _CreateUserModalState();
}

class _CreateUserModalState extends State<CreateUserModal> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  
  bool _isLoading = false;
  String? _selectedRole;
  List<dynamic> _roles = [];

  @override
  void initState() {
    super.initState();
    _loadRoles();
  }

  Future<void> _loadRoles() async {
    final data = await Supabase.instance.client.from('roles').select();
    if (mounted) {
      setState(() {
        _roles = data;
        _selectedRole = _roles.firstWhere((r) => r['name'] == 'EMPLEADO')['name'];
      });
    }
  }

  Future<void> _createUser() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    // 1. Instanciar un cliente secundario asilado
    // Esto previene que el ADMIN actual se desloguee cuando Supabase registre al nuevo usuario.
    final adminAuthClient = SupabaseClient(
      SupabaseConfig.url, 
      SupabaseConfig.anonKey,
      authOptions: const AuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );

    try {
      // 2. Registrar usuario en Auth
      final authResponse = await adminAuthClient.auth.signUp(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text.trim(),
      );

      final newUserId = authResponse.user?.id;
      if (newUserId == null) throw Exception('No se pudo obtener el ID del usuario creado.');

      // 3. Asignarle el rol seleccionado usando el cliente principal (que tiene sesión admin)
      final roleId = _roles.firstWhere((r) => r['name'] == _selectedRole)['id'];
      await Supabase.instance.client
          .from('profiles')
          .update({'role_id': roleId})
          .eq('id', newUserId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Usuario creado exitosamente'), backgroundColor: AppTheme.accentGreen),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
      adminAuthClient.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      title: const Text('Registrar Nuevo Usuario', style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _emailCtrl,
                decoration: const InputDecoration(labelText: 'Correo Electrónico *', prefixIcon: Icon(Icons.email_outlined, color: AppTheme.textSecondary)),
                validator: (val) => val == null || !val.contains('@') ? 'Correo inválido' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Contraseña *', prefixIcon: Icon(Icons.lock_outline, color: AppTheme.textSecondary)),
                validator: (val) => val == null || val.length < 6 ? 'Mínimo 6 caracteres' : null,
              ),
              const SizedBox(height: 16),
              if (_roles.isNotEmpty)
                DropdownButtonFormField<String>(
                  dropdownColor: AppTheme.bgCardHover,
                  value: _selectedRole,
                  decoration: const InputDecoration(labelText: 'Rol Inicial', prefixIcon: Icon(Icons.badge_outlined, color: AppTheme.textSecondary)),
                  items: _roles.map<DropdownMenuItem<String>>((r) {
                    return DropdownMenuItem<String>(
                      value: r['name'],
                      child: Text(r['name'], style: const TextStyle(color: AppTheme.textPrimary)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedRole = val);
                  },
                ),
            ],
          ),
        ),
      ),
      actions: [
        if (!_isLoading) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: AppTheme.textSecondaryColor)),
          ),
          ElevatedButton(
            onPressed: _createUser,
            child: const Text('Crear Usuario'),
          ),
        ] else const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
      ],
    );
  }
}
