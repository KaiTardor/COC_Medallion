with groups as (
    select
        id_group,
        payload,
        group_source_hash
    from {{ ref('stg_groups') }}
),

source_clans as (
    select
        g.id_group,
        c.value:tag::string as clan_tag,
        c.value:clanLevel::integer as clan_level_observed,
        c.value:members as members,
        g.group_source_hash
    from groups g,
        lateral variant_explode(g.payload:clans) c
),

keyed_clans as (
    select
        source_clans.*,
        {{ coc_id('clan', ['clan_tag']) }} as id_clan
    from source_clans
),

expected_clans as (
    select
        keyed_clans.*,
        {{ coc_id('group_clan', [
            'id_group', 'id_clan'
        ]) }} as id_group_clan
    from keyed_clans
),

source_members as (
    select
        c.id_group,
        c.id_group_clan,
        m.value:tag::string as player_tag,
        m.value:name::string as player_name_observed,
        coalesce(
            m.value:townHallLevel::integer,
            m.value:townhallLevel::integer
        ) as town_hall_level_observed,
        c.group_source_hash
    from expected_clans c,
        lateral variant_explode(c.members) m
),

keyed_members as (
    select
        source_members.*,
        {{ coc_id('player', ['player_tag']) }} as id_player
    from source_members
),

expected_roster as (
    select
        {{ coc_id('roster_entry', [
            'id_group_clan', 'id_player'
        ]) }} as id_roster_entry,
        id_group,
        id_group_clan,
        id_player,
        player_name_observed,
        town_hall_level_observed,
        group_source_hash
    from keyed_members
),

actual_clans as (
    select
        id_group_clan,
        id_group,
        id_clan,
        clan_level_observed,
        group_source_hash
    from {{ ref('group_clans') }}
),

actual_roster as (
    select
        id_roster_entry,
        id_group,
        id_group_clan,
        id_player,
        player_name_observed,
        town_hall_level_observed,
        group_source_hash
    from {{ ref('cwl_roster') }}
),

clan_issues as (
    select
        coalesce(e.id_group, a.id_group) as id_group,
        coalesce(e.id_group_clan, a.id_group_clan) as id,
        case
            when e.id_group_clan is null
                then 'obsolete_group_clan'
            when a.id_group_clan is null
                then 'missing_group_clan'
            else 'modified_group_clan'
        end as issue
    from expected_clans e
    full outer join actual_clans a
        on e.id_group_clan = a.id_group_clan
    where e.id_group_clan is null
        or a.id_group_clan is null
        or e.id_group is distinct from a.id_group
        or e.id_clan is distinct from a.id_clan
        or e.clan_level_observed
            is distinct from a.clan_level_observed
        or e.group_source_hash
            is distinct from a.group_source_hash
),

roster_issues as (
    select
        coalesce(e.id_group, a.id_group) as id_group,
        coalesce(e.id_roster_entry, a.id_roster_entry) as id,
        case
            when e.id_roster_entry is null
                then 'obsolete_roster_entry'
            when a.id_roster_entry is null
                then 'missing_roster_entry'
            else 'modified_roster_entry'
        end as issue
    from expected_roster e
    full outer join actual_roster a
        on e.id_roster_entry = a.id_roster_entry
    where e.id_roster_entry is null
        or a.id_roster_entry is null
        or e.id_group is distinct from a.id_group
        or e.id_group_clan is distinct from a.id_group_clan
        or e.id_player is distinct from a.id_player
        or e.player_name_observed
            is distinct from a.player_name_observed
        or e.town_hall_level_observed
            is distinct from a.town_hall_level_observed
        or e.group_source_hash
            is distinct from a.group_source_hash
),

issues as (
    select * from clan_issues

    union all

    select * from roster_issues
)

select * from issues