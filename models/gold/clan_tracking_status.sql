{{ config(enabled=target.database == 'dev_coc', tags=['dev_clan_status']) }}

select
    clan_tag,
    tracking_status
from {{ source('coc_control', 'clan_tracking') }}
where tracking_status = 'ACTIVE'
  and (coalesce(manual_tracking, false) or tracking_until > current_timestamp())
