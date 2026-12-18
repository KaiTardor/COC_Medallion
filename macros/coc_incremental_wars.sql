{% macro coc_wars_to_process(war_key, hash_columns) %}
current_wars as (
    select
        {{ war_key }},
        sha2(
            to_json(
                sort_array(
                    collect_list(
                        sha2(
                            to_json(array(
                                {%- for column in hash_columns %}
                                    {%- if not loop.first %}, {% endif %}
                                    {%- if column == 'payload' %}
                                        to_json({{ column }})
                                    {%- else %}
                                        cast({{ column }} as string)
                                    {%- endif %}
                                {%- endfor %}
                            )),
                            256
                        )
                    )
                )
            ),
            256
        ) as war_source_hash
    from war_inputs
    group by {{ war_key }}
),

{% if is_incremental() %}
previous_wars as (
    select
        {{ war_key }},
        max(war_source_hash) as war_source_hash
    from {{ this }}
    group by {{ war_key }}
),

wars_to_process as (
    select
        c.{{ war_key }},
        c.war_source_hash
    from current_wars c
    left join previous_wars p
        on c.{{ war_key }} = p.{{ war_key }}
    where c.war_source_hash is distinct from p.war_source_hash
),
{% else %}
wars_to_process as (
    select {{ war_key }}, war_source_hash
    from current_wars
),
{% endif %}

selected_wars as (
    select i.*
    from war_inputs i
    inner join wars_to_process w
        on i.{{ war_key }} = w.{{ war_key }}
)
{% endmacro %}


{% macro coc_war_rows(rows_cte, war_key) %}
select
    r.*,
    w.war_source_hash
from {{ rows_cte }} r
inner join wars_to_process w
    on r.{{ war_key }} = w.{{ war_key }}
{% endmacro %}

{% macro coc_remove_quarantined_cwl_wars() %}
{% if is_incremental() %}
delete from {{ this }}
where id_cwl_war in (
    select id_cwl_war
    from {{ ref('stg_cwl_wars_quarantine') }}
)
{% endif %}
{% endmacro %}
