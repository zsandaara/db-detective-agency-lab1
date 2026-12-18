-- Лаба 5. Производительность: EXPLAIN ANALYZE до и после индексов.

-- 1. Размер таблицы cases и индексов
-- expect: rows
SELECT
    pg_size_pretty(pg_total_relation_size('cases'))            AS cases_total,
    pg_size_pretty(pg_relation_size('cases'))                  AS cases_table,
    pg_size_pretty(pg_relation_size('idx_cases_client_id'))    AS idx_client,
    pg_size_pretty(pg_relation_size('idx_cases_detective_status')) AS idx_det_status,
    pg_size_pretty(pg_relation_size('idx_cases_opened_at'))    AS idx_opened,
    pg_size_pretty(pg_relation_size('idx_cases_covering'))     AS idx_covering,
    pg_size_pretty(pg_relation_size('idx_cases_title_gin'))    AS idx_gin;

-- 2. Запрос 1 до индекса: дела клиента 42 — Seq Scan
-- expect: plan seq
BEGIN;
DROP INDEX IF EXISTS idx_cases_client_id;
DROP INDEX IF EXISTS idx_cases_covering;
EXPLAIN ANALYZE SELECT * FROM cases WHERE client_id = 42;
ROLLBACK;

-- 3. Запрос 1 после индекса: Index Scan
-- expect: plan index
EXPLAIN ANALYZE SELECT * FROM cases WHERE client_id = 42;

-- 4. Запрос 2 до индекса: дела детектива 5 в работе — Seq Scan
-- expect: plan seq
BEGIN;
DROP INDEX IF EXISTS idx_cases_detective_status;
DROP INDEX IF EXISTS idx_cases_detective_id;
DROP INDEX IF EXISTS idx_cases_open;
EXPLAIN ANALYZE SELECT * FROM cases WHERE detective_id = 5 AND status = 'В работе';
ROLLBACK;

-- 5. Запрос 2 после индекса: Index Scan
-- expect: plan index
EXPLAIN ANALYZE SELECT * FROM cases WHERE detective_id = 5 AND status = 'В работе';

-- 6. Запрос 3 до индекса: дела за январь 2025 — Seq Scan
-- expect: plan seq
BEGIN;
DROP INDEX IF EXISTS idx_cases_opened_at;
DROP INDEX IF EXISTS idx_cases_open;
EXPLAIN ANALYZE SELECT * FROM cases WHERE opened_at >= '2025-01-01' AND opened_at < '2025-02-01';
ROLLBACK;

-- 7. Запрос 3 после индекса: Index Scan / Bitmap Heap Scan
-- expect: plan index
EXPLAIN ANALYZE SELECT * FROM cases WHERE opened_at >= '2025-01-01' AND opened_at < '2025-02-01';

-- 8. Индекс не помогает: LIKE с ведущим % — Seq Scan
-- expect: plan seq
EXPLAIN ANALYZE SELECT * FROM cases WHERE title LIKE '%12345%';

-- 9. ★ Частичный индекс: дела в работе с датой
-- expect: plan idx_cases_open
BEGIN;
DROP INDEX IF EXISTS idx_cases_opened_at;  -- убираем полный конкурент, чтобы планировщик выбрал частичный
EXPLAIN ANALYZE SELECT * FROM cases WHERE status = 'В работе' AND opened_at >= '2025-01-01';
ROLLBACK;

-- 10. ★ Покрывающий индекс: Index Only Scan
-- expect: plan only
BEGIN;
DROP INDEX IF EXISTS idx_cases_client_id;  -- убираем обычный индекс-конкурент
EXPLAIN ANALYZE SELECT client_id, title, status FROM cases WHERE client_id = 42;
ROLLBACK;

-- 11. ★★ GIN: полнотекстовый поиск
-- expect: plan idx_cases_title_gin
EXPLAIN ANALYZE
SELECT * FROM cases
WHERE to_tsvector('russian', title) @@ to_tsquery('russian', 'дело & 12345');

-- 12. ★★ Сравнение: LIKE '%12345%' — Seq Scan (GIN не используется для LIKE)
-- expect: plan seq
EXPLAIN ANALYZE SELECT * FROM cases WHERE title LIKE '%12345%';

-- 13. Размеры после индексов
-- expect: rows
SELECT
    pg_size_pretty(pg_total_relation_size('cases'))            AS cases_total,
    pg_size_pretty(pg_relation_size('cases'))                  AS cases_table,
    pg_size_pretty(pg_relation_size('idx_cases_client_id'))    AS idx_client,
    pg_size_pretty(pg_relation_size('idx_cases_detective_status')) AS idx_det_status,
    pg_size_pretty(pg_relation_size('idx_cases_opened_at'))    AS idx_opened,
    pg_size_pretty(pg_relation_size('idx_cases_covering'))     AS idx_covering,
    pg_size_pretty(pg_relation_size('idx_cases_title_gin'))    AS idx_gin;