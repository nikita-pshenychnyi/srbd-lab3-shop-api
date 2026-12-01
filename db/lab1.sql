-- Лабораторна робота №1. Збережені процедури та функції T-SQL
-- Варіант N=4, індивідуальні завдання №4 та №13
-- Виконав: Пшеничний Н.В., ПЗПІ-24-1

USE master;
GO
CREATE DATABASE Shop;
GO
USE Shop;
GO

/* ===== Створення таблиць ===== */
CREATE TABLE Departments(
    DEPT_ID DECIMAL(4,0) IDENTITY(1,1) NOT NULL,
    NAME    NVARCHAR(20) NULL,
    INFO    NVARCHAR(60) NULL
);
ALTER TABLE Departments ADD CONSTRAINT pk_DEPT_ID PRIMARY KEY CLUSTERED (DEPT_ID);
ALTER TABLE Departments ADD CONSTRAINT df_INFO DEFAULT (NULL) FOR INFO;
GO

CREATE TABLE Workers(
    WORKERS_ID  INT NOT NULL CONSTRAINT pk_WORKERS_ID PRIMARY KEY,
    NAME        NVARCHAR(20) NULL,
    ADDRESS     NVARCHAR(40) NULL,
    DEPT_ID     DECIMAL(4,0) NULL CONSTRAINT fk_Workers_Dept REFERENCES Departments(DEPT_ID),
    INFORMATION NVARCHAR(20) NULL
);
GO

CREATE TABLE Goods(
    GOOD_ID     INT NOT NULL CONSTRAINT pk_GOOD_ID PRIMARY KEY,
    NAME        NVARCHAR(20) NULL,
    PRICE       FLOAT NULL,
    QUANTITY    INT NULL,
    PRODUCER    NVARCHAR(20) NULL,
    DEPT_ID     DECIMAL(4,0) NULL CONSTRAINT fk_Goods_Dept REFERENCES Departments(DEPT_ID),
    DESCRIPTION NVARCHAR(50) NULL
);
GO

CREATE TABLE Sales(
    SALE_ID   INT IDENTITY(1,1) NOT NULL CONSTRAINT pk_SALE_ID PRIMARY KEY,
    CHECK_NO  INT NOT NULL,
    GOOD_ID   INT NOT NULL CONSTRAINT fk_Sales_Goods REFERENCES Goods(GOOD_ID),
    DATE_SALE DATE NOT NULL,
    QUANTITY  INT NULL
);
GO

/* ===== Тестові дані ===== */
INSERT INTO Departments (NAME, INFO) VALUES
 (N'Продукти', NULL), (N'Побутова хімія', NULL), (N'Електроніка', NULL),
 (N'Одяг', NULL), (N'Іграшки', NULL);

INSERT INTO Workers VALUES
 (1, N'Іванов',   N'Харків, вул. Сумська 10',  1, N'Manager'),
 (2, N'Петренко', N'Харків, пр. Науки 14',     1, N'Продавець'),
 (3, N'Сидоренко',N'Київ, вул. Хрещатик 5',    2, N'Manager'),
 (4, N'Коваль',   N'Полтава, вул. Миру 3',     3, N'Manager'),
 (5, N'Мельник',  N'Харків, вул. Пушкінська 7',4, N'Продавець'),
 (6, N'Бондар',   N'Суми, вул. Соборна 1',     5, N'Manager');

INSERT INTO Goods VALUES
 (1, N'Молоко',     35.5,  100, N'Галичина', 1, NULL),
 (2, N'Кефір',      32.0,   80, N'Галичина', 1, NULL),
 (3, N'Хліб',       25.0,  150, N'Кулиничі', 1, NULL),
 (4, N'Мило',       20.0,  200, N'Ушастик',  2, NULL),
 (5, N'Порошок',   150.0,   60, N'Persil',   2, NULL),
 (6, N'Навушники', 899.0,   25, N'Sony',     3, NULL),
 (7, N'Телевізор',15999.0,   5, N'Sony',     3, NULL),
 (8, N'Смартфон', 12999.0,  10, N'Samsung',  3, NULL),
 (9, N'Футболка',  350.0,   40, N'Mavka',    4, NULL),
 (10,N'Конструктор',1200.0, 15, N'Lego',     5, NULL);

