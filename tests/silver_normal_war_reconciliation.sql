with details as (
    select
        id_normal_war,
        id_clan,
        id_opponent_clan,
        team_size,
        payload
    from {{ ref('stg_normal_war_details') }}
),

expected_sides as (
    select
        id_normal_war,
        id_clan,
        team_size,
        payload:clan.attacks::integer as expected_attacks,
        payload:clan.stars::integer as expected_stars,
        payload:clan.destructionPercentage::double
            as expected_destruction
    from details

    union all

    select
        id_normal_war,
        id_opponent_clan,
        team_size,
        payload:opponent.attacks::integer,
        payload:opponent.stars::integer,
        payload:opponent.destructionPercentage::double
    from details
),

participants as (
    select
        id_participation,
        id_normal_war,
        id_clan,
        attacks_used,
        attacks_received
    from {{ ref('normal_war_participants') }}
),

lineups as (
    select
        id_normal_war,
        id_clan,
        count(*) as players,
        sum(attacks_used) as lineup_attacks
    from participants
    group by
        id_normal_war,
        id_clan
),

attacks as (
    select
        a.id_normal_war,
        p.id_clan,
        count(*) as actual_attacks
    from {{ ref('normal_war_attacks') }} a
    inner join participants p
        on a.id_attacker_participation = p.id_participation
    group by
        a.id_normal_war,
        p.id_clan
),

attacks_by_player as (
    select
        id_attacker_participation,
        count(*) as actual_attacks
    from {{ ref('normal_war_attacks') }}
    group by id_attacker_participation
),

scoreboard as (
    select
        id_normal_war,
        id_clan_a as id_clan,
        attacks_used_a as attacks_used,
        stars_a as stars,
        destruction_pct_a as destruction_pct
    from {{ ref('normal_wars') }}

    union all

    select
        id_normal_war,
        id_clan_b,
        attacks_used_b,
        stars_b,
        destruction_pct_b
    from {{ ref('normal_wars') }}
),

issues as (
    select
        'lineup_size_mismatch' as issue,
        e.id_normal_war as id
    from expected_sides e
    left join lineups l
        on e.id_normal_war = l.id_normal_war
        and e.id_clan = l.id_clan
    where coalesce(l.players, 0)
        is distinct from e.team_size

    union all

    select
        'clan_attack_count_mismatch',
        e.id_normal_war
    from expected_sides e
    left join lineups l
        on e.id_normal_war = l.id_normal_war
        and e.id_clan = l.id_clan
    left join attacks a
        on e.id_normal_war = a.id_normal_war
        and e.id_clan = a.id_clan
    where coalesce(l.lineup_attacks, 0)
        <> coalesce(a.actual_attacks, 0)
        or (
            e.expected_attacks is not null
            and e.expected_attacks
                <> coalesce(a.actual_attacks, 0)
        )

    union all

    select
        'player_attack_count_mismatch',
        p.id_participation
    from participants p
    left join attacks_by_player a
        on p.id_participation = a.id_attacker_participation
    where p.attacks_used
        is distinct from coalesce(a.actual_attacks, 0)

    union all

    select
        'scoreboard_mismatch',
        e.id_normal_war
    from expected_sides e
    left join scoreboard s
        on e.id_normal_war = s.id_normal_war
        and e.id_clan = s.id_clan
    where s.id_normal_war is null
        or (
            e.expected_attacks is not null
            and e.expected_attacks
                is distinct from s.attacks_used
        )
        or (
            e.expected_stars is not null
            and e.expected_stars
                is distinct from s.stars
        )
        or (
            e.expected_destruction is not null
            and (
                s.destruction_pct is null
                or abs(
                    e.expected_destruction
                    - s.destruction_pct
                ) > 0.0001
            )
        )
)

select * from issues