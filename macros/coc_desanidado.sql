{% macro coc_group_clans(groups_relation) %}
select
    gc.season,
    gc.id_group,
    gc.clan_tag,
    gc.clan_name,
    gc.clan_level,
    gc.roster_payload,
    gc.id_clan,
    {{ coc_id('group_clan', ['gc.id_group', 'gc.id_clan']) }} as id_group_clan
from (
    select
        g.season,
        g.id_group,
        c.value:tag::string as clan_tag,
        c.value:name::string as clan_name,
        c.value:clanLevel::integer as clan_level,
        c.value:members as roster_payload,
        {{ coc_id('clan', ['c.value:tag::string']) }} as id_clan
    from {{ groups_relation }} g,
        lateral variant_explode(g.payload:clans) c
) as gc
{% endmacro %}


{% macro coc_roster(groups_relation) %}
select
    gc.season,
    gc.id_group,
    gc.id_group_clan,
    m.value:tag::string as player_tag,
    m.value:name::string as player_name,
    coalesce(
        m.value:townHallLevel::integer,
        m.value:townhallLevel::integer
    ) as town_hall_level,
    {{ coc_id('player', ['m.value:tag::string']) }} as id_player
from ({{ coc_group_clans(groups_relation) }}) as gc,
    lateral variant_explode(gc.roster_payload) m
{% endmacro %}


{% macro coc_war_participants(
    wars_relation,
    wars_are_finished=false,
    war_key='id_cwl_war'
) %}

with finished_wars as (
    select
        season,
        {{ war_key }},
        {% if war_key == 'id_cwl_war' %}
            round_number,
        {% endif %}
        payload
    from {{ wars_relation }}
    {% if not wars_are_finished %}
        where war_state = 'warEnded'
    {% endif %}
),

members as (
    select
        w.season,
        w.{{ war_key }},
        {% if war_key == 'id_cwl_war' %}
            w.round_number,
        {% endif %}
        s.col:tag::string as clan_tag,
        m.value:tag::string as player_tag,
        m.value:name::string as player_name,
        coalesce(
            m.value:townhallLevel::integer,
            m.value:townHallLevel::integer
        ) as town_hall_level,
        m.value:mapPosition::integer as map_position,
        m.value:attacks as attacks_payload,
        m.value:opponentAttacks::integer as attacks_received,
        {{ coc_id('clan', ['s.col:tag::string']) }} as id_clan,
        {{ coc_id('player', ['m.value:tag::string']) }} as id_player
    from finished_wars w,
        lateral explode(
            array(w.payload:clan, w.payload:opponent)
        ) s,
        lateral variant_explode(s.col:members) m
),

keyed_war_members as (
    select
        m.*,
        {% if war_key == 'id_cwl_war' %}
            {{ coc_id('participation', ['m.id_cwl_war', 'm.id_player']) }} as id_participation,
            {{ coc_id('clan_war', ['m.id_cwl_war', 'm.id_clan']) }} as id_war_clan
        {% else %}
            {{ coc_id('normal_participation', ['m.id_normal_war', 'm.id_player']) }} as id_participation
        {% endif %}
    from members m
)

select * from keyed_war_members

{% endmacro %}