INSERT INTO Sales (CHECK_NO, GOOD_ID, DATE_SALE, QUANTITY) VALUES
 (1, 1, '2026-10-01', 5),
 (1, 3, '2026-10-01', 2),
 (2, 1, '2026-10-02', 8),
 (3, 1, '2026-10-03', 8),
 (3, 6, '2026-10-03', 1),
 (4, 7, '2026-10-04', 1),
 (5, 4, '2026-10-05', 10),
 (6, 9, '2026-10-05', 3);
GO

/* ===== 1.3.1 Вбудовані функції ===== */
-- 1.3.1.1 UPPER
SELECT UPPER(NAME) AS UPPER_NAME FROM Goods;
-- 1.3.1.2 CONVERT
SELECT CONVERT(CHAR(10), GETDATE(), 101) AS CURRENT_DATE_101;
GO

/* ===== 1.3.2 Збережені процедури ===== */
-- 1.3.2.1 Додавання нового відділу
CREATE PROCEDURE usp_insert_depd
    @new_name NVARCHAR(20),
    @new_info NVARCHAR(60)
AS
BEGIN
    INSERT INTO Departments (NAME, INFO) VALUES (@new_name, @new_info);
END
GO
EXEC usp_insert_depd N'Спорт', N'Спортивні товари';
SELECT * FROM Departments;
GO

-- 1.3.2.2 Купівля товару (занесення продажу)
IF OBJECT_ID(N'dbo.usr_ins_sale', N'P') IS NOT NULL DROP PROCEDURE dbo.usr_ins_sale;
GO
CREATE PROCEDURE usr_ins_sale
    @GoodId   INT,
    @Check_no INT,
    @Quantity SMALLINT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Goods WHERE GOOD_ID = @GoodId)
    BEGIN
        PRINT N'There is no product with number #' + CAST(@GoodId AS VARCHAR(10));
        RETURN 0;
    END
    IF EXISTS (SELECT 1 FROM Sales WHERE GOOD_ID = @GoodId AND CHECK_NO = @Check_no)
    BEGIN
        UPDATE Sales SET QUANTITY = QUANTITY + @Quantity
        WHERE GOOD_ID = @GoodId AND CHECK_NO = @Check_no;
        PRINT N'Check_no #' + CAST(@Check_no AS VARCHAR(10)) + N', Good #' + CAST(@GoodId AS VARCHAR(10)) + N' updated';
    END
    ELSE
    BEGIN
        INSERT INTO Sales (CHECK_NO, GOOD_ID, QUANTITY, DATE_SALE)
        VALUES (@Check_no, @GoodId, @Quantity, GETDATE());
        PRINT N'Sale added: Check_no #' + CAST(@Check_no AS VARCHAR(10));
    END
    RETURN 1;
END
GO
EXEC usr_ins_sale 2, 7, 3;    -- новий продаж
EXEC usr_ins_sale 99, 7, 1;   -- неіснуючий товар
SELECT * FROM Sales;
GO

/* ===== 1.3.3 Функції користувача ===== */
-- 1.3.3.1 Кількість товарів з ціною менше середньої
CREATE FUNCTION LESS_THAN_AVG()
RETURNS INT
AS
BEGIN
    DECLARE @ROW_COUNT INT;
    SET @ROW_COUNT = (SELECT COUNT(*) FROM Goods
                      WHERE PRICE < (SELECT AVG(PRICE) FROM Goods));
    RETURN @ROW_COUNT;
END
GO
SELECT dbo.LESS_THAN_AVG() AS LESS_THAN_AVG;
GO

