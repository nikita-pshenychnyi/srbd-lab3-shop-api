-- Практичне заняття №3. Створення та робота з курсорами
-- Варіант: i = 4 (остання цифра номера у списку), N = 4
-- Виконав: Пшеничний Н.В., ПЗПІ-24-1

USE Shop;
GO

/* ===== 1. Приклад 3.4.1: функція з прокручуваним курсором =====
   Отримати кожний 2-й товар, якого продано більше ніж задану кількість одиниць.
   У прикладі з методички виправлено помилки (псевдоніми таблиць, поле Producer
   у таблиці Goods, назву курсору в DEALLOCATE). Для FETCH ABSOLUTE використано
   статичний курсор, бо динамічний курсор не підтримує FETCH ABSOLUTE. */
CREATE OR ALTER FUNCTION fn_every_second_good(@sale_good_quantity INT)
RETURNS @returntable TABLE
(
    name          NVARCHAR(20),
    sale_quantity INT,
    producer      NVARCHAR(20),
    dept_name     NVARCHAR(20)
)
AS
BEGIN
    DECLARE @idx INT = 1, @idx_delta INT = 2;
    DECLARE @the_name NVARCHAR(20), @the_producer NVARCHAR(20),
            @the_sale_quantity INT, @the_dept_name NVARCHAR(20);

    DECLARE goods_cursor CURSOR SCROLL STATIC READ_ONLY LOCAL FOR
        SELECT g.NAME, SUM(s.QUANTITY), g.PRODUCER, d.NAME
        FROM Goods g
        INNER JOIN Departments d ON g.DEPT_ID = d.DEPT_ID
        INNER JOIN Sales s ON g.GOOD_ID = s.GOOD_ID
        GROUP BY g.GOOD_ID, g.NAME, g.PRODUCER, d.NAME
        HAVING SUM(s.QUANTITY) > @sale_good_quantity
        ORDER BY g.GOOD_ID;

    OPEN goods_cursor;
    FETCH ABSOLUTE @idx FROM goods_cursor
        INTO @the_name, @the_sale_quantity, @the_producer, @the_dept_name;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        INSERT INTO @returntable
        VALUES (@the_name, @the_sale_quantity, @the_producer, @the_dept_name);
        SET @idx = @idx + @idx_delta;
        FETCH ABSOLUTE @idx FROM goods_cursor
            INTO @the_name, @the_sale_quantity, @the_producer, @the_dept_name;
    END
    CLOSE goods_cursor;
    DEALLOCATE goods_cursor;
    RETURN;
END
GO

-- Усі товари, яких продано більше 0 одиниць, та кожний 2-й з них
SELECT g.GOOD_ID, g.NAME, SUM(s.QUANTITY) AS sale_quantity
FROM Goods g JOIN Sales s ON s.GOOD_ID = g.GOOD_ID
GROUP BY g.GOOD_ID, g.NAME HAVING SUM(s.QUANTITY) > 0 ORDER BY g.GOOD_ID;
SELECT * FROM dbo.fn_every_second_good(0);
GO

/* ===== 2. Індивідуальне завдання №4 =====
   Зменшити ціну товарів на вказаний відсоток (від 1 до 50, інакше - помилка)
   для товарів, яких продано на загальну суму більше ніж другий параметр.
   Повернути: назва товару, стара ціна, нова ціна, загальна кількість товарів.
   У SQL Server функція не може змінювати дані таблиць (UPDATE заборонений
   у функціях), тому завдання реалізовано збереженою процедурою з курсором,
   яка повертає результат у вигляді таблиці. */
CREATE OR ALTER PROCEDURE usp_reduce_price
    @percent INT,
    @min_sum FLOAT
AS
BEGIN
    SET NOCOUNT ON;
    IF @percent IS NULL OR @percent < 1 OR @percent > 50
    BEGIN
        RAISERROR(N'Помилка: відсоток має бути в діапазоні від 1 до 50', 16, 1);
        RETURN -1;
    END

    DECLARE @result TABLE (
        NAME      NVARCHAR(20),
        OLD_PRICE DECIMAL(10,2),
        NEW_PRICE DECIMAL(10,2),
        QUANTITY  INT,
        SOLD_QTY  INT
    );
    DECLARE @id INT, @name NVARCHAR(20), @price FLOAT, @qty INT, @sold INT;

    DECLARE price_cursor CURSOR LOCAL STATIC FOR
        SELECT g.GOOD_ID, g.NAME, g.PRICE, g.QUANTITY, SUM(s.QUANTITY)
        FROM Goods g JOIN Sales s ON s.GOOD_ID = g.GOOD_ID
        GROUP BY g.GOOD_ID, g.NAME, g.PRICE, g.QUANTITY
        HAVING SUM(s.QUANTITY * g.PRICE) > @min_sum;

    OPEN price_cursor;
    FETCH NEXT FROM price_cursor INTO @id, @name, @price, @qty, @sold;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        UPDATE Goods
        SET PRICE = ROUND(PRICE * (100 - @percent) / 100.0, 2)
        WHERE GOOD_ID = @id;

        INSERT INTO @result
        SELECT @name, @price, PRICE, @qty, @sold FROM Goods WHERE GOOD_ID = @id;

        FETCH NEXT FROM price_cursor INTO @id, @name, @price, @qty, @sold;
    END
    CLOSE price_cursor;
    DEALLOCATE price_cursor;

    IF NOT EXISTS (SELECT 1 FROM @result)
        PRINT N'Немає товарів, проданих на суму більше ' + CAST(@min_sum AS NVARCHAR(20));
    SELECT * FROM @result;
    RETURN 0;
END
GO

/* ===== 3. Перевірка завдання №4 =====
   Перевірка виконується в транзакції з відкатом, щоб не змінювати дані БД Shop. */
-- Сума продажів кожного товару
SELECT g.GOOD_ID, g.NAME, g.PRICE, SUM(s.QUANTITY) AS SOLD_QTY, SUM(s.QUANTITY * g.PRICE) AS SALE_SUM
FROM Goods g JOIN Sales s ON s.GOOD_ID = g.GOOD_ID
GROUP BY g.GOOD_ID, g.NAME, g.PRICE ORDER BY g.GOOD_ID;

BEGIN TRANSACTION;
EXEC usp_reduce_price 10, 500;      -- знизити на 10% ціну товарів, проданих на суму > 500
SELECT GOOD_ID, NAME, CAST(PRICE AS DECIMAL(10,2)) AS PRICE FROM Goods;
EXEC usp_reduce_price 10, 100000;   -- таких товарів немає
EXEC usp_reduce_price 60, 500;      -- помилка: відсоток поза діапазоном
EXEC usp_reduce_price 0, 500;       -- помилка: відсоток поза діапазоном
ROLLBACK TRANSACTION;
GO
