-- Comprobaciones de solo lectura tras aplicar las migraciones en DEV.

DESCRIBE TABLE dev_coc.control.pipeline_runs;

DESCRIBE TABLE dev_coc.control.clan_war_recovery_requests;

-- Debe devolver 0 filas: no puede haber dos solicitudes para un clan y modalidad.
SELECT clan_tag, coalesce(kind, 'warlog') AS kind, count(*) AS filas
FROM dev_coc.control.clan_war_recovery_requests
GROUP BY clan_tag, coalesce(kind, 'warlog')
HAVING count(*) > 1;

-- Debe devolver 2 filas TIMESTAMP/YES: el registro inserta ambos a null
-- y la reclamación/reapertura escribe o anula next_attempt_at.
SELECT column_name, data_type, is_nullable
FROM system.information_schema.columns
WHERE table_catalog = 'dev_coc'
  AND table_schema = 'control'
  AND table_name = 'clan_war_recovery_requests'
  AND column_name IN ('last_attempt_at', 'next_attempt_at')
ORDER BY ordinal_position;

-- Debe devolver 1 fila (kind STRING anulable): la migración la añade sin
-- recrear la tabla y las filas antiguas quedan como warlog.
SELECT column_name, data_type, is_nullable
FROM system.information_schema.columns
WHERE table_catalog = 'dev_coc'
  AND table_schema = 'control'
  AND table_name = 'clan_war_recovery_requests'
  AND column_name = 'kind';

-- Debe devolver 0 filas: una solicitud RUNNING siempre tiene dueño.
SELECT request_id
FROM dev_coc.control.clan_war_recovery_requests
WHERE request_status = 'RUNNING'
  AND (run_id IS NULL OR claim_expires_at IS NULL);
