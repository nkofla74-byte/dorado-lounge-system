-- DT-01: el barrido de stock mínimo debe usar la misma definición de stock
-- utilizable que el FEFO (activo, no borrado, no vencido).
DO $$
DECLARE
  t  uuid := '11111111-1111-1111-1111-111111111111';
  ins uuid := 'cccccccc-0000-0000-0000-000000000001';
BEGIN
  PERFORM test.assert(
    NOT EXISTS (SELECT 1 FROM public.fn_insumos_bajo_minimo(t) WHERE insumo_id = ins),
    'insumo con stock suficiente reportado como bajo');

  UPDATE public.lotes SET cantidad_actual = 40 WHERE insumo_id = ins;
  PERFORM test.assert(
    (SELECT stock_actual FROM public.fn_insumos_bajo_minimo(t) WHERE insumo_id = ins) = 40,
    'no detecta el insumo por debajo del mínimo');

  UPDATE public.lotes SET cantidad_actual = 1000, fecha_vencimiento = CURRENT_DATE - 1
   WHERE insumo_id = ins;
  PERFORM test.assert(
    (SELECT stock_actual FROM public.fn_insumos_bajo_minimo(t) WHERE insumo_id = ins) = 0,
    'un lote vencido cuenta como stock utilizable');

  PERFORM test.assert(
    NOT EXISTS (SELECT 1 FROM public.fn_insumos_bajo_minimo('22222222-2222-2222-2222-222222222222')),
    'el barrido cruza tenants');
  PERFORM test.assert(
    NOT has_function_privilege('authenticated', 'public.fn_insumos_bajo_minimo(uuid)', 'EXECUTE')
    AND NOT has_function_privilege('anon', 'public.fn_insumos_bajo_minimo(uuid)', 'EXECUTE'),
    'fn_insumos_bajo_minimo es ejecutable por roles de aplicación');
END $$;
