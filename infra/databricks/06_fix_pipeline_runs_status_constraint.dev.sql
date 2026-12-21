-- Corrección de la constraint valid_run_status en control.pipeline_runs.
--
-- La definición aplicada originalmente solo admitía
-- ('RUNNING', 'FAILED', 'SUCCESS'), pero el pipeline marca ciclos como
-- EXPIRED al expirar su deadline o al agotar los reintentos
-- (expire_run en COC_ingesta), así que la actualización fallaba con
-- DELTA_VIOLATE_CONSTRAINT_WITH_VALUES.
--
-- PRECONDICIÓN: comprueba primero la definición vigente con la consulta de
-- 05_validate_control_schema (system.information_schema.check_constraints)
-- y aplica este script solo si la constraint no incluye EXPIRED.
-- (En DEV ya está aplicada la definición corregida; no vuelvas a ejecutarla
-- salvo que la validación vuelva a mostrar una definición sin EXPIRED.)

ALTER TABLE dev_coc.control.pipeline_runs
DROP CONSTRAINT valid_run_status;

ALTER TABLE dev_coc.control.pipeline_runs
ADD CONSTRAINT valid_run_status
CHECK (status IN ('RUNNING', 'FAILED', 'SUCCESS', 'EXPIRED'));
