-- ==============================
-- TABLAS POS PARA SUPABASE
-- Ejecutar este SQL en el SQL Editor de tu proyecto Supabase
-- ==============================

-- Tabla de Ventas (cabecera)
CREATE TABLE IF NOT EXISTS ventas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  fecha TIMESTAMPTZ NOT NULL DEFAULT now(),
  total NUMERIC(10,2) NOT NULL DEFAULT 0,
  metodo_pago TEXT NOT NULL DEFAULT 'Efectivo',
  synced INTEGER DEFAULT 1,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Tabla de Detalle de Ventas (líneas)
CREATE TABLE IF NOT EXISTS detalle_ventas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  venta_id UUID NOT NULL REFERENCES ventas(id) ON DELETE CASCADE,
  producto_id UUID NOT NULL REFERENCES products(id),
  cantidad INTEGER NOT NULL DEFAULT 1,
  precio_unitario NUMERIC(10,2) NOT NULL,
  subtotal NUMERIC(10,2) NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Tabla de Caja (sesiones de apertura/cierre)
CREATE TABLE IF NOT EXISTS caja (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  fecha_apertura TIMESTAMPTZ NOT NULL DEFAULT now(),
  monto_apertura NUMERIC(10,2) NOT NULL DEFAULT 0,
  fecha_cierre TIMESTAMPTZ,
  monto_cierre NUMERIC(10,2),
  total_ingresos NUMERIC(10,2) DEFAULT 0,
  estado TEXT NOT NULL DEFAULT 'abierta',
  created_at TIMESTAMPTZ DEFAULT now()
);

-- Habilitar Row Level Security (RLS)
ALTER TABLE ventas ENABLE ROW LEVEL SECURITY;
ALTER TABLE detalle_ventas ENABLE ROW LEVEL SECURITY;
ALTER TABLE caja ENABLE ROW LEVEL SECURITY;

-- Políticas de acceso (permitir todo para usuarios autenticados)
CREATE POLICY "Authenticated users can manage ventas"
  ON ventas FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can manage detalle_ventas"
  ON detalle_ventas FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Authenticated users can manage caja"
  ON caja FOR ALL
  TO authenticated
  USING (true)
  WITH CHECK (true);

-- Índices para mejorar rendimiento
CREATE INDEX IF NOT EXISTS idx_ventas_fecha ON ventas(fecha);
CREATE INDEX IF NOT EXISTS idx_detalle_ventas_venta_id ON detalle_ventas(venta_id);
CREATE INDEX IF NOT EXISTS idx_caja_estado ON caja(estado);
