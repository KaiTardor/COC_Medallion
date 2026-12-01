{% macro generate_schema_name(custom_schema_name, node) -%}

    {%- set default_schema = target.schema -%}

    {%- if default_schema.startswith('dbt_cloud_pr_')
        or target.name == 'ci'
        or default_schema == 'ci' -%}

        {{ default_schema }}

    {%- elif custom_schema_name is none -%}

        {{ default_schema }}

    {%- else -%}

        {{ custom_schema_name | trim }}

    {%- endif -%}

{%- endmacro %}