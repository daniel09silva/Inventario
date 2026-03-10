-- Habilitar extensión pgcrypto que contiene las funciones de cifrado bcrypt
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;

-- Función RPC para resetear contraseñas de manera segura
CREATE OR REPLACE FUNCTION public.admin_reset_password(target_user_id UUID, new_password TEXT)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caller_role_id UUID;
  v_admin_role_id UUID;
BEGIN
  -- 1. Obtener el ID del rol ADMIN desde la tabla custom 'roles'
  SELECT id INTO v_admin_role_id FROM public.roles WHERE name = 'ADMIN' LIMIT 1;
  
  -- 2. Obtener el role_id del usuario conectado que intenta hacer el reseteo
  SELECT role_id INTO v_caller_role_id FROM public.profiles WHERE id = auth.uid();

  -- 3. Verificar de manera estricta que el atacante sea un Administrador
  IF v_caller_role_id != v_admin_role_id THEN
    RAISE EXCEPTION 'Acceso denegado: Se requieren permisos de Administrador para realizar esta acción.';
  END IF;

  -- 4. Actualizar la contraseña directamente en la tabla de auth usando bcrypt (gen_salt 'bf')
  UPDATE auth.users
  SET encrypted_password = extensions.crypt(new_password, extensions.gen_salt('bf')),
      updated_at = now()
  WHERE id = target_user_id;

END;
$$;

-- Otorgar permisos para que la app (autenticados) pueda llamar la función
GRANT EXECUTE ON FUNCTION public.admin_reset_password(UUID, TEXT) TO authenticated;
