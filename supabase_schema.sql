-- ============================================
-- ESQUEMA DE BASE DE DATOS PARA BARBER APP
-- Supabase PostgreSQL
-- ============================================

-- Habilitar extensiones necesarias
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================
-- LIMPIAR TODO (DROP) - Ejecutar si ya existen las tablas
-- ============================================

-- Eliminar politicas existentes
DROP POLICY IF EXISTS "Los usuarios pueden ver su propio perfil" ON profiles;
DROP POLICY IF EXISTS "Los usuarios pueden actualizar su propio perfil" ON profiles;
DROP POLICY IF EXISTS "Los admins pueden ver todos los perfiles" ON profiles;
DROP POLICY IF EXISTS "Todos pueden ver empleados activos" ON employees;
DROP POLICY IF EXISTS "Admins pueden gestionar empleados" ON employees;
DROP POLICY IF EXISTS "Todos pueden ver servicios activos" ON services;
DROP POLICY IF EXISTS "Admins pueden gestionar servicios" ON services;
DROP POLICY IF EXISTS "Todos pueden ver horarios" ON business_hours;
DROP POLICY IF EXISTS "Admins pueden gestionar horarios" ON business_hours;
DROP POLICY IF EXISTS "Los usuarios pueden ver sus propias reservas" ON reservations;
DROP POLICY IF EXISTS "Los empleados pueden ver sus reservas asignadas" ON reservations;
DROP POLICY IF EXISTS "Los admins pueden ver todas las reservas" ON reservations;
DROP POLICY IF EXISTS "Los usuarios autenticados pueden crear reservas" ON reservations;
DROP POLICY IF EXISTS "Los usuarios pueden cancelar sus propias reservas" ON reservations;
DROP POLICY IF EXISTS "Los empleados pueden actualizar sus reservas" ON reservations;
DROP POLICY IF EXISTS "Los admins pueden gestionar todas las reservas" ON reservations;
DROP POLICY IF EXISTS "Todos pueden ver productos activos" ON products;
DROP POLICY IF EXISTS "Empleados y admins pueden gestionar productos" ON products;
DROP POLICY IF EXISTS "Permitir insercion anonima de productos" ON products;
DROP POLICY IF EXISTS "Permitir actualizacion anonima de productos" ON products;
DROP POLICY IF EXISTS "Permitir eliminacion anonima de productos" ON products;
DROP POLICY IF EXISTS "Permitir insercion anonima de reservas" ON reservations;

-- Eliminar trigger
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;

-- Eliminar funciones
DROP FUNCTION IF EXISTS handle_new_user();
DROP FUNCTION IF EXISTS check_reservation_availability(UUID, TIMESTAMP WITH TIME ZONE, TIMESTAMP WITH TIME ZONE, UUID);
DROP FUNCTION IF EXISTS get_available_slots(UUID, DATE, INTEGER);
DROP FUNCTION IF EXISTS create_test_user(UUID, TEXT, TEXT, TEXT, TEXT);
DROP FUNCTION IF EXISTS get_my_role();

-- Eliminar vista
DROP VIEW IF EXISTS v_current_context;

-- Eliminar tablas (en orden por dependencias)
DROP TABLE IF EXISTS reservations CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS business_hours CASCADE;
DROP TABLE IF EXISTS services CASCADE;
DROP TABLE IF EXISTS employees CASCADE;
DROP TABLE IF EXISTS profiles CASCADE;

-- ============================================
-- 1. TABLA: profiles (Perfiles de usuarios)
-- ============================================
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  role TEXT NOT NULL DEFAULT 'usuario' CHECK (role IN ('admin_supremo', 'admin', 'empleado', 'usuario')),
  display_name TEXT,
  phone TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Trigger para crear perfil automáticamente cuando se registra un usuario
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO profiles (id, role, display_name)
  VALUES (NEW.id, 'usuario', NEW.raw_user_meta_data->>'display_name');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION handle_new_user();

