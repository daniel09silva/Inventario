import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Screens
import '../screens/auth/login_screen.dart';
import '../screens/main_navigation_screen.dart';
import '../screens/products/products_list_screen.dart';
import '../screens/products/product_form_screen.dart';
import '../screens/transactions/transactions_screen.dart';
import '../screens/transactions/transaction_form_screen.dart';
import '../screens/categories/categories_screen.dart';
import '../screens/reports/sales_flow_screen.dart';
import '../screens/admin/users_screen.dart';
import '../screens/admin/roles_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

class AppRouter {
  static final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    redirect: (context, state) {
      final session = Supabase.instance.client.auth.currentSession;
      final isGoingToLogin = state.matchedLocation == '/login';

      if (session == null && !isGoingToLogin) {
        return '/login';
      }
      
      if (session != null && isGoingToLogin) {
        return '/';
      }
      
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/',
        builder: (context, state) => const MainNavigationScreen(),
      ),
      GoRoute(
        path: '/products',
        builder: (context, state) => const ProductsListScreen(),
        routes: [
          GoRoute(
            path: 'add',
            builder: (context, state) => const ProductFormScreen(),
          ),
          GoRoute(
            path: 'edit/:id',
            builder: (context, state) {
              final id = state.pathParameters['id'];
              return ProductFormScreen(productId: id);
            },
          ),
        ],
      ),
      GoRoute(
        path: '/categories',
        builder: (context, state) => const CategoriesScreen(),
      ),
      GoRoute(
        path: '/transactions',
        builder: (context, state) => const TransactionsScreen(),
        routes: [
          GoRoute(
            path: 'add',
            builder: (context, state) => const TransactionFormScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/sales-flow',
        builder: (context, state) => const SalesFlowScreen(),
      ),
      GoRoute(
        path: '/admin/users',
        builder: (context, state) => const UsersScreen(),
      ),
      GoRoute(
        path: '/admin/roles',
        builder: (context, state) => const RolesScreen(),
      ),
    ],
  );
}
