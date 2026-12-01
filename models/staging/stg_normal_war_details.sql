with source as (
    select
        record,
        record_sha256,
        loaded_at
    from {{ source('cwl_bronze', 'normal_war_details') }}
),

renamed as (
    select
        record:season::string as season,
        record:war_id::string as war_id,
        record:clan_tag::string as clan_tag,
        record:opponent_tag::string as opponent_tag,
        record:queried_clan_tag::string as queried_clan_tag,
        record:end_time_utc::string::timestamp as end_time_utc,
        record:fetched_at_utc::string::timestamp as fetched_at_utc,
        record:war_state::string as war_state,
        record:payload.teamSize::integer as team_size,
        record:payload.attacksPerMember::integer as attacks_per_member,
        record:source_path::string as source_path,
        record:payload as payload,
        record_sha256 as war_source_hash,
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

latest_captures as (
    select *
    from keyed
    qualify row_number() over (
        partition by id_normal_war
        order by
            fetched_at_utc desc,
            loaded_at desc,
            war_source_hash
    ) = 1
)

select * from latest_captures