-- Funcion para obtener el rol del usuario actual (SECURITY DEFINER evita recursion RLS)
CREATE OR REPLACE FUNCTION get_my_role()
RETURNS TEXT AS $$
  SELECT COALESCE(role, 'usuario') FROM profiles WHERE id = auth.uid();
$$ LANGUAGE SQL SECURITY DEFINER STABLE;

-- RLS para profiles
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

-- Todos pueden ver su propio perfil
CREATE POLICY "Los usuarios pueden ver su propio perfil"
  ON profiles FOR SELECT
  USING (auth.uid() = id);

-- Admins pueden ver todos los perfiles
CREATE POLICY "Los admins pueden ver todos los perfiles"
  ON profiles FOR SELECT
  USING (get_my_role() IN ('admin', 'admin_supremo'));

CREATE POLICY "Los usuarios pueden actualizar su propio perfil"
  ON profiles FOR UPDATE
  USING (auth.uid() = id);

-- ============================================
-- 2. TABLA: employees (Empleados/Barberos)
-- ============================================
CREATE TABLE IF NOT EXISTS employees (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  alias TEXT NOT NULL,
  active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- RLS para employees
ALTER TABLE employees ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Todos pueden ver empleados activos"
  ON employees FOR SELECT
  USING (active = true);

CREATE POLICY "Admins pueden gestionar empleados"
  ON employees FOR ALL
  USING (get_my_role() IN ('admin', 'admin_supremo'));

-- ============================================
-- 3. TABLA: services (Servicios disponibles)
-- ============================================
CREATE TABLE IF NOT EXISTS services (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name TEXT NOT NULL,
  description TEXT,
  price NUMERIC(10,2) NOT NULL DEFAULT 0,
  duration_minutes INTEGER NOT NULL DEFAULT 60,
  active BOOLEAN DEFAULT true,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- RLS para services
ALTER TABLE services ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Todos pueden ver servicios activos"
  ON services FOR SELECT
  USING (active = true);

CREATE POLICY "Admins pueden gestionar servicios"
  ON services FOR ALL
  USING (get_my_role() IN ('admin', 'admin_supremo'));

-- ============================================
-- 4. TABLA: business_hours (Horarios del negocio)
-- ============================================
CREATE TABLE IF NOT EXISTS business_hours (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  day_of_week INTEGER NOT NULL CHECK (day_of_week BETWEEN 0 AND 6), -- 0=Domingo, 1=Lunes...
  open_time TIME NOT NULL,
  close_time TIME NOT NULL,
  is_closed BOOLEAN DEFAULT false,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- RLS para business_hours
ALTER TABLE business_hours ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Todos pueden ver horarios"
  ON business_hours FOR SELECT
  TO authenticated
  USING (true);

CREATE POLICY "Admins pueden gestionar horarios"
  ON business_hours FOR ALL
  USING (get_my_role() IN ('admin', 'admin_supremo'));

-- ============================================
-- 5. TABLA: reservations (Reservas/Citas)
-- ============================================
CREATE TABLE IF NOT EXISTS reservations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  employee_id UUID NOT NULL REFERENCES employees(id) ON DELETE CASCADE,
  service TEXT NOT NULL,
  app_id TEXT DEFAULT 'barber_app',
  starts_at TIMESTAMP WITH TIME ZONE NOT NULL,
  ends_at TIMESTAMP WITH TIME ZONE NOT NULL,
  status TEXT NOT NULL DEFAULT 'pendiente' CHECK (status IN ('pendiente', 'confirmada', 'cancelada', 'completada')),
  notes TEXT,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Indice para buscar reservas por fecha y empleado
CREATE INDEX IF NOT EXISTS idx_reservations_employee_date
  ON reservations(employee_id, starts_at);

CREATE INDEX IF NOT EXISTS idx_reservations_user
  ON reservations(user_id);

-- RLS para reservations
ALTER TABLE reservations ENABLE ROW LEVEL SECURITY;

-- Usuarios normales: solo ven sus propias reservas
CREATE POLICY "Los usuarios pueden ver sus propias reservas"
  ON reservations FOR SELECT
  USING (auth.uid() = user_id);

-- Empleados: solo ven las reservas asignadas a ellos
CREATE POLICY "Los empleados pueden ver sus reservas asignadas"
  ON reservations FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM employees WHERE user_id = auth.uid() AND id = reservations.employee_id
    )
  );

-- Admins: ven todas las reservas
CREATE POLICY "Los admins pueden ver todas las reservas"
  ON reservations FOR SELECT
  USING (get_my_role() IN ('admin', 'admin_supremo'));

-- Todos los usuarios autenticados pueden crear reservas
CREATE POLICY "Los usuarios autenticados pueden crear reservas"
  ON reservations FOR INSERT
  WITH CHECK (auth.uid() IS NOT NULL);

-- Permitir insercion anonima para usuarios locales de la app
CREATE POLICY "Permitir insercion anonima de reservas"
  ON reservations FOR INSERT
  WITH CHECK (true);

-- Usuarios pueden actualizar sus propias reservas
CREATE POLICY "Los usuarios pueden cancelar sus propias reservas"
  ON reservations FOR UPDATE
  USING (auth.uid() = user_id);

-- Empleados pueden actualizar reservas asignadas a ellos
CREATE POLICY "Los empleados pueden actualizar sus reservas"
  ON reservations FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM employees WHERE user_id = auth.uid() AND id = reservations.employee_id
    )
  );

