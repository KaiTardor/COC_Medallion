with expected as (
    select
        'cwl' as war_type,
        id_cwl_war as source_war_id,
        id_participation,
        attacks_used,
        attacks_received,
        1 as attacks_available
    from {{ ref('cwl_war_participants') }}

    union all

    select
        'normal',
        id_normal_war,
        id_participation,
        attacks_used,
        attacks_received,
        2
    from {{ ref('normal_war_participants') }}
),

actual as (
    select
        war_type,
        id_participation,
        id_cwl_war,
        id_normal_war,
        id_group,
        round_number,
        attacks_available,
        attacks_used,
        attacks_unused,
        attacks_received,
        recorded_attacks,
        scored_attacks,
        triples
    from {{ ref('fct_war_player_participation') }}
),

issues as (
    select
        'participation_reconciliation' as issue,
        coalesce(
            e.id_participation,
            a.id_participation
        ) as id_participation
    from expected e
    full outer join actual a
        on e.id_participation = a.id_participation
        and e.war_type = a.war_type
    where e.id_participation is null
        or a.id_participation is null
        or e.source_war_id is distinct from
            coalesce(a.id_cwl_war, a.id_normal_war)
        or e.attacks_used is distinct from a.attacks_used
        or e.attacks_received is distinct from a.attacks_received
        or e.attacks_available is distinct from a.attacks_available
        or a.attacks_used is distinct from a.recorded_attacks
        or a.attacks_used > a.attacks_available
        or a.attacks_used < 0
        or a.attacks_unused < 0
        or a.attacks_used + a.attacks_unused
            <> a.attacks_available
        or a.scored_attacks > a.recorded_attacks
        or a.triples > a.scored_attacks

    union all

    select
        'invalid_war_type',
        id_participation
    from actual
    where (
        war_type = 'cwl'
        and (
            id_cwl_war is null
            or id_normal_war is not null
            or id_group is null
            or round_number is null
        )
    )
    or (
        war_type = 'normal'
        and (
            id_normal_war is null
            or id_cwl_war is not null
            or id_group is not null
            or round_number is not null
        )
    )
)

select * from issues