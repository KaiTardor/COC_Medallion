{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_attack',
    on_schema_change='ignore',
    file_format='delta',
    pre_hook="{{ coc_remove_quarantined_cwl_wars() }}"
) }}

-- depends_on: {{ ref('stg_cwl_wars_quarantine') }}

with cwl_attack_events as (
    select
        id_attack,
        id_cwl_war,
        attack_order,
        id_attacker_participation,
        id_defender_participation,
        matchup,
        stars,
        destruction_pct,
        duration
    from {{ ref('attacks_defenses') }}
),

normal_attack_events as (
    select
        id_attack,
        id_normal_war,
        attack_order,
        id_attacker_participation,
        id_defender_participation,
        matchup,
        stars,
        destruction_pct,
        duration
    from {{ ref('normal_war_attacks') }}
),

cwl_participants as (
    select
        id_participation,
        id_war_clan,
        id_player,
        town_hall_level
    from {{ ref('cwl_war_participants') }}
),

normal_participants as (
    select
        id_participation,
        id_normal_war,
        id_clan,
        id_player,
        town_hall_level
    from {{ ref('normal_war_participants') }}
),

war_clans as (
    select
        id_war_clan,
        id_cwl_war,
        id_group_clan
    from {{ ref('cwl_war_clans') }}
),

group_clans as (
    select
        id_group_clan,
        id_clan
    from {{ ref('group_clans') }}
),

cwl_wars as (
    select
        id_cwl_war,
        id_group
    from {{ ref('cwl_wars') }}
),

normal_wars as (
    select
        id_normal_war,
        end_time_utc
    from {{ ref('normal_wars') }}
),

cwl_groups as (
    select
        id_group,
        id_season
    from {{ ref('cwl_groups') }}
),

cwl_seasons as (
    select
        id_season,
        month_start_date
    from {{ ref('cwl_seasons') }}
),

participants as (
    select
        'cwl' as war_type,
        s.id_cwl_war as source_war_id,
        p.id_participation,
        p.id_player,
        g.id_clan,
        p.town_hall_level
    from cwl_participants p
    inner join war_clans s
        on p.id_war_clan = s.id_war_clan
    inner join group_clans g
        on s.id_group_clan = g.id_group_clan

    union all

    select
        'normal',
        id_normal_war,
        id_participation,
        id_player,
        id_clan,
        town_hall_level
    from normal_participants
),

attack_events as (
    select
        'cwl' as war_type,
        id_cwl_war as source_war_id,
        id_attack,
        attack_order,
        id_attacker_participation,
        id_defender_participation,
        matchup,
        stars,
        destruction_pct,
        duration
    from cwl_attack_events

    union all

    select
        'normal',
        id_normal_war,
        id_attack,
        attack_order,
        id_attacker_participation,
        id_defender_participation,
        matchup,
        stars,
        destruction_pct,
        duration
    from normal_attack_events
),

war_details as (
    select
        'cwl' as war_type,
        w.id_cwl_war as source_war_id,
        w.id_group,
        s.month_start_date
    from cwl_wars w
    inner join cwl_groups g
        on w.id_group = g.id_group
    inner join cwl_seasons s
        on g.id_season = s.id_season

    union all

    select
        'normal',
        id_normal_war,
        null::decimal(20, 0),
        trunc(
            date_from_unix_date(
                cast(
                    floor(
                        unix_micros(end_time_utc)
                        / 86400000000L
                    ) as integer
                )
            ),
            'month'
        )
    from normal_wars
),

attacks as (
    select
        a.id_attack,
        a.war_type,
        {{ coc_id('war', [
            'a.war_type',
            'a.source_war_id'
        ]) }} as id_war,
        case
            when a.war_type = 'cwl'
                then a.source_war_id
        end as id_cwl_war,
        case
            when a.war_type = 'normal'
                then a.source_war_id
        end as id_normal_war,
        a.attack_order,
        w.id_group,
        w.month_start_date,
        p.id_player as id_attacker,
        d.id_player as id_defender,
        p.id_clan as id_attacker_clan,
        d.id_clan as id_defender_clan,
        p.town_hall_level as attacker_th,
        d.town_hall_level as defender_th,
        a.matchup,
        a.stars,
        a.destruction_pct,
        a.duration
    from attack_events a
    inner join participants p
        on a.war_type = p.war_type
        and a.source_war_id = p.source_war_id
        and a.id_attacker_participation = p.id_participation
    inner join participants d
        on a.war_type = d.war_type
        and a.source_war_id = d.source_war_id
        and a.id_defender_participation = d.id_participation
    inner join war_details w
        on a.war_type = w.war_type
        and a.source_war_id = w.source_war_id
),

model_rows as (
    {{ coc_changed_rows(
        'attacks',
        'id_attack',
        [
            'war_type',
            'id_war',
            'id_cwl_war',
            'id_normal_war',
            'attack_order',
            'id_group',
            'month_start_date',
            'id_attacker',
            'id_defender',
            'id_attacker_clan',
            'id_defender_clan',
            'attacker_th',
            'defender_th',
            'matchup',
            'stars',
            'destruction_pct',
            'duration'
        ]
    ) }}
)

select * from model_rows