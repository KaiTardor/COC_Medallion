# Databricks notebook source
# /// script
# [tool.databricks.environment]
# environment_version = "6"
# ///
# MAGIC %md
# MAGIC ## Conf y parametros

# COMMAND ----------

import hashlib
import json
import re
from pathlib import Path

from pyspark.sql import functions as F
from delta.tables import DeltaTable

dbutils.widgets.text("catalog", "dev_coc")
dbutils.widgets.text("raw_catalog", "")
dbutils.widgets.text("season", "2026-10")
dbutils.widgets.text("batch", "lote_001")

catalog = dbutils.widgets.get("catalog")

raw_catalog = (
    dbutils.widgets.get("raw_catalog").strip()
    or catalog
)

season = dbutils.widgets.get("season")
batch = dbutils.widgets.get("batch")

FILES = {
    "cwl": {
        "groups.ndjson": "cwl_groups_raw",
        "wars.ndjson": "cwl_wars_raw",
    },
    "normales": {
        "guerras_normales.ndjson": "normal_wars_raw",
        "normal_war_coverage.ndjson": "normal_war_coverage_raw",
    },
    "normal_details": {
        "normal_war_details.ndjson": "normal_war_details_raw",
    },
}

if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", catalog):
    raise ValueError("Catálogo no válido")

if not re.fullmatch(r"[0-9]{4}-(0[1-9]|1[0-2])", season):
    raise ValueError("Temporada no válida")

if not re.fullmatch(r"lote_[0-9]+", batch):
    raise ValueError("Lote no válido")

if not re.fullmatch(
    r"[A-Za-z_][A-Za-z0-9_]*",
    raw_catalog,
):
    raise ValueError("Catálogo RAW no válido")

root = Path(
    f"/Volumes/{raw_catalog}/landing/raw_files/{season}/{batch}"
)

ledger = f"{catalog}.bronze.coc_load_files"

print("Lote:", root)
print("Control de cargas:", ledger)

# COMMAND ----------

# MAGIC %md
# MAGIC ## Validacion del manifiesto y ficheros

# COMMAND ----------

def file_sha256(path):
    with path.open("rb") as stream:
        digest = hashlib.sha256()

        while chunk := stream.read(1024 * 1024):
            digest.update(chunk)

    return digest.hexdigest()


manifest = json.loads(
    (root / "manifest_ingesta.json").read_text(
        encoding="utf-8"
    )
)

kind = manifest["kind"]

if manifest["season"] != season:
    raise ValueError("Temporada incorrecta")

if manifest["batch"] != batch:
    raise ValueError("Lote incorrecto")

if kind not in FILES:
    raise ValueError("Tipo de lote desconocido")

if set(manifest["files"]) != set(FILES[kind]):
    raise ValueError("Ficheros inesperados en el manifiesto")

for name, metadata in manifest["files"].items():
    actual_hash = file_sha256(root / name)

    if actual_hash != metadata["sha256"]:
        raise ValueError(f"SHA-256 incorrecto: {name}")

    print(f"Integridad correcta: {name}")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Gestion de registros de cargas

# COMMAND ----------

spark.sql(f"""
    CREATE TABLE IF NOT EXISTS
        {catalog}.bronze.normal_war_details_raw (
            record VARIANT NOT NULL,
            season STRING NOT NULL,
            batch STRING NOT NULL,
            file_key STRING NOT NULL,
            file_sha256 STRING NOT NULL,
            record_sha256 STRING NOT NULL,
            loaded_at TIMESTAMP NOT NULL
        )
    USING DELTA
    COMMENT 'Observaciones detalladas de guerras normales finalizadas'
""")

# COMMAND ----------

