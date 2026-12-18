-- Лаба 5. Генерация 100 000 дел для нагрузки.
-- Выполняется при docker compose up после 15_rls.sql (порядок по имени файла).

-- Фиксируем seed, чтобы случайные данные были одинаковыми при каждом пересоздании базы.
SELECT setseed(0.5);

-- Отключаем пользовательские триггеры на время массовой вставки.
-- trg_log_cases (AFTER INSERT ON cases) пишет строку в cases_history на каждую вставку
-- и сильно замедляет загрузку 100 000 строк.
-- Требует суперпользователя; в docker-entrypoint-initdb.d выполняется от POSTGRES_USER=postgres.
SET session_replication_role = replica;

INSERT INTO cases (title, description, status, opened_at, closed_at, client_id, detective_id)
SELECT
    'Сгенерированное дело №' || g,
    'Описание сгенерированного дела №' || g || '. Материалы расследования.',
    s.status,
    s.opened_at,
    CASE
        WHEN s.status LIKE 'Закрыто%'
            THEN s.opened_at + (1 + (random() * 30)::int) * interval '1 day'
        ELSE NULL
    END,
    1 + (g % 1010),   -- client_id: 1..1010 (10 из seed + 1000 из 03_generate.sql)
    1 + (g % 10)      -- detective_id: 1..10
FROM generate_series(1, 100000) AS g
CROSS JOIN LATERAL (
    SELECT
        CASE
            WHEN g % 100 < 50 THEN 'Открыто'          -- 50%
            WHEN g % 100 < 80 THEN 'В работе'         -- 30%
            WHEN g % 100 < 95 THEN 'Закрыто успешно'  -- 15%
            ELSE 'Закрыто неудачно'                   -- 5%
        END AS status,
        now() - (random() * 730)::int * interval '1 day' AS opened_at
) AS s;

-- Возвращаем триггеры.
SET session_replication_role = DEFAULT;

-- Свежая статистика для планировщика (VACUUM нельзя в транзакции,
-- но psql -f выполняет операторы в autocommit — ок).
VACUUM ANALYZE cases;