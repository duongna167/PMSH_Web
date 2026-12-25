namespace Reservation.Dto
{
    public class ReservationPackageDraftRequest
    {
        public int PackageId { get; set; }
        public int Quantity { get; set; }
        public DateTime BeginDate { get; set; }
        public DateTime EndDate { get; set; }
    }
}
