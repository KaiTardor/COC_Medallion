{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_participation',
    on_schema_change='ignore',
    file_format='delta',
    pre_hook="{{ coc_remove_quarantined_cwl_wars() }}"
) }}

-- depends_on: {{ ref('stg_cwl_wars_quarantine') }}

with cwl_participants as (
    select
        id_participation,
        id_cwl_war,
        id_war_clan,
        id_player,
        town_hall_level,
        map_position,
        attacks_used,
        attacks_received
    from {{ ref('cwl_war_participants') }}
),

normal_participants as (
    select
        id_participation,
        id_normal_war,
        id_clan,
        id_player,
        town_hall_level,
        map_position,
        attacks_used,
        attacks_received
    from {{ ref('normal_war_participants') }}
),

war_clans as (
    select
        id_war_clan,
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
        id_group,
        round_number,
        attacks_per_member
    from {{ ref('cwl_wars') }}
),

normal_wars as (
    select
        id_normal_war,
        end_time_utc,
        attacks_per_member
    from {{ ref('normal_wars') }}
),

groups as (
    select
        id_group,
        id_season
    from {{ ref('cwl_groups') }}
),

seasons as (
    select
        id_season,
        month_start_date
    from {{ ref('cwl_seasons') }}
),

attacks as (
    select
        id_war,
        id_attacker,
        id_defender,
        stars,
        destruction_pct,
        matchup
    from {{ ref('fct_war_attacks') }}
),

participants as (
    select
        'cwl' as war_type,
        p.id_cwl_war as source_war_id,
        p.id_participation,
        p.id_player,
        c.id_clan,
        p.town_hall_level,
        p.map_position,
        p.attacks_used,
        p.attacks_received
    from cwl_participants p
    inner join war_clans wc
        on p.id_war_clan = wc.id_war_clan
    inner join group_clans c
        on wc.id_group_clan = c.id_group_clan

    union all

    select
        'normal',
        id_normal_war,
        id_participation,
        id_player,
        id_clan,
        town_hall_level,
        map_position,
        attacks_used,
        attacks_received
    from normal_participants
),

war_details as (
    select
        'cwl' as war_type,
        w.id_cwl_war as source_war_id,
        w.id_group,
        w.round_number,
        s.month_start_date,
        w.attacks_per_member
    from cwl_wars w
    inner join groups g
        on w.id_group = g.id_group
    inner join seasons s
        on g.id_season = s.id_season

    union all

    select
        'normal',
        id_normal_war,
        null::decimal(20, 0),
        null::integer,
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
        ),
        attacks_per_member
    from normal_wars
),

keyed_participants as (
    select
        p.*,
        {{ coc_id('war', [
            'p.war_type',
            'p.source_war_id'
        ]) }} as id_war
    from participants p
),

offensive_performance as (
    select
        id_war,
        id_attacker as id_player,
        count(*) as recorded_attacks,
        count(stars) as scored_attacks,
        sum(stars) as attack_stars,
        count(destruction_pct) as attacks_with_destruction,
        sum(destruction_pct) as destruction_sum,
        count_if(stars = 3) as triples,
        count_if(matchup = 'up-hit') as up_hits,
        count_if(matchup = 'same-TH') as same_th_hits,
        count_if(matchup = 'down-hit') as down_hits
    from attacks
    group by
        id_war,
        id_attacker
),

defensive_performance as (
    select
        id_war,
        id_defender as id_player,
        count(*) as recorded_defenses,
        max(stars) as max_stars_conceded,
        count_if(stars = 3) as triples_conceded
    from attacks
    group by
        id_war,
        id_defender
),

participation as (
    select
        p.id_participation,
        p.war_type,
        p.id_war,
        case
            when p.war_type = 'cwl'
                then p.source_war_id
        end as id_cwl_war,
        case
            when p.war_type = 'normal'
                then p.source_war_id
        end as id_normal_war,
        p.id_player,
        p.id_clan,
        w.id_group,
        w.month_start_date,
        w.round_number,
        p.town_hall_level,
        p.map_position,
        w.attacks_per_member as attacks_available,
        p.attacks_used,
        w.attacks_per_member - p.attacks_used
            as attacks_unused,
        p.attacks_received,
        coalesce(o.recorded_attacks, 0)
            as recorded_attacks,
        coalesce(o.scored_attacks, 0)
            as scored_attacks,
        o.attack_stars,
        coalesce(o.attacks_with_destruction, 0)
            as attacks_with_destruction,
        o.destruction_sum,
        coalesce(o.triples, 0) as triples,
        coalesce(o.up_hits, 0) as up_hits,
        coalesce(o.same_th_hits, 0) as same_th_hits,
        coalesce(o.down_hits, 0) as down_hits,
        coalesce(d.recorded_defenses, 0)
            as recorded_defenses,
        d.max_stars_conceded,
        coalesce(d.triples_conceded, 0)
            as triples_conceded
    from keyed_participants p
    inner join war_details w
        on p.war_type = w.war_type
        and p.source_war_id = w.source_war_id
    left join offensive_performance o
        on p.id_war = o.id_war
        and p.id_player = o.id_player
    left join defensive_performance d
        on p.id_war = d.id_war
        and p.id_player = d.id_player
),

model_rows as (
    {{ coc_changed_rows(
        'participation',
        'id_participation',
        [
            'war_type',
            'id_war',
            'id_cwl_war',
            'id_normal_war',
            'id_player',
            'id_clan',
            'id_group',
            'month_start_date',
            'round_number',
            'town_hall_level',
            'map_position',
            'attacks_available',
            'attacks_used',
            'attacks_unused',
            'attacks_received',
            'recorded_attacks',
            'scored_attacks',
            'attack_stars',
            'attacks_with_destruction',
            'destruction_sum',
            'triples',
            'up_hits',
            'same_th_hits',
            'down_hits',
            'recorded_defenses',
            'max_stars_conceded',
            'triples_conceded'
        ]
    ) }}
)

select * from model_rows