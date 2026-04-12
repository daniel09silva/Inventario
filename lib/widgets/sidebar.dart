import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';

class AppSidebar extends StatelessWidget {
  const AppSidebar({super.key});

  @override
  Widget build(BuildContext context) {
    final currentRoute = GoRouterState.of(context).matchedLocation;
    final authService = context.watch<AuthService>();
    final isAdmin = authService.isAdmin;

    return Drawer(
      backgroundColor: AppTheme.surfaceColor,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            width: double.infinity,
            color: AppTheme.backgroundColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.inventory_2, size: 48, color: AppTheme.primaryColor),
                const SizedBox(height: 16),
                Text(
                  'INVENTARIO',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    letterSpacing: 2,
                    color: AppTheme.primaryColor,
                  ),
                ),
                Text(
                  Supabase.instance.client.auth.currentUser?.email ?? 'Usuario',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  authService.currentRole,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: isAdmin ? AppTheme.accentOrange : AppTheme.accentBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _buildNavItem(
                  context,
                  title: 'Dashboard',
                  icon: Icons.dashboard_outlined,
                  route: '/',
                  isActive: currentRoute == '/',
                ),
                _buildNavItem(
                  context,
                  title: 'Productos',
                  icon: Icons.qr_code_2_outlined,
                  route: '/products',
                  isActive: currentRoute.startsWith('/products'),
                ),
                _buildNavItem(
                  context,
                  title: 'Categorías',
                  icon: Icons.category_outlined,
                  route: '/categories',
                  isActive: currentRoute.startsWith('/categories'),
                ),
                _buildNavItem(
                  context,
                  title: 'Movimientos',
                  icon: Icons.sync_alt_outlined,
                  route: '/transactions',
                  isActive: currentRoute.startsWith('/transactions'),
                ),
                _buildNavItem(
                  context,
                  title: 'Flujo de Ventas',
                  icon: Icons.point_of_sale_outlined,
                  route: '/sales-flow',
                  isActive: currentRoute.startsWith('/sales-flow'),
                ),
                if (isAdmin) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Text('ADMINISTRACIÓN', style: TextStyle(
                      color: AppTheme.textSecondary, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2
                    )),
                  ),
                  _buildNavItem(
                    context,
                    title: 'Usuarios',
                    icon: Icons.people_alt_outlined,
                    route: '/admin/users',
                    isActive: currentRoute.startsWith('/admin/users'),
                  ),
                  _buildNavItem(
                    context,
                    title: 'Roles y Permisos',
                    icon: Icons.security_rounded,
                    route: '/admin/roles',
                    isActive: currentRoute.startsWith('/admin/roles'),
                  ),
                ],
              ],
            ),
          ),
          const Divider(color: AppTheme.backgroundColor, thickness: 2),
          ListTile(
            leading: const Icon(Icons.logout, color: AppTheme.errorColor),
            title: const Text('Cerrar Sesión', style: TextStyle(color: AppTheme.errorColor)),
            onTap: () async {
              await Supabase.instance.client.auth.signOut();
              if (context.mounted) {
                context.go('/login');
              }
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildNavItem(
    BuildContext context, {
    required String title,
    required IconData icon,
    required String route,
    required bool isActive,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: isActive ? AppTheme.primaryColor.withOpacity(0.15) : Colors.transparent,
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: isActive ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isActive ? AppTheme.primaryColor : AppTheme.textPrimaryColor,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        onTap: () => context.go(route),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
