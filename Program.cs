using System.Reflection;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.Data.SqlClient;
using ShopApi.Data;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddSingleton<Db>();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen(o =>
{
    o.SwaggerDoc("v1", new() { Title = "Shop REST API", Version = "v1",
        Description = "Лабораторна робота №3 з дисципліни «Серверні рішення баз даних» (БД Shop)" });
    o.IncludeXmlComments(Path.Combine(AppContext.BaseDirectory, $"{Assembly.GetExecutingAssembly().GetName().Name}.xml"));
});

var app = builder.Build();

// Оброблення виключних ситуацій, згенерованих на боці SQL Server
app.UseExceptionHandler(handler => handler.Run(async context =>
{
    var ex = context.Features.Get<IExceptionHandlerFeature>()?.Error;
    if (ex is SqlException sql)
    {
        // користувацькі помилки (RAISERROR / THROW) мають номер 50000 і вище
        var userError = sql.Errors.Cast<SqlError>().FirstOrDefault(e => e.Number >= 50000);
        context.Response.StatusCode = userError != null ? StatusCodes.Status400BadRequest : StatusCodes.Status500InternalServerError;
        await context.Response.WriteAsJsonAsync(new
        {
            error = userError != null ? "Помилка, згенерована в підпрограмі БД" : "Помилка SQL Server",
            message = (userError ?? sql.Errors[0]).Message,
            sqlErrorNumber = (userError ?? sql.Errors[0]).Number,
            procedure = (userError ?? sql.Errors[0]).Procedure
        });
        return;
    }
    context.Response.StatusCode = StatusCodes.Status500InternalServerError;
    await context.Response.WriteAsJsonAsync(new { error = "Внутрішня помилка сервера", message = ex?.Message });
}));

app.UseSwagger();
app.UseSwaggerUI();
app.MapGet("/", () => Results.Redirect("/swagger")).ExcludeFromDescription();
app.MapControllers();

app.Run();
