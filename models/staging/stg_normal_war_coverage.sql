with source as (
    select record
    from {{ source('cwl_bronze', 'normal_war_coverage') }}
),

renamed as (
    select
        record:season::string as season,
        record:clan_tag::string as clan_tag,
        record:fetched_at_utc::string::timestamp as fetched_at_utc,
        record:payload.status::string as status,
        record:payload.error_reason::string as error_reason,
        record:payload.wars::integer as records_captured,
        record:payload.oldest_log_day::date as oldest_log_day,
        record:payload.newest_log_day::date as newest_log_day,
        record:payload.history_reaches_month_start::boolean as history_reaches_month_start
    from source
),

keyed as (
    select
        renamed.*,
        {{ coc_id('clan', ['clan_tag']) }} as id_clan
    from renamed
)

select * from keyed