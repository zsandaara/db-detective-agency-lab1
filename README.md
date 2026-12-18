# Название проекта: Детективное агентство

Тема № 27: **Детективное агентство**. База данных хранит информацию о расследованиях, клиентах, детективах, подозреваемых и собранных уликах. Она нужна для систематизации работы агентства, чтобы ни одно дело не осталось без внимания, а улики были строго привязаны к своим делам.

| | |
| --- | --- |
| Главная таблица | `cases` (Дела) |
| Связь N:M | `detectives` (Детективы) и `suspects` (Подозреваемые) через `interrogations` (Допросы) |
| Бизнес-правило | Дело нельзя закрыть без улик (контролируется триггером `trg_check_case_evidence`, который проверяет наличие улик и бросает `RAISE EXCEPTION`) |
| СУБД | PostgreSQL 17 в Docker |

## Описание предметной области

База данных спроектирована для внутреннего учета детективного агентства. Она помогает руководству контролировать загрузку сотрудников, а детективам — быстро находить информацию по текущим делам и связанным с ними лицам.

В базе выделены следующие сущности (таблицы):
* **`detectives`** — сотрудники агентства. Хранит ФИО и должность (звание).
* **`clients`** — заказчики услуг. Хранит ФИО и контактные данные (телефон, email).
* **`cases`** — центральная таблица. Описывает конкретное расследование. Привязана к клиенту (кто заказал) и к детективу (кто ведет). Имеет строгий статус.
* **`suspects`** — лица, проходящие по делу (подозреваемые, свидетели). Привязаны к конкретному делу.
* **`evidence`** — улики и вещественные доказательства, собранные по делу.
* **`interrogations`** — связующая таблица (N:M). Фиксирует факт допроса конкретного подозреваемого конкретным детективом по определенному делу.

## Задания курса

Правила курса, установка и порядок сдачи: [docs/README.md](docs/README.md).

| Лаба | Задание |
| --- | --- |
| 1. Модель данных и схема | [docs/lab-1.md](docs/lab-1.md) |
| 2. Запросы | [docs/lab-2.md](docs/lab-2.md) |
| 3. Логика в базе | [docs/lab-3.md](docs/lab-3.md) |
| 4. Транзакции и доступ | [docs/lab-4.md](docs/lab-4.md) |
| 5. Производительность | [docs/lab-5.md](docs/lab-5.md) |
| Витрина к защите | [docs/showcase.md](docs/showcase.md) |

## Как запустить

```bash
cp .env.example .env          # пароли и порт
docker compose up -d          # при первом запуске выполняются скрипты из db/
dbcheck run demo/lab1.sql     # сценарий лабы 1
```

Работа с базой: `docker compose exec db psql -U postgres -d app`. Сценарии выполняются в `psql` командой `\i /demo/lab1.sql`.

После изменения скриптов в `db/` базу нужно пересоздать: `docker compose down -v && docker compose up -d`.

## ER-диаграмма

```mermaid
erDiagram
    detectives ||--o{ cases : "ведет"
    clients ||--o{ cases : "заказывает"
    cases ||--o{ suspects : "включает"
    cases ||--o{ evidence : "содержит"
    detectives ||--o{ interrogations : "проводит"
    suspects ||--o{ interrogations : "участвует"
    cases ||--o{ interrogations : "относится к"

    detectives {
        int id PK
        text full_name
        text rank
    }
    clients {
        int id PK
        text full_name
        text phone
    }
    cases {
        int id PK
        text title
        text status
        int client_id FK
        int detective_id FK
    }
    suspects {
        int id PK
        text full_name
        text status
        int case_id FK
    }
    evidence {
        int id PK
        text description
        text evidence_type
        int case_id FK
    }
    interrogations {
        int id PK
        int detective_id FK
        int suspect_id FK
        int case_id FK
        timestamptz interrogated_at
    }
```

## Ограничения

| Ограничение | Таблица и колонки | Зачем |
| --- | --- | --- |
| `UNIQUE` | `clients (phone)` | У каждого клиента должен быть уникальный номер телефона. Это не даст создать дубликат карточки клиента. |
| `UNIQUE` | `interrogations (detective_id, suspect_id, case_id)` | Один и тот же детектив не может провести два одинаковых допроса одного и того же подозреваемого по одному и тому же делу. Это защищает от дублирования записей в журнале допросов. |
| `CHECK` | `cases (status)` | Статус дела может быть только из строго заданного списка: 'Открыто', 'В работе', 'Закрыто успешно', 'Закрыто неудачно'. Запрещает вводить произвольный текст (например, опечатку "Зактрыто"). |
| `CHECK` | `cases (closed_at IS NULL OR closed_at >= opened_at)` | Дата закрытия дела не может быть раньше даты его открытия. Это базовое логическое правило учета времени. |
| `CHECK` | `evidence (evidence_type)` | Тип улики ограничен конкретным списком: 'Документ', 'Фотография', 'Видео', 'Аудио', 'Физический объект'. Это нужно для единообразия классификации улик в базе. |

