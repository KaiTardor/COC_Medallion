{{ config(severity='warn') }}

with participants as (
    select
        id_participation,
        id_normal_war,
        id_player,
        attacks_received
    from {{ ref('normal_war_participants') }}
),

defenses as (
    select
        id_defender_participation,
        count(*) as recorded_defenses
    from {{ ref('normal_war_attacks') }}
    group by id_defender_participation
),

mismatches as (
    select
        p.id_participation,
        p.id_normal_war,
        p.id_player,
        p.attacks_received as declared_defenses,
        coalesce(d.recorded_defenses, 0) as recorded_defenses
    from participants p
    left join defenses d
        on p.id_participation = d.id_defender_participation
    where p.attacks_received is not null
        and p.attacks_received
            <> coalesce(d.recorded_defenses, 0)
)

select * from mismatches