import re
import unittest
from pathlib import Path


INFRA = Path(__file__).resolve().parents[1] / "infra" / "databricks"

# Esquema esperado de clan_war_recovery_requests, en el orden real DEV/PRO.
# kind se añade con ALTER TABLE (al final) y distingue warlog/cwl.
# last_attempt_at y next_attempt_at son TIMESTAMP anulables: el registro
# inserta null AS last_attempt_at / null AS next_attempt_at y la
# reclamación/reapertura escriben o anulan next_attempt_at.
EXPECTED_COLUMNS = [
    "request_id string not null",
    "clan_tag string not null",
    "request_status string not null",
    "recovery_status string not null",
    "priority int not null",
    "not_before_at timestamp",
    "activation_started_at timestamp",
    "months_from string not null",
    "months_to string",
    "max_requests int not null",
    "max_429_retries int not null",
    "warlog_from timestamp",
    "attempt_count int not null",
    "last_attempt_at timestamp",
    "next_attempt_at timestamp",
    "last_error_code string",
    "last_error_message string",
    "run_id string",
    "claim_expires_at timestamp",
    "last_recovered_month string",
    "created_at timestamp not null",
    "updated_at timestamp not null",
    "kind string",
]


def columns(path):
    text = path.read_text()
    match = re.search(r"CREATE TABLE IF NOT EXISTS \w+\.control\.clan_war_recovery_requests \((.*?)\)\s*using delta", text, re.S)
    if not match:
        raise AssertionError(f"CREATE TABLE no encontrado en {path}")
    return [line.strip().rstrip(",") for line in match.group(1).splitlines() if line.strip()]


class RecoveryRequestSchemaTest(unittest.TestCase):
    def test_dev_and_pro_schemas_match_expected_columns(self):
        for suffix in ("dev", "pro"):
            with self.subTest(environment=suffix):
                path = INFRA / f"04_create_clan_war_recovery_requests.{suffix}.sql"
                self.assertEqual(columns(path), EXPECTED_COLUMNS)

    def test_dev_and_pro_files_differ_only_in_catalog(self):
        dev = (INFRA / "04_create_clan_war_recovery_requests.dev.sql").read_text()
        pro = (INFRA / "04_create_clan_war_recovery_requests.pro.sql").read_text()
        self.assertEqual(dev.replace("dev_coc", "<catalog>"), pro.replace("pro_coc", "<catalog>"))

    def test_retry_timestamps_are_nullable_and_present(self):
        for suffix in ("dev", "pro"):
            with self.subTest(environment=suffix):
                cols = columns(INFRA / f"04_create_clan_war_recovery_requests.{suffix}.sql")
                self.assertIn("last_attempt_at timestamp", cols)
                self.assertIn("next_attempt_at timestamp", cols)
                self.assertNotIn("last_attempt_at timestamp not null", cols)
                self.assertNotIn("next_attempt_at timestamp not null", cols)


if __name__ == "__main__":
    unittest.main()
