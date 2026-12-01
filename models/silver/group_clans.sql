{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_group_clan',
    on_schema_change='ignore'
) }}

with selected_groups as (
    {{ coc_groups_to_process(ref('stg_groups')) }}
),

registered as (
    select
        id_group_clan,
        id_group,
        id_clan,
        clan_level as clan_level_observed
    from (
        {{ coc_group_clans('selected_groups') }}
    ) as extracted_group_clans
),

group_clans as (
    select
        r.*,
        g.group_source_hash
    from registered r
    inner join selected_groups g
        on r.id_group = g.id_group
)

select * from group_clans