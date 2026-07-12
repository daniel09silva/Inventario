# Inventario Pro — Sistema de Gestión Comercial

App Flutter multi-tenant para gestión de inventario y punto de venta (POS), conectada a Supabase como backend.

---

## Configuración de conexión a Supabase

Las credenciales reales están en el archivo `CREDENCIALES.md` (no sube a git, pedir al equipo).

### Configuración en la app Flutter

Archivo: `lib/core/supabase_config.dart`

```dart
class SupabaseConfig {
  static const String url     = 'https://TU_PROJECT_ID.supabase.co';
  static const String anonKey = 'TU_ANON_KEY';
}
```

### Variables de entorno para el proyecto web (Laravel)

Crear un archivo `.env` con esta estructura:

```env
# Base de datos (Session Pooler — IPv4)
DB_CONNECTION=pgsql
DB_HOST=aws-1-us-west-2.pooler.supabase.com
DB_PORT=5432
DB_DATABASE=postgres
DB_USERNAME=postgres.TU_PROJECT_ID
DB_PASSWORD=TU_PASSWORD
DB_SCHEMA=public
DB_SSLMODE=require

# Supabase Auth API
SUPABASE_URL=https://TU_PROJECT_ID.supabase.co
SUPABASE_ANON_KEY=TU_ANON_KEY
SUPABASE_SERVICE_KEY=TU_SERVICE_ROLE_KEY
```

> Los valores reales están en `CREDENCIALES.md` (excluido de git).

---

## Cómo correr el proyecto Flutter

```bash
# Instalar dependencias
flutter pub get

# Correr en modo debug
flutter run

# Build para Android
flutter build apk --release

# Build para iOS
flutter build ios --release
```

---

## Módulos del sistema

| Módulo | Descripción |
|--------|-------------|
| Dashboard | KPIs de ventas, gráfico anual, exportación Excel/PDF |
| Punto de Venta | POS con búsqueda por nombre/barcode y carrito |
| Pedidos | Crear pedidos pendientes y cobrarlos después |
| Inventario | Categorías, stock con alertas, wizard de ingreso |
| Reportes | Resumen mensual, flujo por período, exportación Excel |
| Configuración | Perfil, tema oscuro/claro, cambio de contraseña |
| Admin: Usuarios | Crear y gestionar usuarios de la empresa |
| Admin: Roles | Roles y permisos personalizados |
| Caja | Apertura y cierre de turno |

---

## Tecnologías

- **Frontend:** Flutter
- **Backend:** Supabase (PostgreSQL + Auth)
- **Estado:** Provider
- **Navegación:** GoRouter
- **Charts:** fl_chart
- **Exportación:** excel + pdf
- **Escáner:** mobile_scanner
