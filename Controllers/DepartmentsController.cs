using Microsoft.AspNetCore.Mvc;
using ShopApi.Data;
using static ShopApi.Data.Db;

namespace ShopApi.Controllers;

[ApiController]
[Route("api/departments")]
public class DepartmentsController(Db db) : ControllerBase
{
    /// <summary>Список відділів.</summary>
    [HttpGet]
    public async Task<IActionResult> GetAll()
        => Ok(await db.QueryAsync("SELECT DEPT_ID, NAME, INFO FROM Departments ORDER BY DEPT_ID"));

    /// <summary>Відділ разом з його товарами та співробітниками.</summary>
    [HttpGet("{id:int}")]
    public async Task<IActionResult> GetById(int id)
    {
        var dept = await db.QueryAsync("SELECT DEPT_ID, NAME, INFO FROM Departments WHERE DEPT_ID = @id", P("@id", id));
        if (dept.Count == 0) return NotFound(new { message = $"Відділ #{id} не знайдено" });
        var goods = await db.QueryAsync(
            "SELECT GOOD_ID, NAME, PRICE, QUANTITY, PRODUCER FROM Goods WHERE DEPT_ID = @id ORDER BY GOOD_ID", P("@id", id));
        var workers = await db.QueryAsync(
            "SELECT WORKERS_ID, NAME, ADDRESS, INFORMATION FROM Workers WHERE DEPT_ID = @id", P("@id", id));
        return Ok(new { department = dept[0], goods, workers });
    }

    /// <summary>Процедура usp_insert_depd: додати новий відділ.</summary>
    [HttpPost]
    public async Task<IActionResult> Create([FromBody] DepartmentRequest req)
    {
        await db.ProcAsync("usp_insert_depd", P("@new_name", req.Name), P("@new_info", req.Info));
        var created = await db.QueryAsync("SELECT TOP 1 DEPT_ID, NAME, INFO FROM Departments ORDER BY DEPT_ID DESC");
        return Ok(created[0]);
    }

    /// <summary>Процедура usp_dept_top_producer: записати в Info дату та виробника з найбільшою кількістю різних товарів.</summary>
    [HttpPost("{id:int}/top-producer")]
    public async Task<IActionResult> TopProducer(int id)
    {
        var r = await db.ProcAsync("usp_dept_top_producer", P("@dept_id", id));
        if (r.ReturnValue == 0) return BadRequest(new { message = string.Join("; ", r.Messages) });
        var dept = await db.QueryAsync("SELECT DEPT_ID, NAME, INFO FROM Departments WHERE DEPT_ID = @id", P("@id", id));
        return Ok(new { department = dept[0], messages = r.Messages });
    }

    public record DepartmentRequest(string Name, string? Info);
}
