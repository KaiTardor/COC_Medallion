with source as (
    select
        record,
        record_sha256,
        loaded_at
    from {{ source('cwl_bronze', 'normal_wars') }}
),

renamed as (
    select
        record:season::string as season,
        record:war_id::string as war_id,
        record:clan_tag::string as clan_tag,
        record:opponent_tag::string as opponent_tag,
        record:end_time_utc::string::timestamp as end_time_utc,
        record:fetched_at_utc::string::timestamp as fetched_at_utc,
        record:payload.result::string as result,
        record:payload.teamSize::integer as team_size,
        record:payload.attacksPerMember::integer as attacks_per_member,
        record:payload.clan.attacks::integer as attacks_used,
        record:payload.clan.stars::integer as stars,
        record:payload.clan.destructionPercentage::double as destruction_pct,
        record:source_path::string as source_path,
        record:payload as payload,
        record_sha256,
        loaded_at
    from source
),

keyed as (
    select
        renamed.*,
        {{ coc_id('clan', ['clan_tag']) }} as id_clan,
        {{ coc_id('clan', ['opponent_tag']) }} as id_opponent_clan,
        cast(unix_micros(end_time_utc) as string) as end_time_key,
        least(clan_tag, opponent_tag) as clan_a_tag,
        greatest(clan_tag, opponent_tag) as clan_b_tag,
        {{ coc_id('normal_war', [
            'end_time_key',
            'clan_a_tag',
            'clan_b_tag'
        ]) }} as id_normal_war
    from renamed
),

latest_perspectives as (
    select *
    from keyed
    qualify row_number() over (
        partition by id_normal_war, id_clan
        order by
            fetched_at_utc desc nulls last,
            loaded_at desc,
            record_sha256 desc
    ) = 1
),

wars as (
    select
        season,
        war_id,
        clan_tag,
        opponent_tag,
        end_time_utc,
        fetched_at_utc,
        result,
        team_size,
        attacks_per_member,
        attacks_used,
        stars,
        destruction_pct,
        source_path,
        payload,
        id_clan,
        id_opponent_clan,
        end_time_key,
        clan_a_tag,
        clan_b_tag,
        id_normal_war
    from latest_perspectives
)

select * from wars