## ★★ Что происходит при удалении (доп. задание лабы 1)

В базе данных настроено поведение `ON DELETE` для каждой связи, чтобы защитить данные от случайного удаления:
* **`cases` -> `clients` (`RESTRICT`)**: Мы не можем удалить клиента, если на него ссылается хотя бы одно дело. База выдаст ошибку. Это нужно, чтобы не потерять историю дел.
* **`cases` -> `detectives` (`RESTRICT`)**: Нельзя удалить детектива, если за ним числятся дела.
* **`suspects` -> `cases` (`CASCADE`)**: Если удалить дело (например, созданное по ошибке), все подозреваемые, привязанные к этому делу, удалятся автоматически.
* **`evidence` -> `cases` (`CASCADE`)**: При удалении дела удаляются его улики.
* **`interrogations` -> `cases` (`CASCADE`)**: Если удаляется дело, все записи о допросах по этому делу также удаляются.
* **`interrogations` -> `suspects` (`CASCADE`)**: Если подозреваемый удален из базы, записи о его допросах теряют смысл и удаляются каскадно.
* **`interrogations` -> `detectives` (`RESTRICT`)**: Нельзя удалить детектива, если есть записи о его допросах.

| Связь | Поведение `ON DELETE` | Причина |
| --- | --- | --- |
| `cases` -> `clients` | `RESTRICT` | Нельзя удалить клиента с историей дел |
| `cases` -> `detectives` | `RESTRICT` | Нельзя удалить детектива с делами |
| `suspects` -> `cases` | `CASCADE` | При удалении дела удаляются его подозреваемые |
| `evidence` -> `cases` | `CASCADE` | При удалении дела удаляются его улики |
| `interrogations` -> `cases` | `CASCADE` | При удалении дела удаляются его допросы |
| `interrogations` -> `suspects` | `CASCADE` | При удалении подозреваемого удаляются его допросы |
| `interrogations` -> `detectives` | `RESTRICT` | Нельзя удалить детектива с историей допросов |

## Что сделано по лабам

| Лаба | Что сделано | Сценарий |
| --- | --- | --- |
| 1 | Созданы 6 таблиц, настроены PK, FK, ограничения (UNIQUE, CHECK). Добавлены тестовые данные (10+ строк). Написаны 3 запроса с ожидаемыми ошибками. | `demo/lab1.sql` |
| 2 | 15 запросов: JOIN, GROUP BY/HAVING, LEFT JOIN + IS NULL, NOT EXISTS, подзапросы, CTE + оконные функции, FILTER + проценты. | `demo/lab2.sql` |
| 3 | Представления, материализованное представление, функции, триггеры правила и аудита, история изменений. | `demo/lab3.sql` |
| 4 | Транзакции, роли `app_reader`/`app_writer`, гонка и её исправление, уровни изоляции, deadlock, RLS, резервное копирование. | `demo/lab4.sql`, `demo/race.sql`, `demo/race_fixed.sql` |
| 5 | 100 000 строк в `cases`, индексы (составной, частичный, покрывающий, GIN), `EXPLAIN ANALYZE` до/после, размеры. | `demo/lab5.sql` |

## Гонка (Лаба 4)

**Проблема:** Прямой `UPDATE cases` (или назначение без блокировки) может нарушить лимит активных дел. В `demo/race.sql` два окна одновременно назначают дела одному детективу, минуя проверку, и у него оказывается больше 3 активных дел (`[check]` возвращает `false`).

**Исправление:** В функции `assign_case_to_detective` используется `SELECT ... FOR UPDATE` на строке детектива. Первая транзакция блокирует детектива, вторая ожидает её завершения. Когда вторая транзакция начинает работу, она видит уже обновленное количество дел и выдает ошибку `RAISE EXCEPTION`.

**Проверка:**
- `demo/race.sql` показывает нарушение (`check = false`).
- `demo/race_fixed.sql` показывает защиту (`check = true`, окно B заблокировано).

## Резервное копирование (pg_dump и pg_restore)

Для создания резервной копии используется утилита `pg_dump`. Для восстановления — `pg_restore`. Скрипт находится в файле `scripts/backup_restore.sh`.

**Создание бэкапа:**
```bash
docker compose exec -T db pg_dump -U postgres -Fc app > backup.dump
```

**Восстановление из бэкапа:**
```bash
docker compose exec -T db pg_restore -U postgres -d app < backup.dump
```

## Производительность (Лаба 5)

### Данные

