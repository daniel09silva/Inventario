import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:go_router/go_router.dart';
import '../services/theme_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

class ConfiguracionScreen extends StatefulWidget {
  const ConfiguracionScreen({super.key});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen> {
  final _passwordController = TextEditingController();
  bool _isLoading = false;

  Future<void> _cambiarPassword() async {
    final nuevaPassword = _passwordController.text.trim();
    if (nuevaPassword.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La contraseña debe tener al menos 6 caracteres.')));
      return;
    }

    setState(() => _isLoading = true);
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(
        password: nuevaPassword,
      ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contraseña actualizada correctamente.')));
        _passwordController.clear();
      }
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error inesperado: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _logout() async {
    await AuthService().signOut();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final themeService = context.watch<ThemeService>();
    final isDark = themeService.isDarkMode;

    final authService = AuthService();
    final userEmail = Supabase.instance.client.auth.currentUser?.email ?? '';
    final empresaNombre = authService.currentEmpresaNombre ?? '';
    final rol = authService.currentRole ?? '';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configuración'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── PERFIL DE USUARIO ──────────────────────────────────
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppTheme.accentGreen.withValues(alpha: 0.15), AppTheme.accentBlue.withValues(alpha: 0.08)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.accentGreen.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppTheme.accentGreen.withValues(alpha: 0.2),
                    child: Text(
                      userEmail.isNotEmpty ? userEmail[0].toUpperCase() : '?',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.accentGreen),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(userEmail, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), overflow: TextOverflow.ellipsis),
                        if (empresaNombre.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(empresaNombre, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ── APARIENCIA ─────────────────────────────────────────
            _buildSectionTitle('Apariencia', Icons.palette_outlined),
            const SizedBox(height: 10),
            Card(
              child: SwitchListTile(
                title: const Text('Modo Oscuro'),
                subtitle: Text(isDark ? 'Activado' : 'Desactivado', style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                value: isDark,
                onChanged: (val) => themeService.toggleTheme(val),
                activeColor: AppTheme.accentGreen,
                secondary: Icon(isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined, color: isDark ? AppTheme.accentGreen : AppTheme.accentOrange),
              ),
            ),
            const SizedBox(height: 24),

            // ── SEGURIDAD ──────────────────────────────────────────
            _buildSectionTitle('Seguridad', Icons.security_outlined),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Cambiar Contraseña', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Nueva Contraseña',
                        hintText: 'Mínimo 6 caracteres',
                        prefixIcon: Icon(Icons.lock_outline),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _cambiarPassword,
                      child: _isLoading
                          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                          : const Text('Actualizar Contraseña'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // ── SESIÓN ─────────────────────────────────────────────
            _buildSectionTitle('Sesión', Icons.manage_accounts_outlined),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.logout_rounded, color: AppTheme.accentRed),
                title: const Text('Cerrar Sesión', style: TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.w600)),
                subtitle: const Text('Salir de tu cuenta actual', style: TextStyle(fontSize: 12)),
                onTap: _logout,
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.textSecondary, letterSpacing: 0.8),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }
}
