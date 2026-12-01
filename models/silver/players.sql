{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_player',
    on_schema_change='ignore'
) }}

with roster as (
    select
        id_player,
        season,
        player_tag,
        player_name,
        town_hall_level
    from (
        {{ coc_roster(ref('stg_groups')) }}
    ) as extracted_roster
),

cwl_dates as (
    select
        id_cwl_war,
        try_to_timestamp(
            payload:endTime::string,
            'yyyyMMdd\'T\'HHmmss.SSSX'
        ) as observed_at_utc
    from {{ ref('stg_cwl_wars') }}
    where war_state = 'warEnded'
),

cwl_lineups as (
    select
        p.id_player,
        p.season,
        p.player_tag,
        p.player_name,
        p.town_hall_level,
        w.observed_at_utc
    from (
        {{ coc_war_participants(ref('stg_cwl_wars')) }}
    ) p
    inner join cwl_dates w
        on p.id_cwl_war = w.id_cwl_war
),

normal_dates as (
    select
        id_normal_war,
        end_time_utc
    from {{ ref('stg_normal_war_details') }}
),

normal_lineups as (
    select
        p.id_player,
        p.season,
        p.player_tag,
        p.player_name,
        p.town_hall_level,
        w.end_time_utc as observed_at_utc
    from (
        {{ coc_war_participants(
            ref('stg_normal_war_details'),
            war_key='id_normal_war'
        ) }}
    ) p
    inner join normal_dates w
        on p.id_normal_war = w.id_normal_war
),

observations as (
    select
        id_player,
        season,
        player_tag,
        player_name,
        town_hall_level,
        observed_at_utc
    from cwl_lineups

    union all

    select
        id_player,
        season,
        player_tag,
        player_name,
        town_hall_level,
        observed_at_utc
    from normal_lineups

    union all

    select
        id_player,
        season,
        player_tag,
        player_name,
        town_hall_level,
        null::timestamp
    from roster
),

latest_names as (
    select
        id_player,
        player_tag,
        player_name
    from observations
    qualify row_number() over (
        partition by id_player
        order by
            (player_name is null),
            season desc nulls last,
            observed_at_utc desc nulls last,
            player_name
    ) = 1
),

latest_levels as (
    select
        id_player,
        town_hall_level
    from observations
    where town_hall_level is not null
    qualify row_number() over (
        partition by id_player
        order by
            season desc nulls last,
            observed_at_utc desc nulls last,
            town_hall_level desc
    ) = 1
),

players as (
    select
        n.id_player,
        n.player_tag,
        n.player_name,
        l.town_hall_level
    from latest_names n
    left join latest_levels l
        on n.id_player = l.id_player
),

model_rows as (
    {{ coc_changed_rows(
        'players',
        'id_player',
        [
            'player_tag',
            'player_name',
            'town_hall_level'
        ]
    ) }}
)

select * from model_rows