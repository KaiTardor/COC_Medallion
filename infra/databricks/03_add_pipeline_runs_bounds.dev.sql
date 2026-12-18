-- Extensión del control.pipeline_runs para los límites de ejecución.
-- run_attempts: máximo de reanudaciones (MAX_RUN_ATTEMPTS = 3).
-- deadline_at: fecha límite de la ejecución (NULL = sin límite).

ALTER TABLE dev_coc.control.pipeline_runs
ADD COLUMNS (
    run_attempts int,
    deadline_at timestamp
);
