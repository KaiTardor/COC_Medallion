{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_participation',
    on_schema_change='ignore'
) }}

with participants as (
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

wars as (
    select
        id_cwl_war,
        id_group,
        round_number,
        attacks_per_member
    from {{ ref('cwl_wars') }}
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
        id_cwl_war,
        id_attacker,
        id_defender,
        stars,
        destruction_pct,
        matchup
    from {{ ref('fct_cwl_attacks') }}
),

offensive_performance as (
    select
        id_cwl_war,
        id_attacker as id_player,
        count(*) as recorded_attacks,
        count(stars) as scored_attacks,
        sum(stars) as attack_stars,
        count(destruction_pct) as attacks_with_destruction,
        sum(destruction_pct) as destruction_sum,
        count(case when stars = 3 then 1 end) as triples,
        count(case when matchup = 'up-hit' then 1 end) as up_hits,
        count(case when matchup = 'same-TH' then 1 end) as same_th_hits,
        count(case when matchup = 'down-hit' then 1 end) as down_hits
    from attacks
    group by id_cwl_war, id_attacker
),

defensive_performance as (
    select
        id_cwl_war,
        id_defender as id_player,
        count(*) as recorded_defenses,
        max(stars) as max_stars_conceded,
        count(case when stars = 3 then 1 end) as triples_conceded
    from attacks
    group by id_cwl_war, id_defender
),

participation as (
    select
        p.id_participation,
        p.id_cwl_war,
        p.id_player,
        c.id_clan,
        w.id_group,
        s.month_start_date,
        w.round_number,
        p.town_hall_level,
        p.map_position,
        w.attacks_per_member as attacks_available,
        p.attacks_used,
        w.attacks_per_member - p.attacks_used as attacks_unused,
        p.attacks_received,
        coalesce(o.recorded_attacks, 0) as recorded_attacks,
        coalesce(o.scored_attacks, 0) as scored_attacks,
        o.attack_stars,
        coalesce(o.attacks_with_destruction, 0) as attacks_with_destruction,
        o.destruction_sum,
        coalesce(o.triples, 0) as triples,
        coalesce(o.up_hits, 0) as up_hits,
        coalesce(o.same_th_hits, 0) as same_th_hits,
        coalesce(o.down_hits, 0) as down_hits,
        coalesce(d.recorded_defenses, 0) as recorded_defenses,
        d.max_stars_conceded,
        coalesce(d.triples_conceded, 0) as triples_conceded
    from participants p
    inner join war_clans wc
        on p.id_war_clan = wc.id_war_clan
    inner join group_clans c
        on wc.id_group_clan = c.id_group_clan
    inner join wars w
        on p.id_cwl_war = w.id_cwl_war
    inner join groups g
        on w.id_group = g.id_group
    inner join seasons s
        on g.id_season = s.id_season
    left join offensive_performance o
        on p.id_cwl_war = o.id_cwl_war
        and p.id_player = o.id_player
    left join defensive_performance d
        on p.id_cwl_war = d.id_cwl_war
        and p.id_player = d.id_player
),

model_rows as (
    {{ coc_changed_rows(
        'participation',
        'id_participation',
        [
            'id_cwl_war',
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