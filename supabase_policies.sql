-- =====================================================
-- POLÍTICAS DE SEGURIDAD (RLS) PARA TABLA PRODUCTS
-- =====================================================
-- Este archivo contiene las políticas de Row Level Security
-- para la tabla products en Supabase
-- =====================================================

-- 1. Habilitar RLS en la tabla products
ALTER TABLE products ENABLE ROW LEVEL SECURITY;

-- 2. Eliminar políticas existentes si las hay (opcional)
DROP POLICY IF EXISTS "Usuarios autenticados pueden crear productos" ON products;
DROP POLICY IF EXISTS "Todos pueden ver productos activos" ON products;
DROP POLICY IF EXISTS "Empleados y admins pueden actualizar productos" ON products;
DROP POLICY IF EXISTS "Empleados y admins pueden eliminar productos" ON products;

-- 3. POLÍTICA INSERT: Permitir a usuarios autenticados crear productos
CREATE POLICY "Usuarios autenticados pueden crear productos"
ON products
FOR INSERT
TO authenticated
WITH CHECK (true);

-- 4. POLÍTICA SELECT: Permitir a todos ver productos activos
CREATE POLICY "Todos pueden ver productos activos"
ON products
FOR SELECT
TO public
USING (active = true);

-- 5. POLÍTICA UPDATE: Permitir a empleados, admins y admin_supremo actualizar productos
CREATE POLICY "Empleados y admins pueden actualizar productos"
ON products
FOR UPDATE
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM profiles
    WHERE id = auth.uid()
    AND role IN ('empleado', 'admin', 'admin_supremo')
  )
)
WITH CHECK (
  EXISTS (
    SELECT 1
    FROM profiles
    WHERE id = auth.uid()
    AND role IN ('empleado', 'admin', 'admin_supremo')
  )
);

-- 6. POLÍTICA DELETE/UPDATE (para soft delete): Permitir a empleados, admins y admin_supremo
-- Nota: Como usamos soft delete (marcando active = false), esta política es para UPDATE
-- Si en el futuro quieres permitir DELETE real, usa esta política:
CREATE POLICY "Empleados y admins pueden eliminar productos"
ON products
FOR DELETE
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM profiles
    WHERE id = auth.uid()
    AND role IN ('empleado', 'admin', 'admin_supremo')
  )
);

-- =====================================================
-- NOTAS IMPORTANTES:
-- =====================================================
-- 1. La política de INSERT permite a cualquier usuario autenticado crear productos.
--    Si quieres restringir solo a empleados/admins, usa la misma condición del UPDATE.
--
-- 2. La política de SELECT permite a usuarios públicos (no autenticados) ver productos activos.
--    Si quieres restringir solo a usuarios autenticados, cambia "TO public" por "TO authenticated".
--
-- 3. Las políticas de UPDATE y DELETE verifican que el usuario tenga uno de estos roles:
--    - empleado
--    - admin
--    - admin_supremo
--
-- 4. Estas políticas asumen que tienes una tabla "profiles" con columnas:
--    - id (UUID, referencia a auth.users, es el mismo que auth.uid())
--    - role (TEXT, con valores: 'usuario', 'empleado', 'admin', 'admin_supremo')
--
-- 5. La estructura de tu base de datos es:
--    - profiles.id es el mismo valor que auth.uid()
--    - Por eso usamos: WHERE id = auth.uid() AND role IN (...)
--
-- 6. Usamos EXISTS en lugar de IN para mejor rendimiento y sintaxis correcta en RLS.
--
-- 7. Si tu tabla de perfiles tiene un nombre diferente o estructura diferente,
--    ajusta las consultas en consecuencia.
--
-- =====================================================
-- POLÍTICA ALTERNATIVA PARA INSERT (SOLO EMPLEADOS/ADMINS):
-- =====================================================
-- Si quieres que SOLO empleados, admins y admin_supremo puedan crear productos,
-- reemplaza la política de INSERT con esta:
--
-- CREATE POLICY "Solo empleados y admins pueden crear productos"
-- ON products
-- FOR INSERT
-- TO authenticated
-- WITH CHECK (
--   EXISTS (
--     SELECT 1
--     FROM profiles
--     WHERE id = auth.uid()
--     AND role IN ('empleado', 'admin', 'admin_supremo')
--   )
-- );
