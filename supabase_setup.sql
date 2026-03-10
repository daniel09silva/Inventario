-- ==========================================
-- SISTEMA DE ROLES Y PERMISOS (RBAC)
-- ==========================================

-- 1. Tabla de Roles
CREATE TABLE public.roles (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT UNIQUE NOT NULL, -- Ej: 'ADMIN', 'EMPLEADO'
  description TEXT
);

-- 2. Tabla de Permisos (Acciones específicas)
CREATE TABLE public.permissions (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT UNIQUE NOT NULL, -- Ej: 'products.create', 'categories.delete'
  description TEXT
);

-- 3. Tabla Relacional: Qué rol tiene qué permisos
CREATE TABLE public.role_permissions (
  role_id UUID REFERENCES public.roles(id) ON DELETE CASCADE,
  permission_id UUID REFERENCES public.permissions(id) ON DELETE CASCADE,
  PRIMARY KEY (role_id, permission_id)
);

-- 4. Tabla de Perfiles (Usuarios del sistema)
CREATE TABLE public.profiles (
  id UUID REFERENCES auth.users(id) ON DELETE CASCADE PRIMARY KEY,
  email TEXT NOT NULL,
  role_id UUID REFERENCES public.roles(id) ON DELETE SET NULL, -- El rol asignado al usuario
  created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now())
);

-- ==========================================
-- DATOS INICIALES (SEMILLAS)
-- ==========================================

-- Insertar roles básicos
INSERT INTO public.roles (name, description) VALUES 
  ('ADMIN', 'Administrador con acceso total'),
  ('EMPLEADO', 'Usuario regular con acceso limitado');

-- Insertar los permisos disponibles para el sistema
INSERT INTO public.permissions (name, description) VALUES 
  ('products.read', 'Ver productos'),
  ('products.create', 'Crear productos'),
  ('products.update', 'Editar productos'),
  ('products.delete', 'Eliminar productos'),
  ('categories.read', 'Ver categorías'),
  ('categories.create', 'Crear categorías'),
  ('categories.update', 'Editar categorías'),
  ('categories.delete', 'Eliminar categorías'),
  ('transactions.read', 'Ver movimientos'),
  ('transactions.create', 'Crear movimientos (Entrada/Salida)'),
  ('users.manage', 'Gestionar usuarios y roles (Solo Admin)');

-- Asignar TODOS los permisos al ADMIN
INSERT INTO public.role_permissions (role_id, permission_id)
SELECT r.id, p.id 
FROM public.roles r, public.permissions p 
WHERE r.name = 'ADMIN';

-- Asignar permisos básicos (Solo lectura y crear transacciones) al EMPLEADO
INSERT INTO public.role_permissions (role_id, permission_id)
SELECT r.id, p.id 
FROM public.roles r, public.permissions p 
WHERE r.name = 'EMPLEADO' 
  AND p.name IN ('products.read', 'categories.read', 'transactions.read', 'transactions.create');

-- ==========================================
-- LÓGICA AUTOMÁTICA (TRIGGERS)
-- ==========================================

-- Función para insertar perfil automáticamente (Asigna el rol EMPLEADO por defecto)
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger AS $$
DECLARE
  default_role_id UUID;
BEGIN
  -- Buscar el ID del rol EMPLEADO
  SELECT id INTO default_role_id FROM public.roles WHERE name = 'EMPLEADO' LIMIT 1;

  INSERT INTO public.profiles (id, email, role_id)
  VALUES (new.id, new.email, default_role_id);
  
  RETURN new;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Re-crear el trigger en auth.users
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE PROCEDURE public.handle_new_user();

-- ==========================================
-- ACTUALIZACIÓN DE TRANSACCIONES
-- ==========================================
-- Si la columna ya existe de un intento anterior, dará error, 
-- pero si no existe, esta línea rastreará qué usuario hizo la transacción.
ALTER TABLE public.inventory_transactions 
ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES public.profiles(id) DEFAULT auth.uid();

-- =========================================================================
-- PARA CONVERTIR A TU USUARIO ACTUAL EN ADMIN:
-- (Solo ejecuta el bloque de abajo DESPUÉS de haber registrado tu usuario
-- desde la aplicación Flutter por primera vez).
-- =========================================================================

/*
UPDATE public.profiles
SET role_id = (SELECT id FROM public.roles WHERE name = 'ADMIN' LIMIT 1)
WHERE email = 'tu_correo@gmail.com'; -- REEMPLAZA CON TU CORREO EXACTO
*/
