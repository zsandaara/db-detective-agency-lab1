-- Лаба 5. Индексы под медленные запросы темы и внешние ключи.

-- 1. Индексы на внешние ключи (таблицы от 1000 строк: cases — 100 000+)
CREATE INDEX IF NOT EXISTS idx_cases_client_id    ON cases (client_id);
CREATE INDEX IF NOT EXISTS idx_cases_detective_id ON cases (detective_id);

-- Индексы на внешние ключи остальных таблиц (на случай роста; требование «для каждого FK таблицы от 1000 строк»)
CREATE INDEX IF NOT EXISTS idx_evidence_case_id            ON evidence (case_id);
CREATE INDEX IF NOT EXISTS idx_suspects_case_id            ON suspects (case_id);
CREATE INDEX IF NOT EXISTS idx_interrogations_detective_id ON interrogations (detective_id);
CREATE INDEX IF NOT EXISTS idx_interrogations_suspect_id   ON interrogations (suspect_id);
CREATE INDEX IF NOT EXISTS idx_interrogations_case_id      ON interrogations (case_id);

-- 2. Составной индекс: дела детектива в работе
--    Сначала колонка с '=', потом колонка с '=' (или диапазоном).
CREATE INDEX IF NOT EXISTS idx_cases_detective_status ON cases (detective_id, status);

-- 3. Индекс под диапазон дат открытия
CREATE INDEX IF NOT EXISTS idx_cases_opened_at ON cases (opened_at);

-- ★ Частичный индекс: только дела в работе
CREATE INDEX IF NOT EXISTS idx_cases_open ON cases (opened_at) WHERE status = 'В работе';

-- ★ Покрывающий индекс: client_id + title, status (для Index Only Scan)
CREATE INDEX IF NOT EXISTS idx_cases_covering ON cases (client_id) INCLUDE (title, status);

-- ★ Функциональный индекс: поиск по title без учёта регистра
CREATE INDEX IF NOT EXISTS idx_cases_title_lower ON cases (lower(title));

-- ★★ GIN: полнотекстовый поиск по title
CREATE INDEX IF NOT EXISTS idx_cases_title_gin ON cases USING gin (to_tsvector('russian', title));

-- Свежая статистика и visibility map после создания индексов
VACUUM ANALYZE cases;