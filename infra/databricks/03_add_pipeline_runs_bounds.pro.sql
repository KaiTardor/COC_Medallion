-- Extensión de control.pipeline_runs para los límites de ejecución.
--
-- run_attempts: número de reanudaciones de un ciclo fallido
--               (máximo MAX_RUN_ATTEMPTS = 3 en el código).
-- deadline_at:  fecha límite de la ejecución (NULL = sin límite).
--
-- Databricks no admite ADD COLUMN IF NOT EXISTS en tablas Delta.
-- PRECONDICIÓN: ejecuta primero
--
--   DESCRIBE TABLE pro_coc.control.pipeline_runs;
--
-- y aplica el ALTER solo si run_attempts / deadline_at no aparecen.
-- (En DEV ya está aplicada; no vuelvas a ejecutarla.)

ALTER TABLE pro_coc.control.pipeline_runs
ADD COLUMNS (
    run_attempts int,
    deadline_at timestamp
);