-- 1.3.3.2 Кількість товарів, дешевших за задану ціну
CREATE FUNCTION count_goods(@new_price MONEY)
RETURNS INT
AS
BEGIN
    DECLARE @temp_count INT;
    SET @temp_count = (SELECT COUNT(*) FROM Goods WHERE PRICE < @new_price);
    RETURN @temp_count;
END
GO
SELECT dbo.count_goods(100.0) AS COUNT_GOODS;
GO

/* ===== 1.3.4 Індивідуальне завдання №4 =====
   Функція за назвою товару повертає дані щодо найбільшого замовлення цього товару
   (якщо таких декілька - всі). За відсутністю товару або замовлень -
   «Відсутні замовлення товару «назва товару»». */
CREATE FUNCTION fn_max_order(@good_name NVARCHAR(20))
RETURNS @res TABLE(
    SALE_ID   INT,
    CHECK_NO  INT,
    GOOD_NAME NVARCHAR(20),
    DATE_SALE DATE,
    QUANTITY  INT,
    MESSAGE   NVARCHAR(100)
)
AS
BEGIN
    INSERT INTO @res
    SELECT s.SALE_ID, s.CHECK_NO, g.NAME, s.DATE_SALE, s.QUANTITY, NULL
    FROM Sales s JOIN Goods g ON g.GOOD_ID = s.GOOD_ID
    WHERE g.NAME = @good_name
      AND s.QUANTITY = (SELECT MAX(s2.QUANTITY)
                        FROM Sales s2 JOIN Goods g2 ON g2.GOOD_ID = s2.GOOD_ID
                        WHERE g2.NAME = @good_name);
    IF NOT EXISTS (SELECT 1 FROM @res)
        INSERT INTO @res (MESSAGE)
        VALUES (N'Відсутні замовлення товару «' + ISNULL(@good_name, N'') + N'»');
    RETURN;
END
GO
SELECT * FROM dbo.fn_max_order(N'Молоко');     -- два замовлення по 8 шт.
SELECT * FROM dbo.fn_max_order(N'Телевізор');  -- одне замовлення
SELECT * FROM dbo.fn_max_order(N'Кефір');      -- лише продаж із 1.3.2.2
SELECT * FROM dbo.fn_max_order(N'Футбол');     -- товару не існує
SELECT * FROM dbo.fn_max_order(N'Порошок');    -- товар є, замовлень немає
GO

/* ===== 1.3.4 Індивідуальне завдання №13 =====
   Процедура для заданого відділу в полі Info записує поточну дату та назву
   виробника, у якого найбільше різних товарів у цьому відділі
   (якщо таких декілька - будь-якого з них). */
CREATE PROCEDURE usp_dept_top_producer
    @dept_id DECIMAL(4,0)
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM Departments WHERE DEPT_ID = @dept_id)
    BEGIN
        PRINT N'Відділ №' + CAST(@dept_id AS NVARCHAR(10)) + N' не існує';
        RETURN 0;
    END
    DECLARE @producer NVARCHAR(20);
    SELECT TOP (1) @producer = PRODUCER
    FROM Goods
    WHERE DEPT_ID = @dept_id
    GROUP BY PRODUCER
    ORDER BY COUNT(DISTINCT NAME) DESC, PRODUCER;
    IF @producer IS NULL
    BEGIN
        PRINT N'У відділі №' + CAST(@dept_id AS NVARCHAR(10)) + N' немає товарів';
        RETURN 0;
    END
    UPDATE Departments
    SET INFO = CONVERT(NVARCHAR(10), GETDATE(), 104) + N' ' + @producer
    WHERE DEPT_ID = @dept_id;
    PRINT N'Відділ №' + CAST(@dept_id AS NVARCHAR(10)) + N': ' + @producer;
    RETURN 1;
END
GO
EXEC usp_dept_top_producer 1;   -- Галичина (2 різні товари)
EXEC usp_dept_top_producer 3;   -- Sony (2 різні товари)
EXEC usp_dept_top_producer 6;   -- відділ без товарів
EXEC usp_dept_top_producer 99;  -- неіснуючий відділ
SELECT * FROM Departments;
GO
