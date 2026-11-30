with source as (
    select
        record,
        record_sha256,
        loaded_at
    from {{ source('cwl_bronze', 'groups') }}
),

renamed as (
    select
        record:season::string as season,
        record:group_id::string as group_id,
        record:division_id::string as division_id,
        record:division_name::string as division_name,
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
        {{ coc_id('division', ['division_id']) }} as id_division,
        {{ coc_id('group', ['id_season', 'group_id']) }} as id_group
    from renamed
),

latest_groups as (
    select *
    from keyed
    qualify row_number() over (
        partition by id_group
        order by
            loaded_at desc,
            record_sha256 desc
    ) = 1
),

groups as (
    select
        season,
        group_id,
        division_id,
        division_name,
        source_path,
        payload,
        id_season,
        id_division,
        id_group,
        sha2(
            to_json(array(
                season,
                group_id,
                division_id,
                division_name,
                to_json(payload)
            )),
            256
        ) as group_source_hash
    from latest_groups
)

select * from groups