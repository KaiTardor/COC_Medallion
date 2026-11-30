{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_clan',
    on_schema_change='ignore'
) }}

with clan_lists as (
    select
        season,
        null::timestamp as observed_at_utc,
        cast(payload:clans as array<variant>) as sides
    from {{ ref('stg_groups') }}

    union all

    select
        season,
        try_to_timestamp(
            payload:endTime::string,
            'yyyyMMdd\'T\'HHmmss.SSSX'
        ),
        array(payload:clan, payload:opponent)
    from {{ ref('stg_cwl_wars') }}
    where war_state = 'warEnded'

    union all

    select
        season,
        end_time_utc,
        array(payload:clan, payload:opponent)
    from {{ ref('stg_normal_wars') }}

    union all

    select
        season,
        end_time_utc,
        array(payload:clan, payload:opponent)
    from {{ ref('stg_normal_war_details') }}
),

observations as (
    select
        c.col:tag::string as clan_tag,
        l.season,
        l.observed_at_utc,
        c.col:name::string as clan_name,
        c.col:clanLevel::integer as clan_level,
        c.col:badgeUrls.medium::string as badge_url
    from clan_lists l,
        lateral explode(l.sides) c
    where c.col:tag::string is not null

    union all

    select
        clan_tag,
        season,
        null::timestamp,
        null::string,
        null::integer,
        null::string
    from {{ ref('stg_normal_war_coverage') }}
    where clan_tag is not null
),

clans as (
    select distinct
        {{ coc_id('clan', ['clan_tag']) }} as id_clan,
        clan_tag,
        first_value(clan_name) ignore nulls over (
            partition by clan_tag
            order by season desc nulls last,
                observed_at_utc desc nulls last,
                clan_name
            rows between unbounded preceding and unbounded following
        ) as clan_name,
        first_value(clan_level) ignore nulls over (
            partition by clan_tag
            order by season desc nulls last,
                observed_at_utc desc nulls last,
                clan_level desc nulls last
            rows between unbounded preceding and unbounded following
        ) as clan_level,
        first_value(badge_url) ignore nulls over (
            partition by clan_tag
            order by season desc nulls last,
                observed_at_utc desc nulls last,
                badge_url
            rows between unbounded preceding and unbounded following
        ) as badge_url
    from observations
),

model_rows as (
    {{ coc_changed_rows(
        'clans',
        'id_clan',
        [
            'clan_tag',
            'clan_name',
            'clan_level',
            'badge_url'
        ]
    ) }}
)

select * from model_rows