В `db/30_bigdata.sql` сгенерировано **100 000 дел** в таблице `cases` (итого 100 011 строк с учётом сида). Генерация использует `generate_series`, `setseed(0.5)` для воспроизводимости и `SET session_replication_role = replica` на время загрузки — чтобы отключить `trg_log_cases`, который иначе пишет 100 000 строк в `cases_history` и сильно замедляет вставку. После загрузки выполняется `VACUUM ANALYZE cases`.

### Планы «до» (Seq Scan)

Замеры из `demo/lab5.sql`:

| Запрос | План | Время |
|---|---|---|
| Дела клиента 42 | Seq Scan | 100.28 мс |
| Дела детектива 5 в работе | Seq Scan | 28.46 мс |
| Дела за январь 2025 | Seq Scan | 32.35 мс |
| `LIKE '%12345%'` (индекс не помогает) | Seq Scan | 40.42 мс |

### Индексы (`db/31_indexes.sql`)

| Индекс | Колонки | Зачем |
|---|---|---|
| `idx_cases_client_id` | `cases(client_id)` | FK, поиск дел клиента |
| `idx_cases_detective_id` | `cases(detective_id)` | FK, поиск дел детектива |
| `idx_cases_detective_status` | `cases(detective_id, status)` | составной: дела детектива в работе |
| `idx_cases_opened_at` | `cases(opened_at)` | диапазон дат открытия |
| `idx_cases_open` | `cases(opened_at) WHERE status = 'В работе'` | ★ частичный |
| `idx_cases_covering` | `cases(client_id) INCLUDE (title, status)` | ★ покрывающий, Index Only Scan |
| `idx_cases_title_lower` | `cases(lower(title))` | ★ функциональный |
| `idx_cases_title_gin` | `to_tsvector('russian', title)` | ★★ GIN, полнотекстовый поиск |
| `idx_evidence_case_id` | `evidence(case_id)` | FK |
| `idx_suspects_case_id` | `suspects(case_id)` | FK |
| `idx_interrogations_detective_id` | `interrogations(detective_id)` | FK |
| `idx_interrogations_suspect_id` | `interrogations(suspect_id)` | FK |
| `idx_interrogations_case_id` | `interrogations(case_id)` | FK |

### Таблица «до / после»

| Запрос | До индекса | После индекса | Узел плана «после» |
|---|---|---|---|
| Дела клиента 42 | Seq Scan, 100.28 мс | Index Scan, 0.34 мс | `idx_cases_client_id` |
| Дела детектива 5 в работе | Seq Scan, 28.46 мс | Index Scan, 5.42 мс | `idx_cases_detective_status` |
| Дела за январь 2025 | Seq Scan, 32.35 мс | Index Scan, 7.04 мс | `idx_cases_opened_at` |
| Покрывающий `SELECT client_id, title, status ...` | Seq Scan | Index Only Scan, 0.17 мс | `idx_cases_covering` |
| Полнотекстовый `to_tsvector @@ to_tsquery` | — | Bitmap Index Scan, 0.43 мс | `idx_cases_title_gin` |

### Когда индекс не помогает

`SELECT * FROM cases WHERE title LIKE '%12345%'` — **Seq Scan** (40.42 мс), потому что:
- btree не используется для `LIKE` с ведущим `%` — условие не задаёт диапазон ключей;
- GIN по `to_tsvector` не используется для `LIKE` — он предназначен для полнотекстового оператора `@@`.

Для поиска по подстроке нужен либо `pg_trgm` + GIN/GiST, либо полнотекстовый поиск через `to_tsvector @@ to_tsquery`.

### Размеры

| Объект | Размер |
|---|---|
| `cases` (таблица) | 24 MB |
| индексы (все) | 27 MB |
| `cases` (таблица + все индексы) | 51 MB |

Замеры выполняются в `demo/lab5.sql` через `pg_size_pretty(pg_total_relation_size('cases'))` и `pg_size_pretty(pg_relation_size(...))`.

### ★ Особые индексы

- **Частичный** `idx_cases_open` используется для `WHERE status = 'В работе' AND opened_at >= ...` (шаг 9). Он меньше полного `idx_cases_opened_at`, потому что содержит только ~30% строк.
- **Покрывающий** `idx_cases_covering` даёт `Index Only Scan` для `SELECT client_id, title, status FROM cases WHERE client_id = 42` (шаг 10, 0.17 мс). Для этого после загрузки выполнен `VACUUM ANALYZE cases`.

### ★★ GIN (полнотекстовый поиск)

`CREATE INDEX idx_cases_title_gin ON cases USING gin (to_tsvector('russian', title))`.
Запрос `to_tsvector('russian', title) @@ to_tsquery('russian', 'дело & 12345')` использует `Bitmap Index Scan` по GIN (шаг 11, 0.43 мс). Для сравнения `LIKE '%12345%'` — `Seq Scan` (шаг 12, 40.42 мс).