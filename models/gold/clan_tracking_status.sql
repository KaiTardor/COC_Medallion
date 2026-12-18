-- Public tracking status (sanitized). No internal scheduling fields.

select
    clan_tag,
    tracking_status
from {{ source('coc_control', 'clan_tracking') }}
where tracking_status = 'ACTIVE'
