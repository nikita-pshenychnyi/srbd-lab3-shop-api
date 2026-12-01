using System.Data;
using Microsoft.Data.SqlClient;

namespace ShopApi.Data;

/// <summary>Простий доступ до БД Shop через ADO.NET (Microsoft.Data.SqlClient).</summary>
public class Db(IConfiguration config)
{
    private readonly string _cs = config.GetConnectionString("Shop")
        ?? throw new InvalidOperationException("Не задано рядок підключення Shop");

    /// <summary>Результат виконання: рядки та повідомлення PRINT з сервера.</summary>
    public record Result(List<Dictionary<string, object?>> Rows, List<string> Messages, int ReturnValue);

    /// <summary>Виконати SQL-запит з параметрами і повернути рядки.</summary>
    public async Task<List<Dictionary<string, object?>>> QueryAsync(string sql, params SqlParameter[] parameters)
        => (await ExecuteAsync(sql, CommandType.Text, parameters)).Rows;

    /// <summary>Виконати збережену процедуру.</summary>
    public Task<Result> ProcAsync(string name, params SqlParameter[] parameters)
        => ExecuteAsync(name, CommandType.StoredProcedure, parameters);

    private async Task<Result> ExecuteAsync(string text, CommandType type, SqlParameter[] parameters)
    {
        var messages = new List<string>();
        await using var conn = new SqlConnection(_cs);
        // повідомлення PRINT з процедур
        conn.InfoMessage += (_, e) => messages.AddRange(e.Errors.Cast<SqlError>().Select(x => x.Message));
        await conn.OpenAsync();

        await using var cmd = new SqlCommand(text, conn) { CommandType = type };
        cmd.Parameters.AddRange(parameters);
        var ret = new SqlParameter("@RETURN_VALUE", SqlDbType.Int) { Direction = ParameterDirection.ReturnValue };
        if (type == CommandType.StoredProcedure) cmd.Parameters.Add(ret);

        var rows = new List<Dictionary<string, object?>>();
        await using (var reader = await cmd.ExecuteReaderAsync())
        {
            do
            {
                while (await reader.ReadAsync())
                {
                    var row = new Dictionary<string, object?>();
                    for (var i = 0; i < reader.FieldCount; i++)
                        row[reader.GetName(i)] = reader.IsDBNull(i) ? null : reader.GetValue(i);
                    rows.Add(row);
                }
            } while (await reader.NextResultAsync());
        }
        return new Result(rows, messages, ret.Value is int v ? v : 0);
    }

    public static SqlParameter P(string name, object? value) => new(name, value ?? DBNull.Value);
}
