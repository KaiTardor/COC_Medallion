with expected as (
    select
        id_participation,
        attacks_used
    from {{ ref('cwl_war_participants') }}
),

actual as (
    select
        id_participation,
        attacks_available,
        attacks_used,
        attacks_unused,
        recorded_attacks,
        scored_attacks,
        triples
    from {{ ref('fct_cwl_player_participation') }}
),

issues as (
    select
        coalesce(
            e.id_participation,
            a.id_participation
        ) as id_participation
    from expected e
    full outer join actual a
        on e.id_participation = a.id_participation
    where e.id_participation is null
       or a.id_participation is null
       or a.attacks_used is distinct from e.attacks_used
       or a.attacks_used is distinct from a.recorded_attacks
       or a.attacks_used > a.attacks_available
       or a.attacks_used < 0
       or a.attacks_unused < 0
       or a.attacks_used + a.attacks_unused
            <> a.attacks_available
       or a.scored_attacks > a.recorded_attacks
       or a.triples > a.scored_attacks
)

select * from issues