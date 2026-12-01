using Microsoft.AspNetCore.Mvc;
using ShopApi.Data;
using static ShopApi.Data.Db;

namespace ShopApi.Controllers;

[ApiController]
[Route("api/goods")]
public class GoodsController(Db db) : ControllerBase
{
    /// <summary>Список усіх товарів з назвою відділу.</summary>
    [HttpGet]
    public async Task<IActionResult> GetAll() => Ok(await db.QueryAsync(
        @"SELECT g.GOOD_ID, g.NAME, g.PRICE, g.QUANTITY, g.PRODUCER, d.NAME AS DEPARTMENT, g.DESCRIPTION
          FROM Goods g LEFT JOIN Departments d ON d.DEPT_ID = g.DEPT_ID ORDER BY g.GOOD_ID"));

    /// <summary>Докладна інформація про товар та всі його продажі (пов'язані таблиці Goods, Departments, Sales).</summary>
    [HttpGet("{id:int}")]
    public async Task<IActionResult> GetById(int id)
    {
        var good = await db.QueryAsync(
            @"SELECT g.GOOD_ID, g.NAME, g.PRICE, g.QUANTITY, g.PRODUCER, g.DESCRIPTION,
                     d.DEPT_ID, d.NAME AS DEPARTMENT
              FROM Goods g LEFT JOIN Departments d ON d.DEPT_ID = g.DEPT_ID WHERE g.GOOD_ID = @id", P("@id", id));
        if (good.Count == 0) return NotFound(new { message = $"Товар #{id} не знайдено" });

        var sales = await db.QueryAsync(
            "SELECT SALE_ID, CHECK_NO, DATE_SALE, QUANTITY FROM Sales WHERE GOOD_ID = @id ORDER BY DATE_SALE", P("@id", id));
        return Ok(new { good = good[0], sales });
    }

    /// <summary>Скалярна функція LESS_THAN_AVG: кількість товарів з ціною менше середньої.</summary>
    [HttpGet("less-than-avg")]
    public async Task<IActionResult> LessThanAvg()
    {
        var r = await db.QueryAsync("SELECT dbo.LESS_THAN_AVG() AS result");
        return Ok(new { lessThanAvg = r[0]["result"] });
    }

    /// <summary>Скалярна функція count_goods: кількість товарів, дешевших за задану ціну.</summary>
    [HttpGet("count-cheaper")]
    public async Task<IActionResult> CountCheaper([FromQuery] decimal price)
    {
        var r = await db.QueryAsync("SELECT dbo.count_goods(@price) AS result", P("@price", price));
        return Ok(new { price, count = r[0]["result"] });
    }

    /// <summary>Таблична функція fn_max_order: найбільші замовлення товару за назвою.</summary>
    [HttpGet("max-order")]
    public async Task<IActionResult> MaxOrder([FromQuery] string name)
        => Ok(await db.QueryAsync("SELECT * FROM dbo.fn_max_order(@name)", P("@name", name)));

    /// <summary>Змінити кількість товару. Тригер tr_KeepLastGood не дає обнулити останній товар відділу.</summary>
    [HttpPut("{id:int}/quantity")]
    public async Task<IActionResult> SetQuantity(int id, [FromQuery] int quantity)
    {
        var r = await db.QueryAsync(
            "UPDATE Goods SET QUANTITY = @q WHERE GOOD_ID = @id; SELECT @@ROWCOUNT AS cnt",
            P("@q", quantity), P("@id", id));
        if (Convert.ToInt32(r[0]["cnt"]) == 0) return NotFound(new { message = $"Товар #{id} не знайдено" });
        return Ok(new { message = $"Кількість товару #{id} змінено на {quantity}" });
    }

    /// <summary>Процедура usp_reduce_price: знизити ціну товарів, проданих на суму більше minSum.
    /// Відсоток має бути від 1 до 50, інакше процедура генерує помилку (RAISERROR).</summary>
    [HttpPost("reduce-price")]
    public async Task<IActionResult> ReducePrice([FromBody] ReducePriceRequest req)
    {
        var r = await db.ProcAsync("usp_reduce_price", P("@percent", req.Percent), P("@min_sum", req.MinSum));
        return Ok(new { changed = r.Rows, messages = r.Messages });
    }

    public record ReducePriceRequest(int Percent, double MinSum);
}
