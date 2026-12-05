{{ config(materialized='table', file_format='delta') }}

with finished_wars as (
    select
        id_cwl_war,
        season,
        war_tag,
        payload
    from {{ ref('stg_cwl_wars') }}
    where war_state = 'warEnded'
),

member_attacks as (
    select
        w.id_cwl_war,
        w.season,
        w.war_tag,
        m.value:tag::string as player_tag,
        array_size(cast(m.value:attacks as array<variant>)) as attacks_used
    from finished_wars w,
        lateral explode(array(w.payload:clan, w.payload:opponent)) s,
        lateral variant_explode(s.col:members) m
),

violations as (
    select
        id_cwl_war,
        season,
        war_tag,
        player_tag,
        sum(attacks_used) as attacks_used
    from member_attacks
    group by id_cwl_war, season, war_tag, player_tag
    having sum(attacks_used) > 1
),

quarantined_wars as (
    select
        id_cwl_war,
        season,
        war_tag,
        count(*) as players_over_attack_limit,
        max(attacks_used) as max_attacks_per_player
    from violations
    group by id_cwl_war, season, war_tag
)

select * from quarantined_wars
