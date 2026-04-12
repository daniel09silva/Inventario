# Prompt de Desarrollo: Sistema POS Multi-Tenant (Laravel + Vue + Supabase)

Actúa como un desarrollador Full-Stack experto en Laravel, Vue.js, Inertia.js y Supabase. Tu objetivo es desarrollar un **Sistema de Punto de Venta (POS) Multi-Empresa** sobre la arquitectura de base de datos que ya tengo creada en Supabase. 

## 1. Stack Tecnológico Obligatorio
*   **Backend:** Laravel (versión reciente).
*   **Frontend:** Vue.js (Composition API) renderizado a través de Inertia.js.
*   **Base de Datos / Autenticación:** Supabase (usaremos su cliente JS en el frontend para tiempo real si es necesario, pero la integración principal y protección de rutas será manejada por Laravel).
*   **Estilos:** Tailwind CSS.

## 2. Esquema de Base de Datos Existente (Supabase)
Toda la base de datos ya está creada bajo una arquitectura **Multi-Tenant (Multi-Empresa)** y protegida con **Row Level Security (RLS)**. Cada tabla principal tiene una columna `empresa_id`. 
*   **Tablas Centrales:**
    *   `empresas`: (id, nombre, ruc, plan)
    *   `profiles`: (id (usuario), empresa_id, rol)
    *   `products`: (id, name, barcode, price, stock_quantity, category_id, empresa_id)
    *   `categories`: (id, name, description, empresa_id)
    *   `ventas`: (id, fecha, total, metodo_pago, estado [PAGADO/PENDIENTE], empresa_id)
    *   `detalle_ventas`: (id, venta_id, producto_id, cantidad, precio_unitario, subtotal)
    *   `inventory_transactions`: (id, product_id, transaction_type [IN/OUT], quantity, user_id, transaction_date, notes, empresa_id)

## 3. Lógica de Autenticación y Multi-Tenancy (CRÍTICO)
1.  **Login:** El sistema debe usar el servicio de Auth de Supabase.
2.  **Middlewares:** Debes crear un Middleware en Laravel que, al autenticarse el usuario, consulte la tabla `profiles` para obtener su `empresa_id`. 
3.  **Global Scope:** Este `empresa_id` debe inyectarse en un Global Scope de Eloquent o pasarse a través de Inertia para que **todas** las consultas de Productos, Categorías, Ventas e Inventario se filtren automáticamente, garantizando que un usuario jamás vea datos de otra empresa.

## 4. Módulos que debes desarrollar

### A. Dashboard Gráfico
*   **Tarjetas de Resumen:** Visualizar Ventas del Mes, Stock Bajo, y Total de Productos (filtrados por la empresa actual y considerando solo ventas con estado='PAGADO').
*   **Gráficos:** Un gráfico de barras (usando Chart.js o similar en Vue) mostrando las ventas por mes del año actual.

### B. Módulo de Inventario
*   **Gestión de Productos:** CRUD completo. El formulario debe permitir buscar/escanear códigos de barras.
*   **Gestión de Categorías:** CRUD completo.
*   **Transacciones de Stock:** Una interfaz donde el usuario seleccione un producto y registre una ENTRADA o SALIDA manual (ajustes de inventario), actualizando la tabla `inventory_transactions` y el `stock_quantity` del producto.

### C. Módulo de Punto de Venta (Ventas Rápidas)
*   **Formulario POS:** Una pantalla dividida. Lado izquierdo: listado de productos y buscador (por nombre o código de barras). Lado derecho: carrito de compras.
*   **Lógica del Carrito:** Poder sumar/restar cantidades. 
*   **Checkout:** Al cobrar, registrar en la tabla `ventas` (estado='PAGADO'), iterar el carrito guardando en `detalle_ventas`, y descontar el `stock_quantity` de los productos.

### D. Módulo de Pedidos (Ventas Pendientes)
*   Exactamente igual a la interfaz del POS, pero con un botón **"Guardar Pedido"** en vez de Cobrar.
*   Al guardar: se registra en `ventas` con `estado='PENDIENTE'`, `metodo_pago='Pendiente'`, y **el stock se descuenta inmediatamente**. No debe sumar ingresos en el Dashboard.
*   **Lista de Pendientes:** Una vista donde los pedidos pendientes aparezcan con un botón "Cobrar". Al pulsar, se pide el método de pago definitivo y se actualiza el estado a `PAGADO`.

### E. Módulo de Reportes
*   Una vista con un filtro de Rango de Fechas.
*   Debe mostrar las ventas realizadas en ese rango.
*   **Exportación:** Funcionalidad para descargar el reporte filtrado en archivo **Excel (XLSX)** incluyendo el detalle de los productos vendidos.

### F. Módulo de Configuración de Usuario
*   Opción para cerrar sesión.
*   Formulario para actualización de contraseña.
*   (Opcional pero valorado) Alternar tema visual (Oscuro / Claro).

## Instrucciones para comenzar:
1. Actúa paso a paso. No me devuelvas todo el código de una sola vez.
2. Comienza creándome la estructura de los Modelos y Migraciones necesarias (aunque ya están en Supabase, Laravel necesita sus Modelos para Eloquent).
3. Luego de que apruebe la arquitectura inicial, continuaremos módulo por módulo. ¿Entendido?
