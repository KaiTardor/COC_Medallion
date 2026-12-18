-- Public recovery status for ClanReport. Only sanitized fields.
-- No run_id, attempts, claim ownership, or error messages.

select
    clan_tag,
    recovery_status,
    months_from,
    months_to,
    last_recovered_month,
    updated_at
from {{ source('coc_control', 'clan_war_recovery_requests') }}
