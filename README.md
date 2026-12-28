# ClanReport · COC_Medallion

Capa de ingeniería y modelado analítico de **ClanReport**, una plataforma independiente en fase beta para analizar el rendimiento de clanes y jugadores de Clash of Clans en CWL (Clan War League) y guerras normales.

**[Aplicación pública](https://app.clanreport.workers.dev)** · [Pipeline de ingesta (COC_ingesta)](https://github.com/KaiTardor/COC_ingesta) · [Capa de consumo (COC_App)](https://github.com/KaiTardor/COC_App)

## Arquitectura Lakehouse

El proyecto utiliza **Databricks, Apache Spark / PySpark, Delta Lake, Unity Catalog, SQL y dbt**. La versión inicial se desarrolló sobre Snowflake y dbt con automatización n8n; la implementación actual se migró a Databricks y GitHub Actions.

```mermaid
flowchart LR
    L["Landing · NDJSON / manifiestos"] --> B["Bronze · PySpark / Delta"]
    B --> ST["Staging · vistas dbt"]
    ST --> S["Silver · entidades y eventos"]
    S --> G["Gold · modelo dimensional"]
    C["Control · tracking y recuperación"] --> G
    G --> EX["Exportación Parquet"]
    EX --> APP["COC_App · Python / DuckDB / Cloudflare"]
```

| Capa | Responsabilidad | Implementación |
|---|---|---|
| Landing | Recepción de lotes originales y manifiestos | Unity Catalog Volumes |
| Bronze | Persistencia de registros originales y registro de cargas | PySpark y Delta |
| Staging | Tipado, normalización, desanidación y validación | Vistas dbt |
| Silver | Entidades, relaciones, reconciliación e incrementalidad | Tablas Delta |
| Gold | Dimensiones, hechos, agregados y proyecciones de estado | Tablas Delta |
| Serving | Publicación de snapshots validados de Gold | Parquet y manifiesto |

## Entornos

| Zona | DEV (`develop`) | PRO (`main`) |
|---|---|---|
| Landing | `dev_coc.landing` | `pro_coc.landing` |
| Bronze | `dev_coc.bronze` | `pro_coc.bronze` |
| Staging | `dev_coc.staging` | `pro_coc.staging` |
| Silver | `dev_coc.silver` | `pro_coc.silver` |
| Gold | `dev_coc.gold` | `pro_coc.gold` |
| Control | `dev_coc.control` | `pro_coc.control` |
| Serving | `dev_coc.serving` | `pro_coc.serving` |

La macro `generate_schema_name` conserva la separación de esquemas ordinaria y permite aislar ejecuciones CI en su esquema de pruebas.

## Modelado

### Bronze y Staging

El notebook [ingest_bronze.py](notebooks/ingest_bronze.py) carga los lotes de Landing. Bronze contiene:

- `cwl_groups_raw`, `cwl_wars_raw`
- `normal_wars_raw`, `normal_war_coverage_raw`, `normal_war_details_raw`
- `coc_load_files` (auditoría de ficheros)

Los modelos Staging extraen y tipan los campos de los payloads. La cuarentena de CWL evita incorporar guerras con eventos de ataque inconsistentes en los modelos afectados.

### Silver

| Dominio | Modelos |
|---|---|
| Entidades | `clans`, `players`, `leagues`, `cwl_seasons` |
| Grupos CWL | `cwl_groups`, `group_clans`, `cwl_roster` |
| Guerras CWL | `cwl_wars`, `cwl_war_clans`, `cwl_war_participants`, `attacks_defenses` |
| Guerras normales | `normal_wars`, `normal_war_coverage`, `normal_war_participants`, `normal_war_attacks` |

Las perspectivas de guerras normales se consolidan sin confundir la cobertura de un clan con la identidad de la guerra. El detalle individual solo se construye cuando hay capturas válidas de participantes y ataques.

### Gold

La capa analítica contiene 15 modelos, organizados por granularidad y finalidad.

| Tipo | Modelos | Granularidad / finalidad |
|---|---|---|
| Dimensiones | `dim_clan`, `dim_player`, `dim_month`, `dim_division`, `dim_cwl_group` | Entidades y ejes de análisis |
| Hechos | `fct_war_results` | Perspectiva de un clan en una guerra |
| Hechos | `fct_war_player_participation` | Participación de un jugador en una guerra |
| Hechos | `fct_war_attacks` | Evento individual de ataque |
| Agregados | `cwl_player_performance`, `cwl_round_performance` | Rendimiento de jugadores y rondas CWL |
| Agregados | `player_war_performance` | Rendimiento por jugador, clan, periodo y modalidad |
| Agregados | `town_hall_matchups` | Dificultad de los cruces de niveles de ayuntamiento |
| Agregados | `war_format_comparison` | Comparación de modalidades |
| Estado | `clan_tracking_status`, `clan_recovery_status` | Seguimiento y cobertura de recuperación publicables |

Los hechos mantienen el detalle necesario para calcular métricas correctamente; los agregados facilitan consultas recurrentes. Las dimensiones proveen claves y atributos comunes, no métricas de rendimiento.

## Incrementalidad

Staging se materializa como vistas. Silver y Gold utilizan tablas Delta, con materializaciones incrementales donde están definidas explícitamente.

| Capa | Modelos incrementales con MERGE |
|---|---|
| Silver | `clans`, `players`, `cwl_groups`, `group_clans`, `cwl_roster`, `cwl_wars`, `cwl_war_clans`, `cwl_war_participants`, `attacks_defenses`, `normal_wars`, `normal_war_coverage`, `normal_war_participants`, `normal_war_attacks` |
| Gold | `fct_war_results`, `fct_war_player_participation`, `fct_war_attacks` |

Las macros seleccionan los grupos, guerras o registros afectados por cambios y permiten recalcular sus filas; los modelos restantes se materializan como tablas. Las estrategias y claves se declaran en cada modelo. La cuarentena de CWL activa la eliminación controlada de datos afectados donde corresponde.

## Calidad de datos y ejecución

Los jobs de Databricks ejecutan dbt tras Bronze. Los selectores permiten limitar la construcción a la modalidad afectada:

| Selector | Finalidad |
|---|---|
| `normal_wars_daily` | Guerras normales, detalle, cobertura, Gold relacionado y tests |
| `cwl_monthly` | Grupos, guerras CWL y Gold |
| `full_pipeline` | Construcción completa |

Con dbt-databricks y un perfil `default` configurado para DEV, se puede validar y construir desde un entorno autorizado:

```bash
dbt parse
dbt build --selector normal_wars_daily
dbt build --selector cwl_monthly
# Construcción completa explícita
dbt build --selector full_pipeline
```

Los tests de dbt verifican unicidad, relaciones, reconciliación de bandos, participantes y eventos, coherencia entre perspectivas, calidad defensiva y exclusión de guerras en cuarentena. Las macros compartidas gestionan IDs deterministas, desanidación, filas modificadas e incrementalidad.

Las migraciones DDL de Bronze y control están en [infra/databricks](infra/databricks). No deben ejecutarse indiscriminadamente: cada migración requiere verificar el catálogo y su estado previo.

## Publicación de Gold

[export_gold.ipynb](notebooks/export_gold.ipynb) exporta las 15 tablas a `/Volumes/<catalog>/serving/snapshots/<snapshot_id>/`.

Para cada tabla se fija una versión Delta, se exporta un Parquet Snappy y se comprueban esquema y recuento. El manifiesto registra la versión, el número de filas, el tamaño y el hash SHA-256 de cada fichero. Solo tras completar el manifiesto se actualiza `latest.json`.

En PRO, la tarea [dispatch_pro_publication.py](notebooks/dispatch_pro_publication.py) envía a GitHub Actions el **ID exacto** generado por la exportación de esa ejecución, no el snapshot que casualmente figure como último al reintentar. COC_App valida y publica el release web por separado. La aceptación del dispatch no implica que la publicación haya terminado; consultar los logs y evidencias en Actions.

## Estructura

```text
COC_Medallion/
├── infra/databricks/       # Esquemas y migraciones
├── notebooks/              # Bronze, exportación y dispatch PRO
├── models/
│   ├── staging/
│   ├── silver/
│   └── gold/
├── macros/                 # Identidad, incrementalidad y utilidades
├── tests/                  # Tests SQL y Python
├── selectors.yml
└── dbt_project.yml
```

## Limitaciones y evolución

Los resultados describen las guerras observadas y no toda la población de Clash of Clans. Se distingue la falta de detalle de un valor de cero. La liga individual de jugadores y la clasificación oficial completa de todos los grupos CWL no forman parte del contrato actual.

El trabajo futuro se orienta a optimizar los MERGE y exportaciones, profundizar en el gobierno y la observabilidad del dato, ampliar la cobertura histórica y estudiar nuevas fuentes de información sin comprometer las garantías de calidad.
