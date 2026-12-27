-- H-A / H-B / H-D (auditoría 2026-08-30). La prueba f005 cubría que la vista
-- materializada se refrescara, nunca que alguien pudiera LEERLA: la vista era
-- security_invoker sobre una MV revocada y todo rol recibía 42501.
SELECT public.fn_descontar_insumo_fefo(
  p_tenant_id       := '11111111-1111-1111-1111-111111111111',
  p_insumo_id       := 'cccccccc-0000-0000-0000-000000000001',
  p_cantidad        := 10,
  p_idempotency_key := 'test-analytics-legible',
  p_tipo            := 'salida_receta'::public.tipo_movimiento,
  p_usuario_id      := 'aaaaaaaa-0000-0000-0000-000000000002',
  p_turno_id        := 'ffffffff-0000-0000-0000-000000000001') \g /dev/null
SELECT public.refresh_analytics_views() \g /dev/null

-- El admin lee el consumo de su tenant.
SELECT test.login('aaaaaaaa-0000-0000-0000-000000000001') \g /dev/null
DO $$
BEGIN
  PERFORM test.assert(
    (SELECT sum(total_consumo) FROM public.v_consumo_vs_produccion_turno_tenant) = 10,
    'el admin no ve el consumo de su tenant');
  PERFORM test.assert(
    test.expect_error('SELECT 1 FROM public.mv_consumo_vs_produccion_turno') = '42501',
    'authenticated lee la MV sin filtro de tenant');
END $$;
SELECT test.logout() \g /dev/null

-- El admin de otro tenant no ve nada.
SELECT test.login('bbbbbbbb-0000-0000-0000-000000000001') \g /dev/null
DO $$
BEGIN
  PERFORM test.assert(
    (SELECT count(*) FROM public.v_consumo_vs_produccion_turno_tenant) = 0,
    'fuga cross-tenant en la analítica');
END $$;
SELECT test.logout() \g /dev/null

-- La vista corre con privilegios de su dueño: el permiso se exige dentro.
SELECT test.login('aaaaaaaa-0000-0000-0000-000000000002') \g /dev/null
DO $$
BEGIN
  PERFORM test.assert(
    (SELECT count(*) FROM public.v_consumo_vs_produccion_turno_tenant) = 0,
    'un rol sin analytics:read lee la analítica');
END $$;
SELECT test.logout() \g /dev/null

-- anon no llega a la vista; service_role (camino del superuser) sí a la MV.
DO $$
BEGIN
  PERFORM test.assert(
    NOT has_table_privilege('anon', 'public.v_consumo_vs_produccion_turno_tenant', 'SELECT'),
    'anon puede leer la vista de analítica');
  PERFORM test.assert(
    has_table_privilege('service_role', 'public.mv_consumo_vs_produccion_turno', 'SELECT'),
    'service_role no puede leer la MV');
  PERFORM test.assert(
    (SELECT count(*) FROM cron.job WHERE jobname = 'refresh-analytics') = 1,
    'la MV no tiene refresco programado');
END $$;
