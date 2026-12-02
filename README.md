# Shop REST API

Лабораторна робота №3 з дисципліни «Серверні рішення баз даних».
Back-end REST API для бази даних **Shop** (MS SQL Server), створеної в попередніх роботах.
Робота API демонструється через Swagger UI.

## Технології

- C#, ASP.NET Core Web API (.NET 10), контролери
- Microsoft.Data.SqlClient (ADO.NET) – підключення до MS SQL Server
- Swashbuckle.AspNetCore – Swagger / OpenAPI документація та Swagger UI
- MS SQL Server Express, БД Shop (таблиці Departments, Workers, Goods, Sales; процедури, функції та тригери з ЛР1, ЛР2, ПЗ3)

## Запуск

1. Створити БД Shop скриптами з теки `db` (lab1.sql, lab2.sql, pz3.sql).
2. За потреби змінити рядок підключення `ConnectionStrings:Shop` в `appsettings.json`
   (за замовчуванням `localhost\SQLEXPRESS`, Windows-автентифікація).
3. Виконати:
   ```
   dotnet run --launch-profile http
   ```
4. Відкрити http://localhost:5132/swagger

## Приклади запитів у Swagger

- `GET /api/goods/1` - товар «Молоко» з відділом і всіма продажами;
- `POST /api/sales` з тілом `{ "goodId": 3, "checkNo": 9, "quantity": 1 }` - виклик процедури `usr_ins_sale`;
- `POST /api/goods/reduce-price` з тілом `{ "percent": 60, "minSum": 500 }` - помилка з процедури, код 400.

## Ендпоінти

| Метод | Шлях | Що робить |
|---|---|---|
| GET | /api/goods | список товарів |
| GET | /api/goods/{id} | товар + відділ + всі його продажі (пов'язані таблиці) |
| GET | /api/goods/less-than-avg | скалярна функція `LESS_THAN_AVG` |
| GET | /api/goods/count-cheaper?price= | скалярна функція `count_goods` |
| GET | /api/goods/max-order?name= | таблична функція `fn_max_order` |
| PUT | /api/goods/{id}/quantity?quantity= | зміна кількості (тригер `tr_KeepLastGood` може згенерувати помилку) |
| POST | /api/goods/reduce-price | процедура `usp_reduce_price` (RAISERROR, якщо відсоток не від 1 до 50) |
| GET | /api/departments | список відділів |
| GET | /api/departments/{id} | відділ з товарами та співробітниками |
| POST | /api/departments | процедура `usp_insert_depd` |
| POST | /api/departments/{id}/top-producer | процедура `usp_dept_top_producer` |
| GET | /api/sales | список продажів |
| POST | /api/sales | процедура `usr_ins_sale` (купівля товару) |

## Оброблення помилок

Помилки, згенеровані в підпрограмах БД (`RAISERROR` у процедурах і тригерах, номер ≥ 50000),
перехоплюються в `Program.cs` і повертаються клієнту з кодом **400** у вигляді JSON:

```json
{
  "error": "Помилка, згенерована в підпрограмі БД",
  "message": "Помилка: відсоток має бути в діапазоні від 1 до 50",
  "sqlErrorNumber": 50000,
  "procedure": "usp_reduce_price"
}
```
