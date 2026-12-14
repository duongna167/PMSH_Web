using System.Globalization;
using System.Text;

namespace PmsCardReaderAgent;

public sealed class DecimalCardParser
{
    private readonly StringBuilder _buffer = new();

    public IEnumerable<(string CardNumber, string Raw)> Append(string chunk)
    {
        foreach (var character in chunk)
        {
            if (character is '\r' or '\n')
            {
                var frame = _buffer.ToString();
                _buffer.Clear();
                if (TryParse(frame, out var cardNumber, out var raw))
                    yield return (cardNumber, raw);
                continue;
            }

            if (char.IsLetterOrDigit(character) || character is ',' or ' ' or '_')
                _buffer.Append(character);
        }
    }

    public static bool TryParse(string frame, out string cardNumber, out string raw)
    {
        cardNumber = string.Empty;
        raw = frame.Trim();
        var decimalValue = raw.Contains(',') ? raw.Split(',').LastOrDefault() ?? string.Empty : raw;
        decimalValue = decimalValue.Replace(" ", string.Empty).Replace("_", string.Empty).Replace(",", string.Empty);

        if (!long.TryParse(decimalValue, NumberStyles.None, CultureInfo.InvariantCulture, out var value) || value < 0)
            return false;

        var hexSerial = value.ToString("X", CultureInfo.InvariantCulture).PadLeft(8, '0');
        if (hexSerial.Length < 8) return false;

        // Giữ nguyên thuật toán ReadCardData_Decimal của WinForms.
        hexSerial = hexSerial.Substring(2, 6);
        var facility = int.Parse(hexSerial.Substring(0, 2), NumberStyles.HexNumber).ToString("D3");
        var serial = int.Parse(hexSerial.Substring(2, 4), NumberStyles.HexNumber).ToString("D5");
        cardNumber = facility + serial;
        return cardNumber.Length == 8;
    }
}
