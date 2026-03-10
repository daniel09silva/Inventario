import 'package:flutter/material.dart';
import '../../widgets/sidebar.dart';
import '../../core/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../widgets/confirm_dialog.dart';
import 'role_form_modal.dart';

class RolesScreen extends StatefulWidget {
  const RolesScreen({super.key});

  @override
  State<RolesScreen> createState() => _RolesScreenState();
}

class _RolesScreenState extends State<RolesScreen> {
  final _client = Supabase.instance.client;
  bool _isLoading = true;
  List<dynamic> _roles = [];

  @override
  void initState() {
    super.initState();
    _loadRoles();
  }

  Future<void> _loadRoles() async {
    setState(() => _isLoading = true);
    try {
      final response = await _client
          .from('roles')
          .select('*, role_permissions(permissions(name))')
          .order('name');
      
      _roles = response;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar roles: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteRole(dynamic role) async {
    if (role['name'] == 'ADMIN' || role['name'] == 'EMPLEADO') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No puedes eliminar roles del sistema'), backgroundColor: AppTheme.errorColor),
      );
      return;
    }

    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Eliminar Rol',
      content: '¿Estás seguro de que deseas eliminar el rol "${role['name']}"? Los usuarios con este rol perderán acceso.',
    );

    if (confirmed == true && mounted) {
      setState(() => _isLoading = true);
      try {
        await _client.from('roles').delete().eq('id', role['id']);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Rol eliminado correctamente'), backgroundColor: AppTheme.accentGreen),
          );
        }
        _loadRoles();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.errorColor),
          );
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppSidebar(),
      appBar: AppBar(
        title: const Text('Gestión de Roles'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadRoles),
          const SizedBox(width: 16),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await RoleFormModal.show(context);
          if (result == true) {
            _loadRoles();
          }
        },
        icon: const Icon(Icons.security_rounded),
        label: const Text('Nuevo Rol'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadRoles,
              color: AppTheme.accentGreen,
              child: _roles.isEmpty
                  ? const Center(child: Text('No hay roles registrados', style: TextStyle(color: AppTheme.textSecondary)))
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      itemCount: _roles.length,
                      itemBuilder: (context, index) {
                        final role = _roles[index];
                        final isSystemRole = role['name'] == 'ADMIN' || role['name'] == 'EMPLEADO';
                        final permissionsList = (role['role_permissions'] as List<dynamic>?)
                            ?.map((rp) => rp['permissions']?['name'] as String?)
                            .where((p) => p != null)
                            .toList() ?? [];

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppTheme.bgCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: isSystemRole ? AppTheme.accentBlue.withOpacity(0.5) : AppTheme.borderColor),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isSystemRole ? AppTheme.accentBlue.withOpacity(0.1) : AppTheme.bgCardHover,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isSystemRole ? Icons.shield_rounded : Icons.shield_outlined,
                                  color: isSystemRole ? AppTheme.accentBlue : AppTheme.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          role['name'],
                                          style: const TextStyle(color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.bold),
                                        ),
                                        if (isSystemRole) ...[
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppTheme.accentBlue.withOpacity(0.2),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: const Text('SISTEMA', style: TextStyle(color: AppTheme.accentBlue, fontSize: 9, fontWeight: FontWeight.bold)),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      role['description'] ?? 'Sin descripción',
                                      style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: permissionsList.map<Widget>((permName) {
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.backgroundColor,
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: AppTheme.borderColor),
                                          ),
                                          child: Text(
                                            permName!,
                                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_rounded, color: AppTheme.accentBlue, size: 20),
                                    onPressed: () async {
                                      final result = await RoleFormModal.show(context, role: role);
                                      if (result == true) _loadRoles();
                                    },
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                  ),
                                  if (!isSystemRole)
                                    IconButton(
                                      icon: const Icon(Icons.delete_rounded, color: AppTheme.errorColor, size: 20),
                                      onPressed: () => _deleteRole(role),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                    ),
                                ],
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
