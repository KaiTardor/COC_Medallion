with participations as (
    select
        war_type,
        id_player,
        id_clan,
        month_start_date,
        attacks_available,
        attacks_used,
        attacks_unused,
        recorded_attacks,
        scored_attacks,
        attack_stars,
        attacks_with_destruction,
        destruction_sum,
        triples,
        up_hits,
        same_th_hits,
        down_hits,
        attacks_received,
        recorded_defenses,
        max_stars_conceded,
        triples_conceded
    from {{ ref('fct_war_player_participation') }}
),

player_totals as (
    select
        war_type,
        id_player,
        id_clan,
        month_start_date,
        count(*) as wars_played,
        sum(attacks_available) as attacks_available,
        sum(attacks_used) as attacks_used,
        sum(attacks_unused) as attacks_unused,
        sum(recorded_attacks) as recorded_attacks,
        sum(scored_attacks) as scored_attacks,
        sum(attack_stars) as attack_stars,
        sum(attacks_with_destruction) as attacks_with_destruction,
        sum(destruction_sum) as destruction_sum,
        sum(triples) as triples,
        sum(up_hits) as up_hits,
        sum(same_th_hits) as same_th_hits,
        sum(down_hits) as down_hits,
        sum(attacks_received) as attacks_received,
        count(attacks_received) as wars_with_declared_defenses,
        sum(recorded_defenses) as recorded_defenses,
        count(max_stars_conceded) as wars_with_scored_defense,
        sum(max_stars_conceded) as max_stars_conceded_sum,
        sum(triples_conceded) as triples_conceded
    from participations
    group by
        war_type,
        id_player,
        id_clan,
        month_start_date
),

performance as (
    select
        player_totals.*,

        100.0 * attacks_used
            / nullif(attacks_available, 0)
            as attack_usage_pct,

        attack_stars
            / nullif(scored_attacks, 0)
            as avg_stars,

        destruction_sum
            / nullif(attacks_with_destruction, 0)
            as avg_destruction_pct,

        100.0 * triples
            / nullif(scored_attacks, 0)
            as triple_rate_pct,

        recorded_attacks
            / nullif(wars_played, 0)
            as avg_attacks_per_war,

        max_stars_conceded_sum
            / nullif(wars_with_scored_defense, 0)
            as avg_max_stars_conceded,

        100.0 * triples_conceded
            / nullif(recorded_defenses, 0)
            as recorded_triples_conceded_pct

    from player_totals
)

select * from performance