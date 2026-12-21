# Материалы по проектированию баз данных

[К проекту](../README.md) · [Этапы](../docs/) · [Практикумы](../practice/)

## Тема 18. Управление гостиничным комплексом

В документе «Темы для проектов и описание предметной области» для гостиницы поставлены три задачи. У каждого корпуса несколько этажей с комнатами. Гость может заказать ресторанные и спа-услуги. Администратор выбирает дату для работы с номерным фондом и номер брони для расчёта услуг.

| Что нужно получить | Решение | Как проверить |
| :--- | :--- | :--- |
| Загрузка по корпусам | Q1 считает долю забронированных комнат среди всего фонда корпуса | [Северный, Южный и Садовый](../docs/stage5/screens/task5_4_1.png) |
| Стоимость услуг в брони | Q2 формирует счёт, Q4 расшифровывает услуги по ценам заказа | [Счёт по двум комнатам](../docs/stage5/screens/task5_4_2.png) |
| Свободные номера на дату | Q3 отбирает незабронированные номера с учётом ремонта | [Список на 15 июля](../docs/stage5/screens/task5_4_3.png) |

[Каталог запросов](../docs/stage5/sql/03_queries.sql) · [Интерфейс администратора](../docs/stage5/dashboard/)

## Материалы курса

Структура разделов соответствует [образцу учебного репозитория](https://github.com/VMGavrilov/database_practice/tree/381ea36efcef00de7cccb4de7a74e80fcb3001f0). Ниже для каждого этапа приведены ссылки на лекцию и учебный пример из той же версии курса.

| Этап | Теория | Разобранный пример |
| :--- | :--- | :--- |
| [1. Требования](../docs/stage1/lecture/) | [Лекция](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage1/lecture/stage1_theory.pdf) | [Библиотека](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage1/lecture/stage1_library.pdf) |
| [2. Концептуальная модель](../docs/stage2/lecture/) | [Лекция](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage2/lecture/stage2_theory.pdf) | [Библиотека](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage2/lecture/stage2_library.pdf) |
| [3. Логическая модель](../docs/stage3/lecture/) | [Лекция](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage3/lecture/stage3_theory.pdf) | [Библиотека](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage3/lecture/stage3_library.pdf) |
| [4. Физическая модель](../docs/stage4/lecture/) | [Лекция](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage4/lecture/stage4_theory.pdf) | [Библиотека](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage4/lecture/stage4_library.pdf) |
| [5. Реализация](../docs/stage5/lecture/) | [Лекция](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage5/lecture/stage5_theory.pdf) | [Библиотека](https://github.com/VMGavrilov/database_practice/blob/381ea36efcef00de7cccb4de7a74e80fcb3001f0/docs/stage5/lecture/stage5_library.pdf) |
