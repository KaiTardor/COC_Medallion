{% macro coc_changed_rows(rows_cte, unique_key, compare_columns) %}

select s.*
from {{ rows_cte }} s

{% if is_incremental() %}

left join {{ this }} t
    on s.{{ unique_key }} = t.{{ unique_key }}

where t.{{ unique_key }} is null

    {% for column in compare_columns %}
    or s.{{ column }} is distinct from t.{{ column }}
    {% endfor %}

{% endif %}

{% endmacro %}