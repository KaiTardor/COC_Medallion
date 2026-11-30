with expected as (
    select
        war_type,
        id_player,
        id_clan,
        month_start_date,
        count(*) as wars_played,
        sum(attacks_available) as attacks_available,
        sum(attacks_used) as attacks_used,
        sum(recorded_attacks) as recorded_attacks,
        sum(recorded_defenses) as recorded_defenses
    from {{ ref('fct_war_player_participation') }}
    group by
        war_type,
        id_player,
        id_clan,
        month_start_date
),

actual as (
    select
        war_type,
        id_player,
        id_clan,
        month_start_date,
        wars_played,
        attacks_available,
        attacks_used,
        attacks_unused,
        recorded_attacks,
        recorded_defenses,
        attack_usage_pct,
        triple_rate_pct
    from {{ ref('player_war_performance') }}
),

issues as (
    select
        coalesce(e.war_type, a.war_type) as war_type,
        coalesce(e.id_player, a.id_player) as id_player,
        coalesce(e.id_clan, a.id_clan) as id_clan,
        coalesce(
            e.month_start_date,
            a.month_start_date
        ) as month_start_date
    from expected e
    full outer join actual a
        on e.war_type = a.war_type
        and e.id_player = a.id_player
        and e.id_clan = a.id_clan
        and e.month_start_date = a.month_start_date
    where e.id_player is null
        or a.id_player is null
        or e.wars_played is distinct from a.wars_played
        or e.attacks_available is distinct from a.attacks_available
        or e.attacks_used is distinct from a.attacks_used
        or e.recorded_attacks is distinct from a.recorded_attacks
        or e.recorded_defenses is distinct from a.recorded_defenses
        or a.attacks_used + a.attacks_unused <> a.attacks_available
        or a.attack_usage_pct < 0
        or a.attack_usage_pct > 100
        or a.triple_rate_pct < 0
        or a.triple_rate_pct > 100
)

select * from issues