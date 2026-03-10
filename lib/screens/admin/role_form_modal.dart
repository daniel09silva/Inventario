import 'package:flutter/material.dart';
import '../../core/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RoleFormModal extends StatefulWidget {
  final dynamic role;

  const RoleFormModal({super.key, this.role});

  static Future<bool?> show(BuildContext context, {dynamic role}) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => RoleFormModal(role: role),
    );
  }

  @override
  State<RoleFormModal> createState() => _RoleFormModalState();
}

class _RoleFormModalState extends State<RoleFormModal> {
  final _client = Supabase.instance.client;
  final _formKey = GlobalKey<FormState>();
  
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  
  bool _isLoading = true;
  bool _isSaving = false;
  
  List<dynamic> _allPermissions = [];
  final Set<String> _selectedPermissions = {};

  bool get _isEditMode => widget.role != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.role?['name'] ?? '');
    _descCtrl = TextEditingController(text: widget.role?['description'] ?? '');
    
    // Si estamos editando un rol del sistema, no podemos cambiar su nombre
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      // Cargar todos los permisos disponibles
      final permResponse = await _client.from('permissions').select('*').order('name');
      _allPermissions = permResponse;

      // Si es edición, pre-marcar los permisos que ya tiene el rol
      if (_isEditMode) {
        final currentPerms = (widget.role['role_permissions'] as List<dynamic>?)
            ?.map((rp) => rp['permissions']?['id'] as String?)
            .where((p) => p != null)
            .toList() ?? [];
            
        for (var permId in currentPerms) {
          _selectedPermissions.add(permId!);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al cargar permisos: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveRole() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isSaving = true);
    try {
      String roleId;
      
      if (_isEditMode) {
        roleId = widget.role['id'];
        
        final isSystemRole = widget.role['name'] == 'ADMIN' || widget.role['name'] == 'EMPLEADO';
        
        if (!isSystemRole) {
          await _client.from('roles').update({
            'name': _nameCtrl.text.trim().toUpperCase(),
            'description': _descCtrl.text.trim(),
          }).eq('id', roleId);
        } else {
          await _client.from('roles').update({
            'description': _descCtrl.text.trim(),
          }).eq('id', roleId);
        }
        
        // Limpiar permisos actuales
        await _client.from('role_permissions').delete().eq('role_id', roleId);
      } else {
        // Crear nuevo rol
        final response = await _client.from('roles').insert({
          'name': _nameCtrl.text.trim().toUpperCase(),
          'description': _descCtrl.text.trim(),
        }).select('id').single();
        
        roleId = response['id'];
      }

      // Insertar nuevos permisos marcados
      if (_selectedPermissions.isNotEmpty) {
        final newPermissions = _selectedPermissions.map((permId) => {
          'role_id': roleId,
          'permission_id': permId,
        }).toList();
        
        await _client.from('role_permissions').insert(newPermissions);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rol guardado exitosamente'), backgroundColor: AppTheme.accentGreen),
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al guardar: $e'), backgroundColor: AppTheme.errorColor),
        );
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSystemRole = _isEditMode && (widget.role['name'] == 'ADMIN' || widget.role['name'] == 'EMPLEADO');

    return AlertDialog(
      backgroundColor: AppTheme.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      title: Text(_isEditMode ? 'Editar Rol' : 'Nuevo Rol', style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: double.maxFinite,
        child: _isLoading
            ? const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        readOnly: isSystemRole, // Roles del sistema no pueden cambiar de nombre
                        decoration: InputDecoration(
                          labelText: 'Nombre del Rol *', 
                          hintText: 'Ej: GERENTE',
                          prefixIcon: const Icon(Icons.badge_outlined, color: AppTheme.textSecondary),
                          enabled: !isSystemRole,
                        ),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Requerido' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _descCtrl,
                        decoration: const InputDecoration(labelText: 'Descripción', prefixIcon: Icon(Icons.description_outlined, color: AppTheme.textSecondary)),
                      ),
                      const SizedBox(height: 24),
                      const Text('Permisos Asignados', style: TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _allPermissions.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.borderColor),
                          itemBuilder: (context, index) {
                            final perm = _allPermissions[index];
                            final isSelected = _selectedPermissions.contains(perm['id']);
                            
                            // Si es Administrador, forzamos todos los permisos a true y deshabilitados (solo visualmente)
                            final isEditingAdmin = _isEditMode && widget.role['name'] == 'ADMIN';
                            
                            return CheckboxListTile(
                              title: Text(perm['description'] ?? perm['name'], style: const TextStyle(color: AppTheme.textPrimary, fontSize: 13)),
                              subtitle: Text(perm['name'], style: const TextStyle(color: AppTheme.textSecondary, fontSize: 10)),
                              value: isEditingAdmin ? true : isSelected,
                              activeColor: AppTheme.accentGreen,
                              checkColor: AppTheme.backgroundColor,
                              onChanged: isEditingAdmin ? null : (checked) {
                                setState(() {
                                  if (checked == true) {
                                    _selectedPermissions.add(perm['id']);
                                  } else {
                                    _selectedPermissions.remove(perm['id']);
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
      actions: [
        if (!_isSaving) ...[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: AppTheme.textSecondaryColor)),
          ),
          ElevatedButton(
            onPressed: _saveRole,
            child: const Text('Guardar'),
          ),
        ] else const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
      ],
    );
  }
}