def update_ledger(
    name,
    metadata,
    status,
    rows_loaded=None,
    error_message=None,
):
    file_key = f"{season}/{batch}/{name}"

    source = spark.createDataFrame(
        [(
            file_key,
            season,
            batch,
            kind,
            name,
            metadata["sha256"],
            metadata["rows"],
            rows_loaded,
            status,
            error_message,
        )],
        schema="""
            file_key STRING,
            season STRING,
            batch STRING,
            kind STRING,
            file_name STRING,
            sha256 STRING,
            rows_expected LONG,
            rows_loaded LONG,
            status STRING,
            error_message STRING
        """,
    ).withColumn(
        "started_at",
        F.current_timestamp()
    ).withColumn(
        "loaded_at",
        F.when(
            F.col("status") == "LOADED",
            F.current_timestamp()
        ).otherwise(F.lit(None).cast("timestamp"))
    )

    target = DeltaTable.forName(spark, ledger)

    target.alias("t").merge(
    source.alias("s"),
    "t.file_key = s.file_key"
).whenMatchedUpdate(
    set={
        "rows_loaded": "s.rows_loaded",
        "status": "s.status",
        "error_message": "s.error_message",
        "started_at": """
            CASE
                WHEN s.status = 'LOADING' THEN s.started_at
                ELSE t.started_at
            END
        """,
        "loaded_at": "s.loaded_at",
    }
).whenNotMatchedInsertAll(
).execute()

# COMMAND ----------

# MAGIC %md
# MAGIC ## Procesamiento del fichero

# COMMAND ----------

def load_file(name, table, metadata):
    file_key = f"{season}/{batch}/{name}"
    target = f"{catalog}.bronze.{table}"
    expected_hash = metadata["sha256"]
    expected_rows = metadata["rows"]

    previous = (
        spark.table(ledger)
        .filter(F.col("file_key") == file_key)
        .collect()
    )

    if len(previous) > 1:
        raise ValueError(f"Control de cargas duplicado: {file_key}")

    if previous:
        row = previous[0]

        if (
            row.sha256 != expected_hash
            or row.rows_expected != expected_rows
        ):
            raise ValueError(f"Conflicto de fichero: {file_key}")

        if row.status == "LOADED":
            actual_rows = (
                spark.table(target)
                .filter(
                    (F.col("file_key") == file_key)
                    & (F.col("file_sha256") == expected_hash)
                )
                .count()
            )

            if actual_rows != expected_rows:
                raise ValueError(
                    f"Carga registrada pero inconsistente: {file_key}"
                )

            print(f"Ya cargado: {file_key}")
            return

    update_ledger(name, metadata, "LOADING")

    try:
        raw = (
            spark.read.text(str(root / name))
            .filter(F.col("value").rlike(r"\S"))
        )

        bronze = raw.select(
            F.expr("parse_json(value)").alias("record"),
            F.lit(season).alias("season"),
            F.lit(batch).alias("batch"),
            F.lit(file_key).alias("file_key"),
            F.lit(expected_hash).alias("file_sha256"),
            F.sha2(F.col("value"), 256).alias("record_sha256"),
            F.current_timestamp().alias("loaded_at"),
        )

        validation = bronze.agg(
            F.count("*").alias("rows"),
            F.sum(
                F.when(
                    ~F.expr("record:season::STRING").eqNullSafe(
                        F.lit(season)
                    ),
                    1
                ).otherwise(0)
            ).alias("invalid_seasons")
        ).first()

        if validation.rows != expected_rows:
            raise ValueError(
                f"Filas esperadas: {expected_rows}; "
                f"obtenidas: {validation.rows}"
            )

        if validation.invalid_seasons:
            raise ValueError("Temporadas inconsistentes")

        if expected_rows:
            (
                bronze.write
                .format("delta")
                .mode("overwrite")
                .option("replaceWhere", f"file_key = '{file_key}'")
                .saveAsTable(target)
            )
        else:
            DeltaTable.forName(spark, target).delete(
                F.col("file_key") == file_key
            )

        loaded_rows = (
            spark.table(target)
            .filter(F.col("file_key") == file_key)
            .count()
        )

        if loaded_rows != expected_rows:
            raise ValueError("Recuento posterior incorrecto")

        update_ledger(
            name,
            metadata,
            "LOADED",
            rows_loaded=loaded_rows,
        )

        print(f"Cargado: {file_key} ({loaded_rows} filas)")

    except Exception as error:
        update_ledger(
            name,
            metadata,
            "FAILED",
            error_message=str(error)[:2000],
        )

        raise

# COMMAND ----------

# MAGIC %md
# MAGIC ## Ejecutar lote

# COMMAND ----------

for name, table in FILES[kind].items():
    load_file(
        name,
        table,
        manifest["files"][name],
    )

print(f"Lote procesado: {season}/{batch}")