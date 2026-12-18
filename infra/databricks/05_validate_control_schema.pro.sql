-- Comprobaciones de solo lectura tras aplicar las migraciones en DEV.

DESCRIBE TABLE pro_coc.control.pipeline_runs;

DESCRIBE TABLE pro_coc.control.clan_war_recovery_requests;

-- Debe devolver 0 filas: no puede haber dos solicitudes para un clan.
SELECT clan_tag, count(*) AS filas
FROM pro_coc.control.clan_war_recovery_requests
GROUP BY clan_tag
HAVING count(*) > 1;

-- Debe devolver 0 filas: una solicitud RUNNING siempre tiene dueño.
SELECT request_id
FROM pro_coc.control.clan_war_recovery_requests
WHERE request_status = 'RUNNING'
  AND (run_id IS NULL OR claim_expires_at IS NULL);
