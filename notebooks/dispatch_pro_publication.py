# Databricks notebook source
"""Queue publication for the exact snapshot exported by this job run."""

import http.client
import json
import re
import time


DISPATCH_PATH = "/repos/KaiTardor/COC_App/actions/workflows/web-publication-pro.yml/dispatches"
RUN_URL = "https://github.com/KaiTardor/COC_App/actions/runs/"
MAX_ATTEMPTS = 3


def dispatch(snapshot_id, token):
    payload = json.dumps({
        "ref": "main",
        "inputs": {"environment": "pro", "operation": "publish", "source": snapshot_id},
    })
    headers = {
        "Authorization": f"Bearer {token}",
        "Accept": "application/vnd.github+json",
        "Content-Type": "application/json",
        "X-GitHub-Api-Version": "2026-03-10",
        "User-Agent": "ClanReport-PRO-export",
    }
    for attempt in range(1, MAX_ATTEMPTS + 1):
        wait = 2 ** attempt
        connection = http.client.HTTPSConnection("api.github.com", timeout=10)
        try:
            connection.request("POST", DISPATCH_PATH, payload, headers)
            response = connection.getresponse()
        except (OSError, http.client.HTTPException) as error:
            reason = type(error).__name__
        else:
            status = response.status
            if status in (200, 204):
                try:
                    run_id = json.loads(response.read(8192)).get("workflow_run_id")
                except (ValueError, AttributeError, OSError, http.client.HTTPException):
                    run_id = None  # The accepted request must not be sent again.
                return RUN_URL + str(run_id) if type(run_id) is int and run_id > 0 else None
            reason = f"HTTP {status}"
            retry_after = response.getheader("Retry-After")
            rate_limited = status == 403 and retry_after is not None
            if not (rate_limited or status in (408, 429) or 500 <= status < 600):
                raise RuntimeError(f"GitHub dispatch rejected {snapshot_id}: {reason}")
            if retry_after:
                # GitHub rate-limit responses use seconds. Don't sleep beyond
                # the task's retry budget or retry earlier than GitHub permits.
                if not retry_after.isascii() or not retry_after.isdecimal() or len(retry_after) > 2:
                    raise RuntimeError(f"GitHub dispatch deferred for {snapshot_id}: {reason}") from None
                wait = max(wait, int(retry_after))
                if wait > 20:
                    raise RuntimeError(f"GitHub dispatch deferred for {snapshot_id}: {reason}") from None
        finally:
            connection.close()

        if attempt < MAX_ATTEMPTS:
            print(f"Dispatch attempt {attempt} for {snapshot_id}: {reason}; retrying in {wait}s.")
            time.sleep(wait)
    raise RuntimeError(f"GitHub dispatch could not be confirmed for {snapshot_id}: {reason}. Check Actions before retrying.")


def main(dbutils):
    dbutils.widgets.text("snapshot_id", "")
    snapshot_id = dbutils.widgets.get("snapshot_id")
    if not re.fullmatch(r"\d{8}T\d{6}Z-[a-f0-9]{8}", snapshot_id):
        raise ValueError("Expected the exact PRO snapshot_id task value from export_gold")
    token = dbutils.secrets.get(scope="clanreport-pro-publication", key="github-actions-token")
    if not token:
        raise ValueError("The GitHub dispatch secret is empty")
    url = dispatch(snapshot_id, token)
    print(f"GitHub accepted PRO dispatch for {snapshot_id}. Publication is tracked separately.")
    if url:
        print(url)


if __name__ == "__main__":
    main(dbutils)
