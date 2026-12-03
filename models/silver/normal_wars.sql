{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_normal_war',
    on_schema_change='ignore',
    file_format='delta'
) }}

with warlog as (
    select
        id_normal_war,
        end_time_utc,
        clan_tag,
        clan_a_tag,
        id_clan,
        id_opponent_clan,
        team_size,
        attacks_per_member,
        war_id,
        attacks_used,
        stars,
        destruction_pct,
        payload,
        payload:clan.expEarned::integer as exp_earned,
        result
    from {{ ref('stg_normal_wars') }}
),

details as (
    select
        id_normal_war,
        end_time_utc,
        clan_a_tag,
        team_size,
        attacks_per_member,
        war_id,
        payload
    from {{ ref('stg_normal_war_details') }}
),

detail_perspectives as (
    select
        d.id_normal_war,
        d.end_time_utc,
        s.clan:tag::string as clan_tag,
        d.clan_a_tag,
        {{ coc_id('clan', ['s.clan:tag::string']) }} as id_clan,
        {{ coc_id('clan', ['s.opponent:tag::string']) }} as id_opponent_clan,
        d.team_size,
        d.attacks_per_member,
        d.war_id,
        s.clan:attacks::integer as attacks_used,
        s.clan:stars::integer as stars,
        s.clan:destructionPercentage::double as destruction_pct,
        parse_json(
            to_json(
                named_struct(
                    'clan', s.clan,
                    'opponent', s.opponent
                )
            )
        ) as payload,
        s.clan:expEarned::integer as exp_earned,
        case
            when s.clan:stars::integer >
                s.opponent:stars::integer then 'win'
            when s.clan:stars::integer <
                s.opponent:stars::integer then 'lose'
            when s.clan:destructionPercentage::double >
                s.opponent:destructionPercentage::double then 'win'
            when s.clan:destructionPercentage::double <
                s.opponent:destructionPercentage::double then 'lose'
            when s.clan:stars::integer =
                s.opponent:stars::integer
                and s.clan:destructionPercentage::double =
                    s.opponent:destructionPercentage::double then 'tie'
        end as result
    from details d,
        lateral inline(
            array(
                named_struct(
                    'clan', d.payload:clan,
                    'opponent', d.payload:opponent
                ),
                named_struct(
                    'clan', d.payload:opponent,
                    'opponent', d.payload:clan
                )
            )
        ) s
),

war_inputs as (
    select
        d.id_normal_war,
        d.end_time_utc,
        d.clan_tag,
        d.clan_a_tag,
        d.id_clan,
        d.id_opponent_clan,
        d.team_size,
        d.attacks_per_member,
        d.war_id,
        coalesce(d.attacks_used, w.attacks_used) as attacks_used,
        coalesce(d.stars, w.stars) as stars,
        coalesce(d.destruction_pct, w.destruction_pct)
            as destruction_pct,
        d.payload,
        coalesce(w.exp_earned, d.exp_earned) as exp_earned,
        coalesce(d.result, w.result) as result
    from detail_perspectives d
    left join warlog w
        on d.id_normal_war = w.id_normal_war
        and d.clan_tag = w.clan_tag

    union all

    select w.*
    from warlog w
    left anti join detail_perspectives d
        on w.id_normal_war = d.id_normal_war
        and w.clan_tag = d.clan_tag
),

{{ coc_wars_to_process(
    'id_normal_war',
    [
        'clan_tag',
        'war_id',
        'payload',
        'result',
        'attacks_used',
        'stars',
        'destruction_pct',
        'exp_earned'
    ]
) }},

captures as (
    select
        id_normal_war,
        end_time_utc,
        clan_tag = clan_a_tag as from_a,
        if(
            clan_tag = clan_a_tag,
            id_clan,
            id_opponent_clan
        ) as id_clan_a,
        if(
            clan_tag = clan_a_tag,
            id_opponent_clan,
            id_clan
        ) as id_clan_b,
        team_size,
        attacks_per_member,
        war_id,
        attacks_used,
        stars,
        destruction_pct,
        exp_earned,
        payload:opponent.stars::integer as opponent_stars,
        payload:opponent.destructionPercentage::double
            as opponent_destruction_pct,
        result
    from selected_wars
),

wars as (
    select
        id_normal_war,
        end_time_utc,
        id_clan_a,
        id_clan_b,
        max(team_size) as team_size,
        max(attacks_per_member) as attacks_per_member,
        min(war_id) as war_id_source,
        bool_or(from_a) as observed_a,
        max(if(from_a, attacks_used, null)) as attacks_used_a,
        coalesce(
            max(if(from_a, stars, null)),
            max(if(not from_a, opponent_stars, null))
        ) as stars_a,
        coalesce(
            max(if(from_a, destruction_pct, null)),
            max(if(not from_a, opponent_destruction_pct, null))
        ) as destruction_pct_a,
        max(if(from_a, exp_earned, null)) as exp_earned_a,
        coalesce(
            max(if(from_a, result, null)),
            max(if(not from_a, case result
                when 'win' then 'lose'
                when 'lose' then 'win'
                when 'tie' then 'tie'
            end, null))
        ) as result_a,
        bool_or(not from_a) as observed_b,
        max(if(not from_a, attacks_used, null)) as attacks_used_b,
        coalesce(
            max(if(not from_a, stars, null)),
            max(if(from_a, opponent_stars, null))
        ) as stars_b,
        coalesce(
            max(if(not from_a, destruction_pct, null)),
            max(if(from_a, opponent_destruction_pct, null))
        ) as destruction_pct_b,
        max(if(not from_a, exp_earned, null)) as exp_earned_b
    from captures
    group by
        id_normal_war,
        end_time_utc,
        id_clan_a,
        id_clan_b
),

model_rows as (
    {{ coc_war_rows('wars', 'id_normal_war') }}
)

select * from model_rows