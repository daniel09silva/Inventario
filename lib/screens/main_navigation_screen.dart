import 'package:flutter/material.dart';
import 'dashboard_pos_screen.dart';
import 'ventas_screen.dart';
import 'inventario_screen.dart';
import 'reportes_screen.dart';
import 'pedidos_screen.dart';
import 'configuracion_screen.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

// ── Modelo de item de navegación ───────────────────────────────────────────
class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem({required this.icon, required this.activeIcon, required this.label});
}

const List<_NavItem> _navItems = [
  _NavItem(icon: Icons.dashboard_outlined,    activeIcon: Icons.dashboard_rounded,      label: 'Dashboard'),
  _NavItem(icon: Icons.shopping_cart_outlined, activeIcon: Icons.shopping_cart_rounded,  label: 'Ventas'),
  _NavItem(icon: Icons.assignment_outlined,   activeIcon: Icons.assignment_rounded,     label: 'Pedidos'),
  _NavItem(icon: Icons.inventory_2_outlined,  activeIcon: Icons.inventory_2_rounded,    label: 'Inventario'),
  _NavItem(icon: Icons.bar_chart_outlined,    activeIcon: Icons.bar_chart_rounded,      label: 'Reportes'),
  _NavItem(icon: Icons.settings_outlined,     activeIcon: Icons.settings_rounded,       label: 'Ajustes'),
];

// ──────────────────────────────────────────────────────────────────────────
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => MainNavigationScreenState();
}

class MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;

  static const List<Widget> _screens = [
    DashboardPosScreen(),
    VentasScreen(),
    PedidosScreen(),
    InventarioScreen(),
    ReportesScreen(),
    ConfiguracionScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  /// Permite que otras pantallas cambien de tab programáticamente
  void changeTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final authService = context.watch<AuthService>();

    if (authService.isInitializing) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/images/Login.png', height: 120)
                  .animate()
                  .shimmer(duration: 2.seconds),
              const SizedBox(height: 32),
              const CircularProgressIndicator(color: AppTheme.accentGreen),
              const SizedBox(height: 16),
              const Text('Cargando perfil empresarial...'),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: _CustomBottomNav(
        selectedIndex: _selectedIndex,
        onTap: _onItemTapped,
      ),
    );
  }
}

// ── Custom Bottom Nav Bar ──────────────────────────────────────────────────
class _CustomBottomNav extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTap;

  const _CustomBottomNav({required this.selectedIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.bgCard,
        border: const Border(top: BorderSide(color: AppTheme.borderColor, width: 0.8)),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 16, offset: Offset(0, -4)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(_navItems.length, (i) {
              return _NavButton(
                item: _navItems[i],
                isSelected: selectedIndex == i,
                onTap: () => onTap(i),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ── Botón individual ───────────────────────────────────────────────────────
class _NavButton extends StatelessWidget {
  final _NavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppTheme.accentGreen : AppTheme.textSecondary;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Indicador pill superior
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              height: 3,
              width: isSelected ? 28 : 0,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: AppTheme.accentGreen,
                borderRadius: BorderRadius.circular(4),
              ),
            ),

            // Ícono con fondo sutil al seleccionar
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.accentGreen.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isSelected ? item.activeIcon : item.icon,
                color: color,
                size: 21,
              ),
            ),

            const SizedBox(height: 3),

            // Label
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                color: color,
                letterSpacing: isSelected ? 0.2 : 0,
              ),
              child: Text(item.label),
            ),
          ],
        ),
      ),
    );
  }
}
