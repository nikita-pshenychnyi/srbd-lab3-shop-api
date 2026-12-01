using Microsoft.AspNetCore.Mvc;
using ShopApi.Data;
using static ShopApi.Data.Db;

namespace ShopApi.Controllers;

[ApiController]
[Route("api/sales")]
public class SalesController(Db db) : ControllerBase
{
    /// <summary>Список продажів з назвами товарів.</summary>
    [HttpGet]
    public async Task<IActionResult> GetAll() => Ok(await db.QueryAsync(
        @"SELECT s.SALE_ID, s.CHECK_NO, s.GOOD_ID, g.NAME AS GOOD, s.DATE_SALE, s.QUANTITY
          FROM Sales s JOIN Goods g ON g.GOOD_ID = s.GOOD_ID ORDER BY s.SALE_ID"));

    /// <summary>Процедура usr_ins_sale: купівля товару (додавання продажу).</summary>
    [HttpPost]
    public async Task<IActionResult> Create([FromBody] SaleRequest req)
    {
        var r = await db.ProcAsync("usr_ins_sale",
            P("@GoodId", req.GoodId), P("@Check_no", req.CheckNo), P("@Quantity", req.Quantity));
        // процедура повертає 0, якщо товару не існує
        if (r.ReturnValue == 0) return BadRequest(new { message = string.Join("; ", r.Messages) });
        var sale = await db.QueryAsync(
            "SELECT SALE_ID, CHECK_NO, GOOD_ID, DATE_SALE, QUANTITY FROM Sales WHERE GOOD_ID = @g AND CHECK_NO = @c",
            P("@g", req.GoodId), P("@c", req.CheckNo));
        return Ok(new { sale = sale.FirstOrDefault(), messages = r.Messages });
    }

    public record SaleRequest(int GoodId, int CheckNo, short Quantity);
}
