-- Cola persistente de recuperaciones históricas por clan y modalidad
-- (guerras normales y CWL).
-- Nota: Databricks no trata PRIMARY KEY/UNIQUE como restricciones
-- obligatorias; la unicidad lógica clan_tag + kind se garantiza con MERGE
-- (rama WHEN MATCHED sin efecto) en el registro idempotente.
-- kind distingue warlog (guerras normales) y cwl; las filas anteriores
-- a la migración se marcan como warlog.

CREATE TABLE IF NOT EXISTS pro_coc.control.clan_war_recovery_requests (
    request_id string not null,
    clan_tag string not null,

    request_status string not null,
    recovery_status string not null,

    priority int not null,
    not_before_at timestamp,

    activation_started_at timestamp,
    months_from string not null,
    months_to string,

    max_requests int not null,
    max_429_retries int not null,

    warlog_from timestamp,
    attempt_count int not null,
    last_attempt_at timestamp,
    next_attempt_at timestamp,

    last_error_code string,
    last_error_message string,

    run_id string,
    claim_expires_at timestamp,
    last_recovered_month string,

    created_at timestamp not null,
    updated_at timestamp not null,

    kind string
)
using delta
comment 'Solicitudes de recuperación histórica de guerras normales por clan';
