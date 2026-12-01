-- Лабораторна робота №2. Створення та робота з тригерами об'єктів та подій
-- Номер у списку 14, завдання: 14 mod 6 = 2
-- Виконав: Пшеничний Н.В., ПЗПІ-24-1

USE Shop;
GO

/* ===== 1. Аудит за допомогою тригерів (2.3.1) ===== */
IF OBJECT_ID(N'dbo.SalesLogs') IS NULL
CREATE TABLE dbo.SalesLogs
(
    Id         INT NOT NULL IDENTITY(1,1),
    SaleId     INT NOT NULL,
    ModifyDate DATETIME NOT NULL,
    CONSTRAINT PK_SALELOGS PRIMARY KEY (Id)
);
GO
-- У прикладі з методички використано VALUES((SELECT SalesId FROM inserted), ...),
-- що дає помилку при зміні декількох рядків. Тут використано INSERT ... SELECT.
CREATE OR ALTER TRIGGER tr_SalesLoging
ON dbo.Sales
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT dbo.SalesLogs (SaleId, ModifyDate)
    SELECT SALE_ID, GETDATE() FROM inserted;
END
GO

/* ===== 2. Перевірка тригера аудиту ===== */
BEGIN TRANSACTION;
UPDATE dbo.Sales SET CHECK_NO = 12345 WHERE SALE_ID = 2;      -- один рядок
UPDATE dbo.Sales SET QUANTITY = QUANTITY WHERE CHECK_NO = 3;   -- два рядки
SELECT * FROM dbo.SalesLogs;
ROLLBACK TRANSACTION;
GO

/* ===== 3. Тригер захисту від додавання товарів у вихідні (2.3.2) =====
   Тригер доповнено логуванням спроб зміни даних у неробочий час.
   Для перевірки без зміни системного годинника дату можна підставити через
   SESSION_CONTEXT(N'test_date'); якщо вона не задана, береться GETDATE(). */
IF OBJECT_ID(N'dbo.GoodsAccessLogs') IS NULL
CREATE TABLE dbo.GoodsAccessLogs
(
    Id          INT NOT NULL IDENTITY(1,1) PRIMARY KEY,
    AttemptDate DATETIME NOT NULL,
    UserName    NVARCHAR(128) NOT NULL,
    Info        NVARCHAR(200) NULL
);
GO
CREATE OR ALTER TRIGGER createOrdersTrigger
ON dbo.Goods
INSTEAD OF INSERT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @now DATETIME = ISNULL(CAST(SESSION_CONTEXT(N'test_date') AS DATETIME), GETDATE());
    -- (день тижня + @@DATEFIRST) % 7: 0 - субота, 1 - неділя (не залежить від налаштування DATEFIRST)
    IF (DATEPART(dw, @now) + @@DATEFIRST) % 7 IN (0, 1)
    BEGIN
        INSERT INTO dbo.GoodsAccessLogs (AttemptDate, UserName, Info)
        SELECT @now, SUSER_SNAME(), N'Спроба додати товар «' + ISNULL(NAME, N'') + N'» у вихідний день'
        FROM inserted;
        RAISERROR (N'You cannot modify orders at Saturday or Sunday', 16, 1);
    END
    ELSE
        INSERT INTO dbo.Goods (GOOD_ID, NAME, PRICE, QUANTITY, PRODUCER, DEPT_ID, DESCRIPTION)
        SELECT GOOD_ID, NAME, PRICE, QUANTITY, PRODUCER, DEPT_ID, DESCRIPTION FROM inserted;
END
GO

/* ===== 4. Перевірка тригера вихідних ===== */
-- Робочий день (поточна дата - четвер): товар додається
BEGIN TRANSACTION;
INSERT INTO dbo.Goods (GOOD_ID, NAME, PRICE, QUANTITY, DEPT_ID) VALUES (11, N'New Good', 10, 5, 6);
SELECT GOOD_ID, NAME, PRICE, QUANTITY, DEPT_ID FROM dbo.Goods WHERE GOOD_ID = 11;
ROLLBACK TRANSACTION;
GO
-- Вихідний день (субота 21.11.2026): додавання заборонене, спроба логується
EXEC sp_set_session_context N'test_date', '2026-11-21 12:00';
INSERT INTO dbo.Goods (GOOD_ID, NAME, PRICE, QUANTITY, DEPT_ID) VALUES (11, N'New Good', 10, 5, 6);
GO
EXEC sp_set_session_context N'test_date', NULL;
SELECT COUNT(*) AS GOOD_11_EXISTS FROM dbo.Goods WHERE GOOD_ID = 11;
SELECT * FROM dbo.GoodsAccessLogs;
GO

