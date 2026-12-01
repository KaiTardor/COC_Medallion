with players as (
    select
        id_player,
        player_tag,
        player_name,
        town_hall_level
    from {{ ref('players') }}
)

select * from players