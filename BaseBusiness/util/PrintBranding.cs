using System.Data;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Configuration;

namespace BaseBusiness.util;

/// <summary>Shared print identity; no database schema or configuration rows are written.</summary>
public sealed class PrintBranding
{
    public int PropertyId { get; init; }
    public string Name { get; init; } = "";
    public string Address { get; init; } = "";
    public string Telephone { get; init; } = "";
    public string Fax { get; init; } = "";
    public string Website { get; init; } = "";
    public string Email { get; init; } = "";

    public static string LogoPath(string webRoot) => Path.Combine(webRoot, "images", "print-logo.png");

    public string[] ContactLines() => new[]
    {
        Address.Length == 0 ? "" : "Address: " + Address,
        string.Join("    ", new[] { Telephone.Length == 0 ? "" : "Telephone: " + Telephone, Fax.Length == 0 ? "" : "Fax: " + Fax }.Where(s => s.Length > 0)),
        Website.Length == 0 ? "" : "Website: " + Website,
        Email.Length == 0 ? "" : "Email: " + Email
    }.Where(s => s.Length > 0).ToArray();

    public static PrintBranding Load(IConfiguration configuration)
    {
        using var connection = new SqlConnection(configuration.GetConnectionString("DefaultConnection"));
        connection.Open();
        using var command = connection.CreateCommand();
        command.CommandText = "SELECT ID, PropertyName, Address, Telephone, Fax, Website, Email, DatabaseName FROM dbo.Property WHERE Inactive = 0";
        using var reader = command.ExecuteReader();
        var table = new DataTable();
        table.Load(reader);
        int.TryParse(configuration["PrintBranding:PropertyId"], out int configuredId);
        return Select(table, connection.Database, configuredId);
    }

    public static PrintBranding Select(DataTable table, string database, int configuredId = 0)
    {
        string Value(DataRow row, string column) => Convert.ToString(row[column])?.Trim() ?? "";
        var rows = table.AsEnumerable().ToArray();
        var matches = configuredId > 0
            ? rows.Where(r => Convert.ToInt32(r["ID"]) == configuredId).ToArray()
            : rows.Where(r => string.Equals(Value(r, "DatabaseName"), database, StringComparison.OrdinalIgnoreCase)).ToArray();
        if (configuredId == 0 && matches.Length == 0 && rows.Length == 1) matches = rows;
        if (matches.Length != 1)
            throw new InvalidOperationException("Cannot identify the print Property. Match its Database Name to the current database, or set PrintBranding:PropertyId in appsettings.");
        var row = matches[0];
        return new PrintBranding
        {
            PropertyId = Convert.ToInt32(row["ID"]), Name = Value(row, "PropertyName"),
            Address = Value(row, "Address"), Telephone = Value(row, "Telephone"), Fax = Value(row, "Fax"),
            Website = Value(row, "Website"), Email = Value(row, "Email")
        };
    }
}