-- Admins: control total
CREATE POLICY "Los admins pueden gestionar todas las reservas"
  ON reservations FOR ALL
  USING (get_my_role() IN ('admin', 'admin_supremo'));

-- ============================================
-- 6. TABLA: products (Productos de la tienda)
-- ============================================
CREATE TABLE IF NOT EXISTS products (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  app_id TEXT DEFAULT 'barber_app',
  name TEXT NOT NULL,
  short_desc TEXT,
  image_url TEXT,
  price NUMERIC(10,2) NOT NULL DEFAULT 0,
  stock INTEGER NOT NULL DEFAULT 0,
  active BOOLEAN NOT NULL DEFAULT true,
  created_by UUID REFERENCES auth.users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- RLS para products
ALTER TABLE products ENABLE ROW LEVEL SECURITY;

-- Todos pueden ver productos activos (incluso sin autenticar)
CREATE POLICY "Todos pueden ver productos activos"
  ON products FOR SELECT
  USING (active = true);

-- Empleados y admins de Supabase pueden gestionar productos
CREATE POLICY "Empleados y admins pueden gestionar productos"
  ON products FOR ALL
  USING (get_my_role() IN ('empleado', 'admin', 'admin_supremo'));

-- Permitir insercion anonima para usuarios locales de la app
CREATE POLICY "Permitir insercion anonima de productos"
  ON products FOR INSERT
  WITH CHECK (true);

-- Permitir actualizacion anonima para usuarios locales de la app
CREATE POLICY "Permitir actualizacion anonima de productos"
  ON products FOR UPDATE
  USING (true);

-- Permitir eliminacion anonima para usuarios locales de la app
CREATE POLICY "Permitir eliminacion anonima de productos"
  ON products FOR DELETE
  USING (true);

-- ============================================
-- 7. VISTA: v_current_context
-- ============================================
CREATE OR REPLACE VIEW v_current_context AS
SELECT
  auth.uid() as user_id,
  COALESCE(p.role, 'usuario') as role,
  ARRAY['barber_app']::text[] as app_ids
FROM profiles p
WHERE p.id = auth.uid();

-- ============================================
-- 8. FUNCION: Verificar disponibilidad de horario
-- ============================================
CREATE OR REPLACE FUNCTION check_reservation_availability(
  p_employee_id UUID,
  p_starts_at TIMESTAMP WITH TIME ZONE,
  p_ends_at TIMESTAMP WITH TIME ZONE,
  p_exclude_reservation_id UUID DEFAULT NULL
)
RETURNS BOOLEAN AS $$
DECLARE
  conflict_count INTEGER;
BEGIN
  SELECT COUNT(*) INTO conflict_count
  FROM reservations
  WHERE employee_id = p_employee_id
    AND status NOT IN ('cancelada')
    AND id != COALESCE(p_exclude_reservation_id, '00000000-0000-0000-0000-000000000000')
    AND (
      (starts_at <= p_starts_at AND ends_at > p_starts_at)
      OR (starts_at < p_ends_at AND ends_at >= p_ends_at)
      OR (starts_at >= p_starts_at AND ends_at <= p_ends_at)
    );

  RETURN conflict_count = 0;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- 9. FUNCION: Obtener slots disponibles
-- ============================================
CREATE OR REPLACE FUNCTION get_available_slots(
  p_employee_id UUID,
  p_date DATE,
  p_duration_minutes INTEGER DEFAULT 60
)
RETURNS TABLE(slot_start TIME, slot_end TIME) AS $$
DECLARE
  v_open_time TIME;
  v_close_time TIME;
  v_day_of_week INTEGER;
  v_current_slot TIME;
  v_slot_end TIME;
BEGIN
  -- Obtener el dia de la semana (0=Domingo)
  v_day_of_week := EXTRACT(DOW FROM p_date);

  -- Obtener horarios del negocio
  SELECT open_time, close_time INTO v_open_time, v_close_time
  FROM business_hours
  WHERE day_of_week = v_day_of_week AND is_closed = false;

  IF v_open_time IS NULL THEN
    RETURN; -- Dia cerrado
  END IF;

  v_current_slot := v_open_time;

  WHILE v_current_slot + (p_duration_minutes || ' minutes')::INTERVAL <= v_close_time LOOP
    v_slot_end := v_current_slot + (p_duration_minutes || ' minutes')::INTERVAL;

    -- Verificar si el slot esta disponible
    IF check_reservation_availability(
      p_employee_id,
      (p_date || ' ' || v_current_slot)::TIMESTAMP WITH TIME ZONE,
      (p_date || ' ' || v_slot_end)::TIMESTAMP WITH TIME ZONE
    ) THEN
      slot_start := v_current_slot;
      slot_end := v_slot_end;
      RETURN NEXT;
    END IF;

    v_current_slot := v_current_slot + '30 minutes'::INTERVAL;
  END LOOP;
END;
$$ LANGUAGE plpgsql;

-- ============================================
-- DATOS INICIALES
-- ============================================

-- Insertar horarios del negocio: 11:00 AM - 7:00 PM todos los dias
INSERT INTO business_hours (day_of_week, open_time, close_time, is_closed) VALUES
  (0, '11:00', '19:00', false), -- Domingo
  (1, '11:00', '19:00', false), -- Lunes
  (2, '11:00', '19:00', false), -- Martes
  (3, '11:00', '19:00', false), -- Miercoles
  (4, '11:00', '19:00', false), -- Jueves
  (5, '11:00', '19:00', false), -- Viernes
  (6, '11:00', '19:00', false)  -- Sabado
ON CONFLICT DO NOTHING;

-- Insertar servicios comunes de barberia
INSERT INTO services (name, description, price, duration_minutes) VALUES
  ('Corte de cabello', 'Corte clasico de cabello', 150.00, 30),
  ('Corte + Barba', 'Corte de cabello con arreglo de barba', 250.00, 45),
  ('Arreglo de barba', 'Recorte y perfilado de barba', 100.00, 20),
  ('Corte degradado', 'Corte con degradado (fade)', 180.00, 40),
  ('Tinte de cabello', 'Aplicacion de tinte', 300.00, 60),
  ('Tratamiento capilar', 'Tratamiento hidratante para el cabello', 200.00, 30)
ON CONFLICT DO NOTHING;

-- ============================================
-- PERMISOS PARA USUARIO ANONIMO (lectura publica)
-- ============================================
GRANT USAGE ON SCHEMA public TO anon;
GRANT SELECT ON employees TO anon;
GRANT SELECT ON services TO anon;
GRANT SELECT ON business_hours TO anon;
GRANT SELECT ON products TO anon;

-- ============================================
-- PERMISOS PARA USUARIOS AUTENTICADOS
-- ============================================
GRANT USAGE ON SCHEMA public TO authenticated;
GRANT ALL ON profiles TO authenticated;
GRANT SELECT ON employees TO authenticated;
GRANT SELECT ON services TO authenticated;
GRANT SELECT ON business_hours TO authenticated;
GRANT ALL ON reservations TO authenticated;
GRANT ALL ON products TO authenticated;
GRANT SELECT ON v_current_context TO authenticated;

-- ============================================
-- ============================================
-- CREAR USUARIOS DE PRUEBA
-- ============================================
-- ============================================
--
-- IMPORTANTE: Ejecuta esto en el SQL Editor de Supabase
-- despues de ejecutar todo lo anterior.
--
-- Estos comandos crean usuarios en auth.users y sus perfiles.
-- ============================================

-- IDs fijos para los usuarios (para poder vincular con employees)
-- daniela: aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa
-- fernando: bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb
-- usuario: cccccccc-cccc-cccc-cccc-cccccccccccc

-- ============================================
-- FUNCION HELPER: Crear usuario con password
-- ============================================
CREATE OR REPLACE FUNCTION create_test_user(
  p_id UUID,
  p_email TEXT,
  p_password TEXT,
  p_role TEXT,
  p_display_name TEXT
)
RETURNS VOID AS $$
DECLARE
  v_encrypted_pw TEXT;
BEGIN
  -- Generar hash de password (bcrypt)
  v_encrypted_pw := crypt(p_password, gen_salt('bf'));

  -- Insertar en auth.users
  INSERT INTO auth.users (
    id,
    instance_id,
    email,
    encrypted_password,
    email_confirmed_at,
    created_at,
    updated_at,
    raw_app_meta_data,
    raw_user_meta_data,
    is_super_admin,
    role,
    aud,
    confirmation_token
  ) VALUES (
    p_id,
    '00000000-0000-0000-0000-000000000000',
    p_email,
    v_encrypted_pw,
    NOW(), -- Email ya confirmado
    NOW(),
    NOW(),
    '{"provider": "email", "providers": ["email"]}',
    jsonb_build_object('display_name', p_display_name),
    false,
    'authenticated',
    'authenticated',
    ''
  )
  ON CONFLICT (id) DO UPDATE SET
    encrypted_password = v_encrypted_pw,
    updated_at = NOW();

  -- Insertar/actualizar en auth.identities
  INSERT INTO auth.identities (
    id,
    user_id,
    identity_data,
    provider,
    provider_id,
    created_at,
    updated_at,
    last_sign_in_at
  ) VALUES (
    p_id,
    p_id,
    jsonb_build_object('sub', p_id::text, 'email', p_email),
    'email',
    p_id::text,
    NOW(),
    NOW(),
    NOW()
  )
  ON CONFLICT (provider, provider_id) DO UPDATE SET
    identity_data = jsonb_build_object('sub', p_id::text, 'email', p_email),
    updated_at = NOW();

  -- Insertar/actualizar perfil con rol especifico
  INSERT INTO profiles (id, role, display_name)
  VALUES (p_id, p_role, p_display_name)
  ON CONFLICT (id) DO UPDATE SET
    role = p_role,
    display_name = p_display_name,
    updated_at = NOW();

END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- CREAR LOS 3 USUARIOS DE PRUEBA
-- ============================================

-- 1. DANIELA (empleado/barbera)
SELECT create_test_user(
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
  'daniela@barber.app',
  'barber_app',
  'empleado',
  'Daniela'
);

-- 2. FERNANDO (empleado/barbero)
SELECT create_test_user(
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
  'fernando@barber.app',
  'barber_app',
  'empleado',
  'Fernando'
);

-- 3. USUARIO DE PRUEBA (usuario normal)
SELECT create_test_user(
  'cccccccc-cccc-cccc-cccc-cccccccccccc',
  'usuario@barber.app',
  'usuario',
  'usuario',
  'Usuario Prueba'
);

-- ============================================
-- VINCULAR EMPLEADOS CON SUS USUARIOS
-- ============================================

-- Insertar empleados vinculados a sus usuarios
INSERT INTO employees (id, user_id, alias, active) VALUES
  ('11111111-1111-1111-1111-111111111111', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Daniela', true),
  ('22222222-2222-2222-2222-222222222222', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Fernando', true)
ON CONFLICT (id) DO UPDATE SET
  user_id = EXCLUDED.user_id,
  alias = EXCLUDED.alias,
  active = EXCLUDED.active;

-- ============================================
-- INSERTAR ALGUNAS RESERVAS DE EJEMPLO
-- ============================================

-- Reserva de ejemplo para Daniela (hecha por el usuario de prueba)
INSERT INTO reservations (user_id, employee_id, service, starts_at, ends_at, status, created_by) VALUES
  (
    'cccccccc-cccc-cccc-cccc-cccccccccccc', -- usuario de prueba
    '11111111-1111-1111-1111-111111111111', -- Daniela
    'Corte de cabello',
    NOW() + INTERVAL '1 day' + INTERVAL '11 hours',
    NOW() + INTERVAL '1 day' + INTERVAL '12 hours',
    'pendiente',
    'cccccccc-cccc-cccc-cccc-cccccccccccc'
  ),
  (
    'cccccccc-cccc-cccc-cccc-cccccccccccc', -- usuario de prueba
    '22222222-2222-2222-2222-222222222222', -- Fernando
    'Corte + Barba',
    NOW() + INTERVAL '2 days' + INTERVAL '14 hours',
    NOW() + INTERVAL '2 days' + INTERVAL '15 hours',
    'confirmada',
    'cccccccc-cccc-cccc-cccc-cccccccccccc'
  );

-- ============================================
-- INSERTAR PRODUCTOS DE EJEMPLO
-- ============================================

INSERT INTO products (name, short_desc, price, stock, active, created_by) VALUES
  ('Cera para cabello', 'Cera de fijacion media', 120.00, 15, true, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  ('Aceite para barba', 'Aceite hidratante premium', 180.00, 10, true, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  ('Shampoo anticaspa', 'Shampoo especializado', 95.00, 20, true, 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  ('Gel fijador', 'Gel de fijacion extra fuerte', 75.00, 25, true, 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb')
ON CONFLICT DO NOTHING;

-- ============================================
-- LIMPIAR FUNCION HELPER (opcional)
-- ============================================
-- DROP FUNCTION IF EXISTS create_test_user;

-- ============================================
-- RESUMEN DE CREDENCIALES
-- ============================================
/*
+------------+----------------------+-------------+----------+
| Usuario    | Email                | Password    | Rol      |
+------------+----------------------+-------------+----------+
| Daniela    | daniela@barber.app   | barber_app  | empleado |
| Fernando   | fernando@barber.app  | barber_app  | empleado |
| Usuario    | usuario@barber.app   | usuario     | usuario  |
+------------+----------------------+-------------+----------+

PERMISOS POR ROL:
-----------------
USUARIO (usuario):
  - Ver tienda (productos)
  - Crear reservas
  - Ver SUS propias reservas
  - Ver/editar su perfil

EMPLEADO (daniela, fernando):
  - Ver tienda (productos)
  - Crear/Editar/Eliminar productos
  - Ver SOLO las reservas asignadas a el/ella
  - Ver/editar su perfil

ADMIN LOCAL (admin/admin en la app):
  - Acceso total a todo
  - No requiere Supabase
*/
