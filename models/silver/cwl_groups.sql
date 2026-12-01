{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_group',
    on_schema_change='ignore'
) }}

with groups as (
    select
        id_group,
        id_season,
        id_division,
        group_id as group_id_source
    from {{ ref('stg_groups') }}
),

model_rows as (
    {{ coc_changed_rows(
        'groups',
        'id_group',
        [
            'id_season',
            'id_division',
            'group_id_source'
        ]
    ) }}
)

select * from model_rows