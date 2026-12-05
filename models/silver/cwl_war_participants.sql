{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_participation',
    on_schema_change='ignore',
    file_format='delta',
    pre_hook="{{ coc_remove_quarantined_cwl_wars() }}"
) }}

with war_inputs as (
    select
        id_cwl_war,
        season,
        round_number,
        payload
    from {{ ref('stg_cwl_wars') }} w
    left anti join {{ ref('stg_cwl_wars_quarantine') }} q
        on w.id_cwl_war = q.id_cwl_war
    where w.war_state = 'warEnded'
),

{{ coc_wars_to_process('id_cwl_war', ['payload']) }},

participants as (
    select
        id_participation,
        id_cwl_war,
        id_war_clan,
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
        {{ coc_war_participants('selected_wars', wars_are_finished=true) }}
    ) as extracted_participants
),

model_rows as (
    {{ coc_war_rows('participants', 'id_cwl_war') }}
)

select * from model_rows