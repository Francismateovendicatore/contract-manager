DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'pagos' AND column_name = 'numero_recibo'
  ) THEN
    RAISE EXCEPTION 'Ejecuta primero recibos_migracion.sql';
  END IF;
END $$;

ALTER TABLE pagos ADD COLUMN IF NOT EXISTS periodo text;

UPDATE pagos
SET periodo = anio::text || '-' || to_char(fecha_pago::date, 'MM')
WHERE periodo IS NULL AND fecha_pago IS NOT NULL AND anio IS NOT NULL;

CREATE OR REPLACE FUNCTION fijar_periodo() RETURNS trigger AS $$
BEGIN
  IF NEW.mes BETWEEN 1 AND 12 AND NEW.anio IS NOT NULL THEN
    IF TG_OP = 'INSERT'
       OR NEW.mes  IS DISTINCT FROM OLD.mes
       OR NEW.anio IS DISTINCT FROM OLD.anio THEN
      NEW.periodo := NEW.anio::text || '-' || lpad(NEW.mes::text, 2, '0');
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_fijar_periodo ON pagos;
CREATE TRIGGER trg_fijar_periodo
  BEFORE INSERT OR UPDATE ON pagos
  FOR EACH ROW EXECUTE FUNCTION fijar_periodo();

DROP INDEX IF EXISTS pagos_numero_recibo_uq;
CREATE INDEX IF NOT EXISTS pagos_numero_recibo_ix ON pagos (numero_recibo);
CREATE UNIQUE INDEX IF NOT EXISTS pagos_recibo_periodo_uq
  ON pagos (numero_recibo, contrato_id, periodo);

CREATE OR REPLACE FUNCTION nuevo_numero_recibo(p_fecha date DEFAULT CURRENT_DATE)
RETURNS text AS $$
  SELECT 'REC-' || to_char(p_fecha, 'YYYY') || '-' || lpad(nextval('recibo_seq')::text, 5, '0');
$$ LANGUAGE sql;

GRANT EXECUTE ON FUNCTION nuevo_numero_recibo(date) TO anon, authenticated;

NOTIFY pgrst, 'reload schema';