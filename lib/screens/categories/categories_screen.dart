import 'package:flutter/material.dart';
import '../../models/category.dart';
import '../../repositories/category_repository.dart';
import '../../widgets/sidebar.dart';
import '../../widgets/confirm_dialog.dart';
import '../../core/theme.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final CategoryRepository _repository = CategoryRepository();
  List<Category> _categories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() => _isLoading = true);
    try {
      _categories = await _repository.getAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showCategoryForm([Category? category]) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: category?.name ?? '');
    final descController = TextEditingController(text: category?.description ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.borderColor),
        ),
        title: Text(
          category == null ? 'Nueva Categoría' : 'Editar Categoría',
          style: const TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nombre *',
                    prefixIcon: Icon(Icons.label_rounded, size: 20, color: AppTheme.textSecondary),
                  ),
                  validator: (val) => val == null || val.isEmpty ? 'Requerido' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(labelText: 'Descripción'),
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: AppTheme.textSecondaryColor)),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              
              final newCategory = Category(
                id: category?.id ?? '', // Supabase ignora el UUID vacío en INSERT
                name: nameController.text.trim(),
                description: descController.text.trim().isEmpty ? null : descController.text.trim(),
              );

              try {
                if (category == null) {
                  await _repository.create(newCategory);
                } else {
                  await _repository.update(newCategory);
                }
                if (context.mounted) Navigator.of(context).pop(true);
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.errorColor),
                  );
                }
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (result == true) {
      _loadCategories();
    }
  }

  Future<void> _deleteCategory(Category category) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Eliminar Categoría',
      content: '¿Estás seguro de que deseas eliminar la categoría "${category.name}"? Los productos asociados podrían verse afectados si no usan cascada.',
    );

    if (confirmed == true && mounted) {
      setState(() => _isLoading = true);
      try {
        await _repository.delete(category.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Categoría eliminada')),
          );
        }
        _loadCategories();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error al eliminar: $e'), backgroundColor: AppTheme.errorColor),
          );
          setState(() => _isLoading = false);
        }
      }
    }
  }

  Widget _buildEmptyState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        SizedBox(height: MediaQuery.of(context).size.height * 0.2),
        const Icon(Icons.category_rounded, color: AppTheme.borderColor, size: 64),
        const SizedBox(height: 16),
        const Center(
          child: Text('No hay categorías registradas', 
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 16, fontWeight: FontWeight.w500)
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppSidebar(),
      appBar: AppBar(
        title: const Text('Categorías'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadCategories),
          const SizedBox(width: 16),
        ],
      ),
      floatingActionButton: context.watch<AuthService>().isAdmin ? FloatingActionButton(
        onPressed: () => _showCategoryForm(),
        child: const Icon(Icons.add),
      ) : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadCategories,
              color: AppTheme.accentGreen,
              child: _categories.isEmpty
                  ? _buildEmptyState()
                  : Center(
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 800),
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(24.0),
                          itemCount: _categories.length,
                          itemBuilder: (context, index) {
                            final category = _categories[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppTheme.bgCard,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.borderColor),
                              ),
                              child: Row(
                                children: [
                                  // Icono de categoría
                                  Container(
                                    width: 44, height: 44,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1A2A3A),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.category_rounded, color: AppTheme.accentBlue, size: 22),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(category.name, style: const TextStyle(
                                          color: AppTheme.textPrimary, fontSize: 15, fontWeight: FontWeight.w700
                                        )),
                                        const SizedBox(height: 2),
                                        if (category.description != null && category.description!.isNotEmpty)
                                          Text(category.description!, style: const TextStyle(
                                            color: AppTheme.textSecondary, fontSize: 13
                                          ))
                                        else
                                          const Text('Sin descripción', style: TextStyle(
                                            color: AppTheme.borderColor, fontSize: 13, fontStyle: FontStyle.italic
                                          )),
                                      ],
                                    ),
                                  ),
                                  // Acciones
                                  if (context.watch<AuthService>().isAdmin)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit_rounded, color: AppTheme.accentBlue, size: 20),
                                          onPressed: () => _showCategoryForm(category),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_rounded, color: AppTheme.accentRed, size: 20),
                                          onPressed: () => _deleteCategory(category),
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
                    ),
            ),
    );
  }
}
