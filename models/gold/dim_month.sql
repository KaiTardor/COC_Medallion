with cwl_months as (
    select month_start_date
    from {{ ref('cwl_seasons') }}
),

normal_war_end_times as (
    select end_time_utc
    from {{ ref('normal_wars') }}
    where observed_a or observed_b
),

normal_months as (
    select
        trunc(
            date_from_unix_date(
                cast(
                    floor(unix_micros(end_time_utc) / 86400000000L)
                    as integer
                )
            ),
            'month'
        ) as month_start_date
    from normal_war_end_times
),

periods as (
    select month_start_date from cwl_months

    union

    select month_start_date from normal_months
),

months as (
    select
        month_start_date,
        date_format(month_start_date, 'yyyy-MM') as month_label,
        year(month_start_date) as year_number,
        month(month_start_date) as month_number
    from periods
)

select * from months