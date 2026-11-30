with source as (
    select
        record,
        record_sha256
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
        record_sha256 as group_source_hash
    from source
),

keyed as (
    select
        renamed.*,
        {{ coc_id('season', ['season']) }} as id_season,
        {{ coc_id('division', ['division_id']) }} as id_division,
        {{ coc_id('group', ['id_season', 'group_id']) }} as id_group
    from renamed
)

select * from keyed