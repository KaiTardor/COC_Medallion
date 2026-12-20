{{ config(enabled=true) }}

-- This projection is refreshed after ingestion finalizes the operational run.
-- One row per clan with both recovery modalities (normal wars and CWL).

with source as (
    select
        clan_tag,
        coalesce(kind, 'warlog') as kind,
        recovery_status,
        months_from,
        months_to,
        last_recovered_month
    from {{ source('coc_control', 'clan_war_recovery_requests') }}
),

combined as (
    select
        coalesce(n.clan_tag, c.clan_tag) as clan_tag,
        n.recovery_status,
        n.months_from,
        n.months_to,
        n.last_recovered_month,
        c.recovery_status as cwl_recovery_status,
        c.months_from as cwl_months_from,
        c.months_to as cwl_months_to,
        c.last_recovered_month as cwl_last_recovered_month
    from (select * from source where kind = 'warlog') n
    full outer join (select * from source where kind = 'cwl') c
        on n.clan_tag = c.clan_tag
)

select * from combined
