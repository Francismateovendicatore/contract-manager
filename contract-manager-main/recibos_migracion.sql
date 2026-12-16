ALTER TABLE pagos ADD COLUMN IF NOT EXISTS numero_recibo text;
ALTER TABLE pagos ADD COLUMN IF NOT EXISTS hora_pago time;
ALTER TABLE pagos ADD COLUMN IF NOT EXISTS created_at timestamptz DEFAULT now();

CREATE SEQUENCE IF NOT EXISTS recibo_seq START 1;

CREATE OR REPLACE FUNCTION asignar_numero_recibo() RETURNS trigger AS $$
BEGIN
  IF NEW.numero_recibo IS NULL OR NEW.numero_recibo = '' THEN
    NEW.numero_recibo := 'REC-'
      || to_char(COALESCE(NEW.fecha_pago, CURRENT_DATE), 'YYYY')
      || '-' || lpad(nextval('recibo_seq')::text, 5, '0');
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_asignar_numero_recibo ON pagos;
CREATE TRIGGER trg_asignar_numero_recibo
  BEFORE INSERT ON pagos
  FOR EACH ROW EXECUTE FUNCTION asignar_numero_recibo();

CREATE OR REPLACE FUNCTION proteger_numero_recibo() RETURNS trigger AS $$
BEGIN
  IF OLD.numero_recibo IS NOT NULL THEN
    NEW.numero_recibo := OLD.numero_recibo;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_proteger_numero_recibo ON pagos;
CREATE TRIGGER trg_proteger_numero_recibo
  BEFORE UPDATE ON pagos
  FOR EACH ROW EXECUTE FUNCTION proteger_numero_recibo();

DO $$
DECLARE r record;
BEGIN
  FOR r IN
    SELECT id, fecha_pago FROM pagos
    WHERE numero_recibo IS NULL
    ORDER BY fecha_pago, created_at, id
  LOOP
    UPDATE pagos
    SET numero_recibo = 'REC-' || to_char(r.fecha_pago, 'YYYY')
                        || '-' || lpad(nextval('recibo_seq')::text, 5, '0')
    WHERE id = r.id;
  END LOOP;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS pagos_numero_recibo_uq ON pagos (numero_recibo);

NOTIFY pgrst, 'reload schema';