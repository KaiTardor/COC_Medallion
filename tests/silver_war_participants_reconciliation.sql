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

expected_members as (
    select
        w.war_type,
        w.source_war_id,
        s.col:tag::string as clan_tag,
        m.value:tag::string as player_tag,
        m.value:name::string as player_name,
        coalesce(
            m.value:townhallLevel::integer,
            m.value:townHallLevel::integer
        ) as town_hall_level,
        m.value:mapPosition::integer as map_position,
        coalesce(
            array_size(
                cast(m.value:attacks as array<variant>)
            ),
            0
        ) as attacks_used,
        m.value:opponentAttacks::integer as attacks_received
    from wars w,
        lateral explode(
            array(w.payload:clan, w.payload:opponent)
        ) s,
        lateral variant_explode(s.col:members) m
),

expected_keys as (
    select
        expected_members.*,
        {{ coc_id('player', ['player_tag']) }} as id_player,
        {{ coc_id('clan', ['clan_tag']) }} as id_clan
    from expected_members
),

expected as (
    select
        war_type,
        source_war_id,
        case
            when war_type = 'cwl' then
                {{ coc_id('participation', [
                    'source_war_id', 'id_player'
                ]) }}
            else
                {{ coc_id('normal_participation', [
                    'source_war_id', 'id_player'
                ]) }}
        end as id_participation,
        id_player,
        id_clan,
        player_name,
        town_hall_level,
        map_position,
        attacks_used,
        attacks_received
    from expected_keys
),

war_clans as (
    select
        id_war_clan,
        id_group_clan
    from {{ ref('cwl_war_clans') }}
),

group_clans as (
    select
        id_group_clan,
        id_clan
    from {{ ref('group_clans') }}
),

actual as (
    select
        'cwl' as war_type,
        p.id_cwl_war as source_war_id,
        p.id_participation,
        p.id_player,
        c.id_clan,
        p.player_name_observed as player_name,
        p.town_hall_level,
        p.map_position,
        p.attacks_used,
        p.attacks_received
    from {{ ref('cwl_war_participants') }} p
    left join war_clans w
        on p.id_war_clan = w.id_war_clan
    left join group_clans c
        on w.id_group_clan = c.id_group_clan

    union all

    select
        'normal',
        id_normal_war,
        id_participation,
        id_player,
        id_clan,
        player_name_observed,
        town_hall_level,
        map_position,
        attacks_used,
        attacks_received
    from {{ ref('normal_war_participants') }}
),

issues as (
    select
        coalesce(e.war_type, a.war_type) as war_type,
        coalesce(e.source_war_id, a.source_war_id)
            as source_war_id,
        coalesce(e.id_participation, a.id_participation)
            as id_participation,
        case
            when e.id_participation is null
                then 'obsolete_participation'
            when a.id_participation is null
                then 'missing_participation'
            else 'modified_participation'
        end as issue
    from expected e
    full outer join actual a
        on e.war_type = a.war_type
        and e.id_participation = a.id_participation
    where e.id_participation is null
        or a.id_participation is null
        or e.source_war_id is distinct from a.source_war_id
        or e.id_player is distinct from a.id_player
        or e.id_clan is distinct from a.id_clan
        or e.player_name is distinct from a.player_name
        or e.town_hall_level is distinct from a.town_hall_level
        or e.map_position is distinct from a.map_position
        or e.attacks_used is distinct from a.attacks_used
        or e.attacks_received is distinct from a.attacks_received
)

select * from issues