-- ==========================================
-- ACTUALIZACIÓN POS MULTI-EMPRESA (TENANCY)
-- ==========================================

-- 1. Tabla de Empresas
CREATE TABLE IF NOT EXISTS empresas (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  nombre TEXT NOT NULL,
  ruc TEXT UNIQUE,
  plan TEXT DEFAULT 'gratis',
  created_at TIMESTAMPTZ DEFAULT now()
);

-- 2. Tabla de Perfiles (Relación Usuario-Empresa)
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  empresa_id UUID NOT NULL REFERENCES empresas(id),
  rol TEXT DEFAULT 'vendedor',
  created_at TIMESTAMPTZ DEFAULT now()
);

-- 3. Agregar empresa_id a Tablas Existentes
ALTER TABLE products ADD COLUMN IF NOT EXISTS empresa_id UUID REFERENCES empresas(id);
ALTER TABLE categories ADD COLUMN IF NOT EXISTS empresa_id UUID REFERENCES empresas(id);
ALTER TABLE ventas ADD COLUMN IF NOT EXISTS empresa_id UUID REFERENCES empresas(id);
ALTER TABLE inventory_transactions ADD COLUMN IF NOT EXISTS empresa_id UUID REFERENCES empresas(id);

-- 4. Habilitar RLS en nuevas tablas
ALTER TABLE empresas ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- 5. Políticas de Seguridad (RLS) Filtradas por Empresa
-- Nota: Estas políticas requieren que el usuario esté autenticado.

-- Empresas: Solo ver la propia
CREATE POLICY "Users can view their own empresa" 
  ON empresas FOR SELECT 
  TO authenticated 
  USING (id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid()));

-- Productos: Solo ver los de la empresa
CREATE POLICY "Users can manage their company products" 
  ON products FOR ALL 
  TO authenticated 
  USING (empresa_id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid()))
  WITH CHECK (empresa_id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid()));

-- Categorías: Solo ver las de la empresa
CREATE POLICY "Users can manage their company categories" 
  ON categories FOR ALL 
  TO authenticated 
  USING (empresa_id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid()))
  WITH CHECK (empresa_id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid()));

-- Ventas: Solo ver las de la empresa
CREATE POLICY "Users can manage their company ventas" 
  ON ventas FOR ALL 
  TO authenticated 
  USING (empresa_id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid()))
  WITH CHECK (empresa_id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid()));

-- Detalle Ventas: (Relacionado vía ventas)
CREATE POLICY "Users can manage their company detalle_ventas" 
  ON detalle_ventas FOR ALL 
  TO authenticated 
  USING (venta_id IN (SELECT id FROM ventas WHERE empresa_id IN (SELECT empresa_id FROM profiles WHERE id = auth.uid())));
