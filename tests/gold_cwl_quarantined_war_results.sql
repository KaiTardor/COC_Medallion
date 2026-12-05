with quarantined_results as (
    select
        q.id_cwl_war,
        r.id_war_result,
        r.attacks_used,
        r.attacks_available
    from {{ ref('stg_cwl_wars_quarantine') }} q
    left join {{ ref('fct_war_results') }} r
        on q.id_cwl_war = r.id_cwl_war
        and r.war_type = 'cwl'
),

issues as (
    select id_cwl_war
    from quarantined_results
    group by id_cwl_war
    having count(id_war_result) <> 2
        or count(attacks_used) <> 0
        or count(attacks_available) <> 0
)

select * from issues
