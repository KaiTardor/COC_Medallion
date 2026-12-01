with wars as (
    select
        id_normal_war,
        id_clan_a,
        id_clan_b,
        attacks_per_member
    from {{ ref('normal_wars') }}
),

participants as (
    select
        id_participation,
        id_normal_war,
        id_clan,
        id_player,
        attacks_used,
        town_hall_level
    from {{ ref('normal_war_participants') }}
),

attacks as (
    select
        id_attack,
        id_normal_war,
        id_attacker_participation,
        id_defender_participation,
        attack_order,
        destruction_pct,
        duration,
        matchup
    from {{ ref('normal_war_attacks') }}
),

issues as (
    select
        'participant_outside_war' as issue,
        p.id_participation as id
    from participants p
    inner join wars w
        on p.id_normal_war = w.id_normal_war
    where p.id_clan is distinct from w.id_clan_a
        and p.id_clan is distinct from w.id_clan_b

    union all

    select
        'attacks_limit_exceeded',
        p.id_participation
    from participants p
    inner join wars w
        on p.id_normal_war = w.id_normal_war
    where p.attacks_used < 0
        or p.attacks_used > w.attacks_per_member

    union all

    select
        'attack_participants_mismatch',
        a.id_attack
    from attacks a
    left join participants p
        on a.id_attacker_participation = p.id_participation
    left join participants d
        on a.id_defender_participation = d.id_participation
    where a.id_normal_war is distinct from p.id_normal_war
        or a.id_normal_war is distinct from d.id_normal_war
        or p.id_clan = d.id_clan
        or p.id_player = d.id_player

    union all

    select
        'invalid_attack_metrics',
        id_attack
    from attacks
    where attack_order <= 0
        or destruction_pct < 0
        or destruction_pct > 100
        or duration < 0

    union all

    select
        'incorrect_matchup',
        a.id_attack
    from attacks a
    inner join participants p
        on a.id_attacker_participation = p.id_participation
    inner join participants d
        on a.id_defender_participation = d.id_participation
    where a.matchup is distinct from (
        case
            when p.town_hall_level is null
                or d.town_hall_level is null then null
            when p.town_hall_level > d.town_hall_level
                then 'down-hit'
            when p.town_hall_level < d.town_hall_level
                then 'up-hit'
            else 'same-TH'
        end
    )
)

select * from issues