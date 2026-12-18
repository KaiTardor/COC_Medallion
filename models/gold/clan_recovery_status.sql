{{ config(enabled=target.database == 'dev_coc', tags=['dev_clan_status']) }}

-- This projection is refreshed after ingestion finalizes the operational run.

select
    clan_tag,
    recovery_status,
    months_from,
    months_to,
    last_recovered_month
from {{ source('coc_control', 'clan_war_recovery_requests') }}
