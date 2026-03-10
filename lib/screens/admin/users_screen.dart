import 'package:flutter/material.dart';
import '../../widgets/sidebar.dart';
import '../../core/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'create_user_modal.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  final _client = Supabase.instance.client;
  bool _isLoading = true;
  List<dynamic> _users = [];

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    try {
      final response = await _client
          .from('profiles')
          .select('*, roles(name)')
          .order('created_at', ascending: false);
      _users = response;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar usuarios: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showEditRoleDialog(dynamic user) async {
    final currentRoleName = user['roles']?['name'] ?? 'EMPLEADO';
    String selectedRole = currentRoleName;

    final rolesData = await _client.from('roles').select();
    final List<dynamic> rolesList = rolesData;

    if (!mounted) return;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateBuilder) {
            return AlertDialog(
              backgroundColor: AppTheme.bgCard,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppTheme.borderColor),
              ),
              title: const Text('Cambiar Rol',
                  style: TextStyle(color: AppTheme.textPrimary)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Usuario: ${user['email']}',
                      style: const TextStyle(
                          color: AppTheme.textSecondary, fontSize: 13)),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    dropdownColor: AppTheme.bgCardHover,
                    value: selectedRole,
                    decoration:
                        const InputDecoration(labelText: 'Nuevo Rol'),
                    items: rolesList.map<DropdownMenuItem<String>>((r) {
                      return DropdownMenuItem<String>(
                        value: r['name'],
                        child: Text(r['name'],
                            style: const TextStyle(
                                color: AppTheme.textPrimary)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null)
                        setStateBuilder(() => selectedRole = val);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancelar',
                      style:
                          TextStyle(color: AppTheme.textSecondaryColor)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    try {
                      final targetRole = rolesList
                          .firstWhere((r) => r['name'] == selectedRole);
                      await _client
                          .from('profiles')
                          .update({'role_id': targetRole['id']}).eq(
                              'id', user['id']);
                      if (context.mounted)
                        Navigator.of(context).pop(true);
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text('Error: $e'),
                            backgroundColor: AppTheme.errorColor),
                      );
                    }
                  },
                  child: const Text('Guardar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result == true) {
      _loadUsers();
    }
  }

  Future<void> _resetPassword(String userId, String email) async {
    final passwordController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.borderColor),
        ),
        title: const Text('Restablecer Contraseña',
            style: TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.bold)),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Usuario: $email',
                  style: const TextStyle(
                      color: AppTheme.textSecondary, fontSize: 13)),
              const SizedBox(height: 16),
              TextFormField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nueva contraseña *',
                  prefixIcon: Icon(Icons.lock_rounded,
                      size: 20, color: AppTheme.textSecondary),
                ),
                validator: (val) {
                  if (val == null || val.isEmpty) return 'Requerido';
                  if (val.length < 6) return 'Mínimo 6 caracteres';
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar',
                style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.lock_reset, size: 18),
            label: const Text('Restablecer'),
            onPressed: () {
              if (formKey.currentState!.validate())
                Navigator.of(context).pop(true);
            },
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await _client.rpc('admin_reset_password', params: {
        'target_user_id': userId,
        'new_password': passwordController.text,
      });
      passwordController.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Contraseña restablecida correctamente'),
            backgroundColor: AppTheme.accentGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'),
              backgroundColor: AppTheme.errorColor),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppSidebar(),
      appBar: AppBar(
        title: const Text('Usuarios'),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh), onPressed: _loadUsers),
          const SizedBox(width: 16),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await CreateUserModal.show(context);
          if (result == true) _loadUsers();
        },
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Nuevo Usuario'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadUsers,
              color: AppTheme.accentGreen,
              child: _users.isEmpty
                  ? const Center(
                      child: Text('No hay usuarios registrados',
                          style: TextStyle(
                              color: AppTheme.textSecondary)))
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      itemCount: _users.length,
                      itemBuilder: (context, index) {
                        final user = _users[index];
                        final roleName =
                            user['roles']?['name'] ?? 'DESCONOCIDO';
                        final isAdmin = roleName == 'ADMIN';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.bgCard,
                            borderRadius: BorderRadius.circular(14),
                            border:
                                Border.all(color: AppTheme.borderColor),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: isAdmin
                                        ? AppTheme.accentOrange
                                            .withOpacity(0.2)
                                        : AppTheme.accentBlue
                                            .withOpacity(0.2),
                                    child: Icon(
                                      isAdmin
                                          ? Icons.admin_panel_settings_rounded
                                          : Icons.person_rounded,
                                      color: isAdmin
                                          ? AppTheme.accentOrange
                                          : AppTheme.accentBlue,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user['email'] ?? 'Sin correo',
                                          style: const TextStyle(
                                              color: AppTheme.textPrimary,
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: isAdmin
                                                ? AppTheme.accentOrange
                                                    .withOpacity(0.2)
                                                : AppTheme.accentBlue
                                                    .withOpacity(0.2),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            roleName,
                                            style: TextStyle(
                                              color: isAdmin
                                                  ? AppTheme.accentOrange
                                                  : AppTheme.accentBlue,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 1,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit_rounded,
                                        color: AppTheme.textSecondary,
                                        size: 20),
                                    tooltip: 'Cambiar rol',
                                    onPressed: () =>
                                        _showEditRoleDialog(user),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const Divider(height: 1, color: AppTheme.borderColor),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.lock_reset, size: 18),
                                label: const Text('Restablecer Contraseña'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.accentOrange,
                                  side: BorderSide(color: AppTheme.accentOrange.withOpacity(0.5)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () => _resetPassword(
                                    user['id'],
                                    user['email'] ?? ''),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}