/* ===== 5. Перегляд інформації про тригери (2.3.3) ===== */
SELECT S2.[name] TableName, S1.[name] TriggerName,
       CASE WHEN S2.deltrig = S1.id THEN 'Delete'
            WHEN S2.instrig = S1.id THEN 'Insert'
            WHEN S2.updtrig = S1.id THEN 'Update'
       END 'TriggerType', 'S1', S1.*, 'S2', S2.*
FROM sysobjects S1 JOIN sysobjects S2 ON S1.parent_obj = S2.[id]
WHERE S1.xtype = 'TR';
-- Те саме через сучасні системні представлення
SELECT OBJECT_NAME(t.parent_id) AS TableName, t.name AS TriggerName,
       t.is_instead_of_trigger, te.type_desc AS EventType
FROM sys.triggers t JOIN sys.trigger_events te ON te.object_id = t.object_id
ORDER BY TableName, TriggerName;
GO

/* ===== 6. Завдання №2 =====
   Тригер, за допомогою якого можна залишати хоча б один товар для заданого
   відділу: зменшити кількість товарів до 0 не можна, якщо у цьому відділі
   відсутні інші товари; також заборонено видаляти інформацію про останній товар.
   Тригер обробляє зміну декількох рядків однією командою. */
CREATE OR ALTER TRIGGER tr_KeepLastGood
ON dbo.Goods
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    -- для UPDATE перевіряємо лише зміну кількості або відділу
    IF EXISTS (SELECT 1 FROM inserted) AND NOT (UPDATE(QUANTITY) OR UPDATE(DEPT_ID))
        RETURN;

    DECLARE @dept NVARCHAR(200);
    SELECT @dept = STRING_AGG(CAST(dd.NAME AS NVARCHAR(20)), N', ')
    FROM (SELECT DISTINCT DEPT_ID FROM deleted WHERE DEPT_ID IS NOT NULL) d
    JOIN dbo.Departments dd ON dd.DEPT_ID = d.DEPT_ID
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Goods g
                      WHERE g.DEPT_ID = d.DEPT_ID AND g.QUANTITY > 0);

    IF @dept IS NOT NULL
    BEGIN
        RAISERROR (N'У відділі «%s» має залишитися хоча б один товар', 16, 1, @dept);
        ROLLBACK TRANSACTION;
    END
END
GO

/* ===== 7. Перевірка тригера завдання №2 ===== */
-- Товари по відділах
SELECT d.DEPT_ID, d.NAME AS DEPT, g.GOOD_ID, g.NAME, g.QUANTITY
FROM Departments d LEFT JOIN Goods g ON g.DEPT_ID = d.DEPT_ID ORDER BY d.DEPT_ID, g.GOOD_ID;
GO
-- а) у відділі «Продукти» є інші товари - кількість молока можна зробити 0
BEGIN TRANSACTION;
UPDATE Goods SET QUANTITY = 0 WHERE GOOD_ID = 1;
SELECT GOOD_ID, NAME, QUANTITY FROM Goods WHERE DEPT_ID = 1;
ROLLBACK TRANSACTION;
GO
-- б) футболка - єдиний товар відділу «Одяг»: обнулити кількість не можна
UPDATE Goods SET QUANTITY = 0 WHERE GOOD_ID = 9;
GO
-- в) декілька рядків: обнулити всі товари відділу «Продукти» не можна
UPDATE Goods SET QUANTITY = 0 WHERE DEPT_ID = 1;
GO
-- г) видалити останній товар відділу «Іграшки» не можна
DELETE FROM Goods WHERE GOOD_ID = 10;
GO
-- д) видалити товар, коли у відділі лишаються інші, можна
BEGIN TRANSACTION;
DELETE FROM Goods WHERE GOOD_ID = 5;
SELECT GOOD_ID, NAME, QUANTITY FROM Goods WHERE DEPT_ID = 2;
ROLLBACK TRANSACTION;
GO
-- Перевірка, що дані не змінились
SELECT GOOD_ID, NAME, QUANTITY, DEPT_ID FROM Goods ORDER BY GOOD_ID;
GO
