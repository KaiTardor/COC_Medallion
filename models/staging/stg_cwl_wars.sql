with source as (
    select
        record,
        record_sha256,
        loaded_at
    from {{ source('cwl_bronze', 'wars') }}
),

renamed as (
    select
        record:season::string as season,
        record:group_id::string as group_id,
        record:war_tag::string as war_tag,
        record:round_number::integer as round_number,
        record:payload.teamSize::integer as team_size,
        record:payload.state::string as war_state,
        record:payload.clan.tag::string as clan_tag,
        record:payload.opponent.tag::string as opponent_tag,
        record:source_path::string as source_path,
        record:payload as payload,
        record_sha256,
        loaded_at
    from source
),

keyed as (
    select
        renamed.*,
        {{ coc_id('season', ['season']) }} as id_season,
        {{ coc_id('group', ['id_season', 'group_id']) }} as id_group,
        {{ coc_id('cwl_war', ['war_tag']) }} as id_cwl_war
    from renamed
),

latest_wars as (
    select *
    from keyed
    qualify row_number() over (
        partition by id_cwl_war
        order by
            case war_state
                when 'warEnded' then 3
                when 'inWar' then 2
                when 'preparation' then 1
                else 0
            end desc,
            loaded_at desc,
            record_sha256 desc
    ) = 1
),

wars as (
    select
        season,
        group_id,
        war_tag,
        round_number,
        team_size,
        war_state,
        clan_tag,
        opponent_tag,
        source_path,
        payload,
        id_season,
        id_group,
        id_cwl_war
    from latest_wars
)

select * from wars