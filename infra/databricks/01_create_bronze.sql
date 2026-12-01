-- Tablas RAW de CWL

CREATE TABLE IF NOT EXISTS dev_coc.bronze.cwl_groups_raw (
    record VARIANT NOT NULL,
    season STRING NOT NULL,
    batch STRING NOT NULL,
    file_key STRING NOT NULL,
    file_sha256 STRING NOT NULL,
    record_sha256 STRING NOT NULL,
    loaded_at TIMESTAMP NOT NULL
)
USING DELTA
COMMENT 'Observaciones originales de grupos CWL';


CREATE TABLE IF NOT EXISTS dev_coc.bronze.cwl_wars_raw (
    record VARIANT NOT NULL,
    season STRING NOT NULL,
    batch STRING NOT NULL,
    file_key STRING NOT NULL,
    file_sha256 STRING NOT NULL,
    record_sha256 STRING NOT NULL,
    loaded_at TIMESTAMP NOT NULL
)
USING DELTA
COMMENT 'Observaciones originales de guerras CWL';


-- Tablas RAW de guerras normales

CREATE TABLE IF NOT EXISTS dev_coc.bronze.normal_wars_raw (
    record VARIANT NOT NULL,
    season STRING NOT NULL,
    batch STRING NOT NULL,
    file_key STRING NOT NULL,
    file_sha256 STRING NOT NULL,
    record_sha256 STRING NOT NULL,
    loaded_at TIMESTAMP NOT NULL
)
USING DELTA
COMMENT 'Observaciones originales de guerras normales';


CREATE TABLE IF NOT EXISTS dev_coc.bronze.normal_war_coverage_raw (
    record VARIANT NOT NULL,
    season STRING NOT NULL,
    batch STRING NOT NULL,
    file_key STRING NOT NULL,
    file_sha256 STRING NOT NULL,
    record_sha256 STRING NOT NULL,
    loaded_at TIMESTAMP NOT NULL
)
USING DELTA
COMMENT 'Cobertura de extracción de guerras normales';


-- Control de cargas

CREATE TABLE IF NOT EXISTS dev_coc.bronze.coc_load_files (
    file_key STRING NOT NULL,
    season STRING NOT NULL,
    batch STRING NOT NULL,
    kind STRING NOT NULL,
    file_name STRING NOT NULL,
    sha256 STRING NOT NULL,
    rows_expected BIGINT NOT NULL,
    rows_loaded BIGINT,
    status STRING NOT NULL,
    error_message STRING,
    started_at TIMESTAMP NOT NULL,
    loaded_at TIMESTAMP
)
USING DELTA
COMMENT 'Registro y control de cargas de ficheros NDJSON';
