-- ============================================
-- EJECUTAR DESPUES DE CREAR LOS USUARIOS MANUALMENTE
-- EN SUPABASE DASHBOARD > AUTHENTICATION > USERS
-- ============================================

-- Actualizar rol de Daniela a empleado
UPDATE profiles
SET role = 'empleado', display_name = 'Daniela'
WHERE id = (SELECT id FROM auth.users WHERE email = 'daniela@barber.app');

-- Actualizar rol de Fernando a empleado
UPDATE profiles
SET role = 'empleado', display_name = 'Fernando'
WHERE id = (SELECT id FROM auth.users WHERE email = 'fernando@barber.app');

-- Usuario de prueba mantiene rol 'usuario' (ya es el default)
UPDATE profiles
SET display_name = 'Usuario Prueba'
WHERE id = (SELECT id FROM auth.users WHERE email = 'usuario@barber.app');

-- Vincular empleados con sus usuarios
INSERT INTO employees (user_id, alias, active)
SELECT id, 'Daniela', true FROM auth.users WHERE email = 'daniela@barber.app'
ON CONFLICT DO NOTHING;

INSERT INTO employees (user_id, alias, active)
SELECT id, 'Fernando', true FROM auth.users WHERE email = 'fernando@barber.app'
ON CONFLICT DO NOTHING;

-- Verificar que todo quedó bien
SELECT
  u.email,
  p.role,
  p.display_name,
  e.alias as empleado_alias
FROM auth.users u
LEFT JOIN profiles p ON p.id = u.id
LEFT JOIN employees e ON e.user_id = u.id
WHERE u.email IN ('daniela@barber.app', 'fernando@barber.app', 'usuario@barber.app');
