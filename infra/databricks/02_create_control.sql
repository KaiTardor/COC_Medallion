create schema if not exists dev_coc.control
comment 'Control operacional de la monitorización de clanes';

create table if not exists dev_coc.control.clan_tracking (
    clan_tag string not null,

    tracking_status string not null,
    priority int not null,
    discovery_source string not null,

    first_seen_at timestamp not null,
    last_seen_at timestamp not null,
    last_activity_at timestamp,

    tracking_until timestamp,
    manual_tracking boolean not null,

    warlog_last_attempt_at timestamp,
    warlog_last_success_at timestamp,
    warlog_last_status string,
    warlog_next_fetch_at timestamp,

    currentwar_last_attempt_at timestamp,
    currentwar_last_success_at timestamp,
    currentwar_last_status string,
    currentwar_next_fetch_at timestamp,

    current_war_end_at timestamp,

    updated_at timestamp not null,

    constraint pk_clan_tracking primary key (clan_tag)
)
using delta
comment 'Estado operacional y planificación de consultas a la API por clan';