-- ID numérico de la entidad a partir de los 64 bits inferiores de MD5.

{% macro coc_id(entity, columns) -%}
    case
        when {{ columns | join(' is null or ') }} is null then null
        else cast(
            conv(
                right(
                    md5(
                        to_json(array(
                            '{{ entity }}'
                            {%- for column in columns %},
                            cast({{ column }} as string)
                            {%- endfor %}
                        ))
                    ),
                    16
                ),
                16,
                10
            ) as decimal(20, 0)
        )
    end
{%- endmacro %}