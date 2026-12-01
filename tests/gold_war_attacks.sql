with expected as (
    select
        'cwl' as war_type,
        id_attack,
        id_cwl_war as source_war_id,
        attack_order,
        stars,
        destruction_pct,
        matchup,
        duration
    from {{ ref('attacks_defenses') }}

    union all

    select
        'normal',
        id_attack,
        id_normal_war,
        attack_order,
        stars,
        destruction_pct,
        matchup,
        duration
    from {{ ref('normal_war_attacks') }}
),

actual as (
    select
        war_type,
        id_attack,
        id_war,
        id_cwl_war,
        id_normal_war,
        id_group,
        id_attacker,
        id_defender,
        id_attacker_clan,
        id_defender_clan,
        attack_order,
        stars,
        destruction_pct,
        matchup,
        duration
    from {{ ref('fct_war_attacks') }}
),

issues as (
    select
        'attack_reconciliation' as issue,
        coalesce(e.id_attack, a.id_attack) as id_attack
    from expected e
    full outer join actual a
        on e.id_attack = a.id_attack
        and e.war_type = a.war_type
    where e.id_attack is null
        or a.id_attack is null
        or e.source_war_id is distinct from
            coalesce(a.id_cwl_war, a.id_normal_war)
        or e.attack_order is distinct from a.attack_order
        or e.stars is distinct from a.stars
        or e.destruction_pct is distinct from a.destruction_pct
        or e.matchup is distinct from a.matchup
        or e.duration is distinct from a.duration

    union all

    select
        'invalid_war_type',
        id_attack
    from actual
    where (
        war_type = 'cwl'
        and (
            id_cwl_war is null
            or id_normal_war is not null
            or id_group is null
        )
    )
    or (
        war_type = 'normal'
        and (
            id_normal_war is null
            or id_cwl_war is not null
            or id_group is not null
        )
    )

    union all

    select
        'invalid_attack_relationship',
        id_attack
    from actual
    where id_attacker = id_defender
        or id_attacker_clan = id_defender_clan
)

select * from issues