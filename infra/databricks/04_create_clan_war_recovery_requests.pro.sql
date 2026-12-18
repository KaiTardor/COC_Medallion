-- Cola persistente de recuperaciones históricas de guerras normales
-- por clan. Idempotente por clan: una sola fila por clan_tag.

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

    created_at timestamp not null,
    updated_at timestamp not null,

    constraint pk_clan_war_recovery_requests primary key (request_id),
    constraint uq_clan_war_recovery_requests unique (clan_tag)
)
using delta
comment 'Solicitudes de recuperación histórica de guerras normales por clan';
