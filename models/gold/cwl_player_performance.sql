with roster as (
    select
        id_group_clan,
        id_player
    from {{ ref('cwl_roster') }}
),

group_clans as (
    select
        id_group_clan,
        id_group,
        id_clan
    from {{ ref('group_clans') }}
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

war_results as (
    select
        id_group,
        id_clan
    from {{ ref('fct_war_results') }}
    where war_type = 'cwl'
        and attacks_available is not null
),

participations as (
    select
        id_player,
        id_clan,
        id_group,
        attacks_available,
        attacks_used,
        attacks_unused,
        scored_attacks,
        attack_stars,
        attacks_with_destruction,
        destruction_sum,
        triples,
        up_hits,
        same_th_hits,
        down_hits,
        recorded_defenses,
        max_stars_conceded,
        triples_conceded
    from {{ ref('fct_war_player_participation') }}
    where war_type = 'cwl'
),

registered_players as (
    select
        r.id_player,
        c.id_clan,
        c.id_group
    from roster r
    inner join group_clans c
        on r.id_group_clan = c.id_group_clan
),

competition_players as (
    select
        id_player,
        id_clan,
        id_group
    from registered_players

    union

    select
        id_player,
        id_clan,
        id_group
    from participations
),

clan_wars as (
    select
        id_group,
        id_clan,
        count(*) as clan_wars_played
    from war_results
    group by id_group, id_clan
),

player_totals as (
    select
        id_player,
        id_clan,
        id_group,
        count(*) as wars_played,
        sum(attacks_available) as attacks_available,
        sum(attacks_used) as attacks_used,
        sum(attacks_unused) as attacks_unused,
        sum(scored_attacks) as scored_attacks,
        sum(attack_stars) as attack_stars,
        sum(attacks_with_destruction) as attacks_with_destruction,
        sum(destruction_sum) as destruction_sum,
        sum(triples) as triples,
        sum(up_hits) as up_hits,
        sum(same_th_hits) as same_th_hits,
        sum(down_hits) as down_hits,
        sum(recorded_defenses) as recorded_defenses,
        count(max_stars_conceded) as wars_with_scored_defense,
        sum(max_stars_conceded) as max_stars_conceded_sum,
        sum(triples_conceded) as triples_conceded
    from participations
    group by id_player, id_clan, id_group
),

performance as (
    select
        p.id_player,
        p.id_clan,
        p.id_group,
        s.month_start_date,
        r.id_player is not null as is_registered,
        coalesce(w.clan_wars_played, 0) as clan_wars_played,
        coalesce(t.wars_played, 0) as wars_played,
        coalesce(t.attacks_available, 0) as attacks_available,
        coalesce(t.attacks_used, 0) as attacks_used,
        coalesce(t.attacks_unused, 0) as attacks_unused,
        coalesce(t.scored_attacks, 0) as scored_attacks,
        t.attack_stars,
        coalesce(t.attacks_with_destruction, 0) as attacks_with_destruction,
        t.destruction_sum,
        coalesce(t.triples, 0) as triples,
        coalesce(t.up_hits, 0) as up_hits,
        coalesce(t.same_th_hits, 0) as same_th_hits,
        coalesce(t.down_hits, 0) as down_hits,
        coalesce(t.recorded_defenses, 0) as recorded_defenses,
        coalesce(t.wars_with_scored_defense, 0) as wars_with_scored_defense,
        t.max_stars_conceded_sum,
        coalesce(t.triples_conceded, 0) as triples_conceded
    from competition_players p
    inner join groups g
        on p.id_group = g.id_group
    inner join seasons s
        on g.id_season = s.id_season
    left join registered_players r
        on p.id_player = r.id_player
        and p.id_clan = r.id_clan
        and p.id_group = r.id_group
    left join clan_wars w
        on p.id_clan = w.id_clan
        and p.id_group = w.id_group
    left join player_totals t
        on p.id_player = t.id_player
        and p.id_clan = t.id_clan
        and p.id_group = t.id_group
),

metrics as (
    select
        performance.*,
        100.0 * wars_played
            / nullif(clan_wars_played, 0) as participation_rate_pct,
        100.0 * attacks_used
            / nullif(attacks_available, 0) as attack_usage_pct,
        attack_stars
            / nullif(scored_attacks, 0) as avg_stars,
        destruction_sum
            / nullif(attacks_with_destruction, 0) as avg_destruction_pct,
        100.0 * triples
            / nullif(scored_attacks, 0) as triple_rate_pct,
        max_stars_conceded_sum
            / nullif(wars_with_scored_defense, 0) as avg_max_stars_conceded
    from performance
)

select * from metrics