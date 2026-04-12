-- ==========================================
-- ACTUALIZACIÓN DE PEDIDOS (POS MULTI-EMPRESA)
-- ==========================================

-- 1. Agregar columna 'estado' a la tabla de ventas
-- El estado puede ser 'PAGADO' o 'PENDIENTE'.
-- Por defecto será 'PAGADO' para mantener compatibilidad con las ventas existentes.

ALTER TABLE ventas ADD COLUMN IF NOT EXISTS estado TEXT DEFAULT 'PAGADO';

-- Para pedidos antiguos que quieras marcar explícitamente:
-- UPDATE ventas SET estado = 'PAGADO' WHERE estado IS NULL;
