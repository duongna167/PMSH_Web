using System;
using System.Collections.Generic;
using System.Data;
using Microsoft.Data.SqlClient;

namespace Cashiering.Commons.Helpers
{
    public static class PostingJournalRoomFilter
    {
        public const int MaxInputLength = 2000;
        public const int MaxRooms = 100;
        public const string ValidationMessage =
            "List Of Room must contain up to 100 comma-separated room numbers, each containing 1 to 10 digits.";

        public static bool TryNormalize(string? input, out string normalized)
        {
            normalized = string.Empty;
            if (input != null && input.Length > MaxInputLength) return false;
            if (string.IsNullOrWhiteSpace(input)) return true;

            var values = input.Split(',');
            if (values.Length > MaxRooms) return false;

            var rooms = new List<string>();
            var seen = new HashSet<string>(StringComparer.Ordinal);
            foreach (var value in values)
            {
                var room = value.Trim();
                if (room.Length < 1 || room.Length > 10) return false;
                foreach (var character in room)
                {
                    if (character < '0' || character > '9') return false;
                }
                if (seen.Add(room)) rooms.Add(room);
            }

            normalized = string.Join(",", rooms);
            return true;
        }

        public static SqlParameter CreateParameter(string? input)
        {
            if (!TryNormalize(input, out var normalized))
                throw new ArgumentException(ValidationMessage, nameof(input));

            return new SqlParameter("@RoomNoList", SqlDbType.NVarChar, MaxInputLength)
            {
                Value = normalized
            };
        }
    }
}
