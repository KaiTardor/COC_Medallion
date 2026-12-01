{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_roster_entry',
    on_schema_change='ignore'
) }}

with selected_groups as (
    {{ coc_groups_to_process(ref('stg_groups')) }}
),

members as (
    select
        id_group,
        id_group_clan,
        id_player,
        town_hall_level,
        player_name
    from (
        {{ coc_roster('selected_groups') }}
    ) as extracted_roster
),

roster as (
    select
        {{ coc_id('roster_entry', ['id_group_clan', 'id_player']) }} as id_roster_entry,
        id_group,
        id_group_clan,
        id_player,
        town_hall_level as town_hall_level_observed,
        player_name as player_name_observed
    from members
),

model_rows as (
    select
        r.*,
        g.group_source_hash
    from roster r
    inner join selected_groups g
        on r.id_group = g.id_group
)

select * from model_rows