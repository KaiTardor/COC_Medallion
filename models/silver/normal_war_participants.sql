{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_participation',
    on_schema_change='ignore',
    file_format='delta'
) }}

with war_inputs as (
    select
        id_normal_war,
        season,
        payload
    from {{ ref('stg_normal_war_details') }}
    where war_state = 'warEnded'
),

{{ coc_wars_to_process('id_normal_war', ['payload']) }},

participants as (
    select
        id_participation,
        id_normal_war,
        id_clan,
        id_player,
        town_hall_level,
        map_position,
        coalesce(
            array_size(cast(attacks_payload as array<variant>)),
            0
        ) as attacks_used,
        attacks_received,
        player_name as player_name_observed
    from (
        {{ coc_war_participants(
            'selected_wars',
            wars_are_finished=true,
            war_key='id_normal_war'
        ) }}
    ) as extracted_participants
),

model_rows as (
    {{ coc_war_rows('participants', 'id_normal_war') }}
)

select * from model_rows