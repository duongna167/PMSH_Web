using System;
using System.Collections.Generic;
using System.Linq;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;

namespace Reservation.Services.Implements
{
    /// <summary>
    /// Giữ bảng ReservationRate đúng "mỗi đêm một dòng giá" (từ ngày đến tới trước ngày đi).
    /// Night Audit chỉ post tiền phòng cho ngày có dòng giá, thiếu dòng là đêm đó không tính tiền.
    /// </summary>
    public static class NightlyRateSync
    {
        /// <summary>Các đêm ở của booking. Day use (ngày đi = ngày đến) vẫn tính một dòng cho ngày đến.</summary>
        private static List<DateTime> Nights(DateTime arrival, DateTime departure)
        {
            int count = Math.Max(1, (departure.Date - arrival.Date).Days);
            return Enumerable.Range(0, count).Select(i => arrival.Date.AddDays(i)).ToList();
        }

        /// <summary>Booking mới: tạo dòng giá cho tất cả các đêm.</summary>
        public static void Create(ReservationModel rsv, int reservationId, string transactionCode, int userId)
        {
            foreach (DateTime night in Nights(rsv.ArrivalDate, rsv.DepartureDate))
                ReservationRateBO.Instance.Insert(NewRow(rsv, reservationId, night, transactionCode, userId));
        }

        /// <summary>
        /// Sửa booking: chỉ động tới các đêm từ ngày nghiệp vụ trở đi, các đêm đã qua giữ nguyên.
        /// Chỉ ghi đè những thông tin người dùng vừa đổi, để không mất giá riêng của từng đêm.
        /// </summary>
        public static void Update(ReservationModel before, ReservationModel after, DateTime businessDate,
            string transactionCode, int userId)
        {
            List<ReservationRateModel> rows = PropertyUtils.ConvertToList<ReservationRateModel>(
                ReservationRateBO.Instance.FindByAttribute("ReservationID", after.ID));
            List<DateTime> nights = Nights(after.ArrivalDate, after.DepartureDate);
            DateTime today = businessDate.Date;

            bool priceChanged = before.RateCodeId != after.RateCodeId
                || before.Rate != after.Rate
                || before.RateAfterTax != after.RateAfterTax
                || before.DiscountAmount != after.DiscountAmount
                || before.DiscountRate != after.DiscountRate;
            bool roomChanged = before.RoomId != after.RoomId
                || before.RoomTypeId != after.RoomTypeId
                || before.RtcId != after.RtcId;
            bool guestsChanged = before.NoOfAdult != after.NoOfAdult
                || before.NoOfChild != after.NoOfChild
                || before.NoOfChild1 != after.NoOfChild1
                || before.NoOfChild2 != after.NoOfChild2;
            bool segmentChanged = before.MarketId != after.MarketId
                || before.SourceId != after.SourceId
                || before.AllotmentId != after.AllotmentId
                || before.DiscountReason != after.DiscountReason;

            foreach (ReservationRateModel row in rows.Where(r => r.RateDate.Date >= today).ToList())
            {
                // Đêm nằm ngoài khoảng ở mới (rút ngắn / đổi ngày đến)
                if (!nights.Contains(row.RateDate.Date))
                {
                    ReservationRateBO.Instance.Delete(row.ID);
                    continue;
                }

                if (!(priceChanged || roomChanged || guestsChanged || segmentChanged)) continue;

                if (priceChanged) CopyPrice(after, row);
                if (roomChanged) CopyRoom(after, row);
                if (guestsChanged) CopyGuests(after, row);
                if (segmentChanged) CopySegment(after, row);
                row.UserUpdateID = userId;
                row.UpdateDate = DateTime.Now;
                ReservationRateBO.Instance.Update(row);
            }

            // Thêm các đêm còn thiếu (gia hạn, hoặc booking cũ chỉ có một dòng giá)
            var existing = new HashSet<DateTime>(rows.Select(r => r.RateDate.Date));
            foreach (DateTime night in nights.Where(n => n >= today && !existing.Contains(n)))
                ReservationRateBO.Instance.Insert(NewRow(after, after.ID, night, transactionCode, userId));
        }

        private static void CopyPrice(ReservationModel rsv, ReservationRateModel row)
        {
            row.RateCodeID = rsv.RateCodeId;
            row.Rate = rsv.Rate;
            row.RoomRevenueBeforeTax = rsv.Rate;
            row.RoomRevenueAfterTax = rsv.RateAfterTax;
            row.RateAfterTax = rsv.RateAfterTax;
            row.DiscountAmount = rsv.DiscountAmount;
            row.DiscountRate = rsv.DiscountRate;
        }

        private static void CopyRoom(ReservationModel rsv, ReservationRateModel row)
        {
            row.RoomID = rsv.RoomId;
            row.RoomNo = rsv.RoomNo;
            row.RoomTypeID = rsv.RoomTypeId;
            row.RoomType = rsv.RoomType;
            row.RTCID = rsv.RtcId;
        }

        private static void CopyGuests(ReservationModel rsv, ReservationRateModel row)
        {
            row.NoOfAdult = rsv.NoOfAdult;
            row.NoOfChild = rsv.NoOfChild;
            row.NoOfChild1 = rsv.NoOfChild1;
            row.NoOfChild2 = rsv.NoOfChild2;
        }

        private static void CopySegment(ReservationModel rsv, ReservationRateModel row)
        {
            row.MarketID = rsv.MarketId;
            row.SourceID = rsv.SourceId;
            row.AllotmentID = rsv.AllotmentId;
            row.DiscountReason = rsv.DiscountReason;
        }

        private static ReservationRateModel NewRow(ReservationModel rsv, int reservationId, DateTime night,
            string transactionCode, int userId)
        {
            var row = new ReservationRateModel
            {
                ReservationID = reservationId,
                RateDate = night,
                FixedRate = false,
                CurrencyID = "VND",
                ChangeRateStatus = false,
                TransactionCode = transactionCode,
                IsTaxInclude = false,
                UserInsertID = userId,
                UserUpdateID = userId,
                CreateDate = DateTime.Now,
                UpdateDate = DateTime.Now,
                FixedRateByUser = "",
                UpgradeBy = "",
                UpgradeWhy = "",
                Breakfast = false,
                Lunch = false,
                Dinner = false,
                FixedMeal = false
            };
            CopyPrice(rsv, row);
            CopyRoom(rsv, row);
            CopyGuests(rsv, row);
            CopySegment(rsv, row);
            return row;
        }
    }
}
