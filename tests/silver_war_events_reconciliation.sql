with cwl_wars as (
    select
        id_cwl_war,
        payload
    from {{ ref('stg_cwl_wars') }} w
    left anti join {{ ref('stg_cwl_wars_quarantine') }} q
        on w.id_cwl_war = q.id_cwl_war
    where w.war_state = 'warEnded'
),

normal_wars as (
    select
        id_normal_war,
        payload
    from {{ ref('stg_normal_war_details') }}
    where war_state = 'warEnded'
),

wars as (
    select
        'cwl' as war_type,
        id_cwl_war as source_war_id,
        payload
    from cwl_wars

    union all

    select
        'normal',
        id_normal_war,
        payload
    from normal_wars
),

expected_events as (
    select
        w.war_type,
        w.source_war_id,
        m.value:tag::string as attacker_tag,
        a.value:defenderTag::string as defender_tag,
        a.value:order::integer as attack_order,
        a.value:stars::integer as stars,
        a.value:destructionPercentage::double
            as destruction_pct,
        a.value:duration::integer as duration
    from wars w,
        lateral explode(
            array(w.payload:clan, w.payload:opponent)
        ) s,
        lateral variant_explode(s.col:members) m,
        lateral variant_explode(m.value:attacks) a
),

expected_players as (
    select
        expected_events.*,
        {{ coc_id('player', ['attacker_tag']) }}
            as id_attacker,
        {{ coc_id('player', ['defender_tag']) }}
            as id_defender
    from expected_events
),

expected as (
    select
        war_type,
        source_war_id,
        case
            when war_type = 'cwl' then
                {{ coc_id('attack', [
                    'source_war_id', 'attack_order'
                ]) }}
            else
                {{ coc_id('normal_attack', [
                    'source_war_id', 'attack_order'
                ]) }}
        end as id_attack,
        case
            when war_type = 'cwl' then
                {{ coc_id('participation', [
                    'source_war_id', 'id_attacker'
                ]) }}
            else
                {{ coc_id('normal_participation', [
                    'source_war_id', 'id_attacker'
                ]) }}
        end as id_attacker_participation,
        case
            when war_type = 'cwl' then
                {{ coc_id('participation', [
                    'source_war_id', 'id_defender'
                ]) }}
            else
                {{ coc_id('normal_participation', [
                    'source_war_id', 'id_defender'
                ]) }}
        end as id_defender_participation,
        attack_order,
        stars,
        destruction_pct,
        duration
    from expected_players
),

actual as (
    select
        'cwl' as war_type,
        id_cwl_war as source_war_id,
        id_attack,
        id_attacker_participation,
        id_defender_participation,
        attack_order,
        stars,
        destruction_pct,
        duration
    from {{ ref('attacks_defenses') }}

    union all

    select
        'normal',
        id_normal_war,
        id_attack,
        id_attacker_participation,
        id_defender_participation,
        attack_order,
        stars,
        destruction_pct,
        duration
    from {{ ref('normal_war_attacks') }}
),

issues as (
    select
        coalesce(e.war_type, a.war_type) as war_type,
        coalesce(e.source_war_id, a.source_war_id)
            as source_war_id,
        coalesce(e.id_attack, a.id_attack) as id_attack,
        case
            when e.id_attack is null then 'obsolete_attack'
            when a.id_attack is null then 'missing_attack'
            else 'modified_attack'
        end as issue
    from expected e
    full outer join actual a
        on e.war_type = a.war_type
        and e.id_attack = a.id_attack
    where e.id_attack is null
        or a.id_attack is null
        or e.source_war_id is distinct from a.source_war_id
        or e.id_attacker_participation
            is distinct from a.id_attacker_participation
        or e.id_defender_participation
            is distinct from a.id_defender_participation
        or e.attack_order is distinct from a.attack_order
        or e.stars is distinct from a.stars
        or e.destruction_pct is distinct from a.destruction_pct
        or e.duration is distinct from a.duration
)

select * from issues