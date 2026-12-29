using System.Collections.Generic;
using System.Data;

namespace Miscellaneous.Services.Interfaces
{
    public class MealSwipeGuest
    {
        public int ReservationId { get; set; }
        public string Name { get; set; }
        public string RoomNo { get; set; }
        public string CardId { get; set; }
        public string Arrival { get; set; }
        public string Departure { get; set; }
        public string Breakfast { get; set; }
        public string Lunch { get; set; }
        public string Dinner { get; set; }
        public bool UsedBreakfast { get; set; }
        public bool UsedLunch { get; set; }
        public bool UsedDinner { get; set; }
        public bool CheckedOut { get; set; }
        public List<string> Photos { get; } = new();
    }

    public class MealSwipeResult
    {
        public bool Success { get; set; }
        public string Status { get; set; }
        public string Message { get; set; }
        public string ShiftName { get; set; }
        public string Time { get; set; }
        public MealSwipeGuest Guest { get; set; }
    }

    public interface IMealService
    {
        MealSwipeResult UseMeal(string cardId);
        DataTable ReportCustom(System.DateTime fromDate, System.DateTime toDate);
        IReadOnlyList<(int Id, string Name)> Properties();
        IReadOnlyList<(int Id, string Name)> MealConfigs();
        bool TrySetMealConfig(int id);
    }
}
