-- =============================================================================
-- 20261227000001_analytics_legible_y_barrido_stock.sql
--
-- Hallazgos H-A, H-B, H-D y DT-01 de la auditoría 2026-08-30.
--
-- H-A — v_consumo_vs_produccion_turno_tenant era security_invoker sobre una MV
--   a la que `authenticated` no tiene acceso: /analytics fallaba con 42501 para
--   cualquier rol. Las MV no soportan RLS, así que la vista ES la frontera: corre
--   con los privilegios de su dueño y exige dentro el tenant y el permiso.
-- H-B — el superuser lee la MV con service_role (la vista filtra por un claim
--   que ese JWT no lleva). Se hace explícito el GRANT del que depende.
-- H-D — la MV no tenía refresco programado.
-- DT-01 — el stock mínimo solo se comprobaba en el stock out manual; entregas y
--   tandas consumían sin alertar. fn_insumos_bajo_minimo alimenta un barrido.
-- =============================================================================

-- ── H-A / H-B ────────────────────────────────────────────────────────────────
CREATE OR REPLACE VIEW public.v_consumo_vs_produccion_turno_tenant
WITH (security_invoker = false, security_barrier = true) AS
SELECT * FROM public.mv_consumo_vs_produccion_turno
WHERE public.fn_puede_en_tenant('analytics:read', tenant_id);

REVOKE ALL ON public.v_consumo_vs_produccion_turno_tenant FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.v_consumo_vs_produccion_turno_tenant TO authenticated;

REVOKE ALL ON public.mv_consumo_vs_produccion_turno FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.mv_consumo_vs_produccion_turno TO service_role;

-- ── H-D ──────────────────────────────────────────────────────────────────────
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM cron.job WHERE jobname = 'refresh-analytics') THEN
    PERFORM cron.unschedule('refresh-analytics');
  END IF;
END $$;

SELECT cron.schedule(
  'refresh-analytics',
  '*/15 * * * *',
  $cron$ SELECT public.refresh_analytics_views(); $cron$
);

-- ── DT-01 ────────────────────────────────────────────────────────────────────
-- Stock utilizable = la misma definición que fn_descontar_insumo_fefo.
CREATE OR REPLACE FUNCTION public.fn_insumos_bajo_minimo(p_tenant_id uuid)
RETURNS TABLE (insumo_id uuid, nombre text, stock_actual numeric, stock_minimo numeric)
LANGUAGE sql STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT i.id, i.nombre, COALESCE(SUM(l.cantidad_actual), 0), i.stock_minimo
  FROM public.insumos i
  LEFT JOIN public.lotes l
    ON  l.insumo_id = i.id
    AND l.tenant_id = i.tenant_id
    AND l.activo
    AND l.deleted_at IS NULL
    AND (l.fecha_vencimiento IS NULL OR l.fecha_vencimiento >= CURRENT_DATE)
  WHERE i.tenant_id = p_tenant_id
    AND i.activo
    AND i.deleted_at IS NULL
    AND i.stock_minimo > 0
  GROUP BY i.id, i.nombre, i.stock_minimo
  HAVING COALESCE(SUM(l.cantidad_actual), 0) < i.stock_minimo
$$;

REVOKE ALL ON FUNCTION public.fn_insumos_bajo_minimo(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_insumos_bajo_minimo(uuid) TO service_role;

-- =============================================================================
-- ROLLBACK (manual):
--   SELECT cron.unschedule('refresh-analytics');
--   DROP FUNCTION public.fn_insumos_bajo_minimo(uuid);
--   La vista: reaplicar la definición de 20260527000000 (reabre H-A).
-- =============================================================================
