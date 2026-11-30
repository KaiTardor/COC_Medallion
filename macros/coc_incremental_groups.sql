{% macro coc_groups_to_process(groups_relation) %}

with current_groups as (
    select
        season,
        id_group,
        group_source_hash,
        payload
    from {{ groups_relation }}
),

{% if is_incremental() %}

previous_groups as (
    select
        id_group,
        max(group_source_hash) as group_source_hash
    from {{ this }}
    group by id_group
),

{% endif %}

selected_groups as (
    select c.*
    from current_groups c

    {% if is_incremental() %}

    left join previous_groups p
        on c.id_group = p.id_group
    where c.group_source_hash
        is distinct from p.group_source_hash

    {% endif %}
)

select * from selected_groups

{% endmacro %}