using System.Collections;
using Administration.DTO;
using Administration.Services.Interfaces;
using BaseBusiness.BO;
using BaseBusiness.Model;
using BaseBusiness.util;

namespace Administration.Services.Implements
{
    public class PackageDetailService : IPackageDetailService
    {
        public List<PackageDetailDTO> GetPackageDetailsByPackageID(int packageId)
        {
            var list = PackageDetailBO.Instance
                .FindByAttribute("PackageID", packageId)
                .Cast<PackageDetailModel>()
                .ToList();

            var dtoList = new List<PackageDetailDTO>();

            foreach (var item in list)
            {
                var dto = new PackageDetailDTO
                {
                    ID = item.ID,
                    PackageID = item.PackageID,
                    SeasonID = item.SeasonID,
                    StartDate = item.StartDate,
                    EndDate = item.EndDate,
                    TransCode = string.IsNullOrEmpty(item.TransCode) ? "No Value" : item.TransCode,
                    ArticlesCode = item.ArticlesCode,
                    TransCodeOver = item.TransCodeOver,
                    ArticlesCodeOver = item.ArticlesCodeOver,
                    Description = item.Description,
                    Price = item.Price,
                    CurrencyID = item.CurrencyID,
                    AllowanceAmount = item.AllowanceAmount,
                    RhythmPostingID = item.RhythmPostingID,
                    CalculationRuleID = item.CalculationRuleID,
                    PostingDate = item.PostingDate,
                    PostingDay = item.PostingDay,
                    PriceAfterTax = item.PriceAfterTax,
                    IsTaxInclude = item.IsTaxInclude,
                    UserInsertID = item.UserInsertID,
                    CreateDate = item.CreateDate,
                    UserUpdateID = item.UserUpdateID,
                    UpdateDate = item.UpdateDate,
                    TransactionDescription = "" // khởi tạo mặc định
                };

                // Lấy transaction description
                var transList = TransactionsBO.Instance.FindByAttribute("Code", dto.TransCode);

                if (transList != null && transList.Count > 0)
                {
                    foreach (var obj in transList)
                    {
                        if (obj is TransactionsModel transaction && !string.IsNullOrEmpty(transaction.Description))
                        {
                            if (!string.IsNullOrEmpty(dto.TransactionDescription))
                                dto.TransactionDescription += "; ";
                            dto.TransactionDescription += transaction.Description;
                        }
                    }
                }

                if (string.IsNullOrEmpty(dto.TransactionDescription))
                {
                    dto.TransactionDescription = "No description available";
                }

                dtoList.Add(dto);
            }

            return dtoList;
        }

        public int Save(PackageDetailDTO dto)
        {
            bool isUpdate = dto.ID > 0;
            PackageDetailModel entity;

            DateTime safeTime = new(1900 - 01 - 01);
            //Get entity
            if (isUpdate)
            {
                entity = PackageDetailBO.Instance.FindByPrimaryKey(dto.ID) as PackageDetailModel
                ?? throw new KeyNotFoundException($"Package Detail not found (ID = {dto.ID})");
            }
            else
            {
                var businessDate = PropertyUtils.ConvertToList<BusinessDateModel>(BusinessDateBO.Instance.FindAll())![0].BusinessDate;
                if (!dto.PackageID.HasValue)
                    throw new ArgumentException("PackageID is required");

                entity = new PackageDetailModel
                {
                    UserInsertID = dto.UserInsertID,
                    CreateDate = businessDate,
                    PackageID = dto.PackageID.Value,
                    PostingDate = businessDate
                };
            }
            //Map DTO
            // Get transaction info
            if (string.IsNullOrWhiteSpace(dto.TransCode))
            {
                throw new ArgumentException("TransCode cannot be null or empty");
            }
            var transactions = PropertyUtils.ConvertToList<TransactionsModel>(
                TransactionsBO.Instance.FindByAttribute("Code", dto.TransCode)
            );

            var transaction = transactions?.FirstOrDefault()
                ?? throw new KeyNotFoundException($"Transaction not found (Code = {dto.TransCode})");

            entity.SeasonID = dto.SeasonID ?? 0;
            entity.StartDate = dto.StartDate ?? safeTime;
            entity.EndDate = dto.EndDate ?? safeTime;
            entity.TransCode = dto.TransCode;
            entity.Description = transaction.Description;
            entity.Price = dto.Price ?? 0;
            entity.CurrencyID = dto.CurrencyID;
            entity.RhythmPostingID = dto.RhythmPostingID;
            entity.CalculationRuleID = dto.CalculationRuleID ?? 0;
            entity.PriceAfterTax = dto.PriceAfterTax ?? 0;
            entity.IsTaxInclude = !transaction.TaxInclude;
            entity.UserUpdateID = dto.UserUpdateID ?? 0;
            entity.UpdateDate = dto.UpdateDate ?? safeTime;

            //Save
            if (isUpdate)
            {
                PackageDetailBO.Instance.Update(entity);
            }
            else
            {
                PackageDetailBO.Instance.Insert(entity);
            }
            // Trả về Package để gọi Lại full cả package lẫn package detail
            return entity.PackageID;
        }

        public (decimal Price, decimal PriceNet) CalculatePrices(string transCode, decimal amount, bool fromNet)
        {
            decimal price = 0;
            decimal priceNet = 0;
            GetAmountSource(transCode?.Trim() ?? "", amount, fromNet, ref price, ref priceNet);
            return (
                Math.Round(price, 0, MidpointRounding.AwayFromZero),
                Math.Round(priceNet, 0, MidpointRounding.AwayFromZero));
        }

        private static void GetAmountSource(string transactionCode, decimal inputAmount, bool taxInclude, ref decimal amount, ref decimal amountNet)
        {
            var arr = GenerateTransactionBO.Instance.FindByAttribute("TransactionCode", transactionCode);
            if (arr == null || arr.Count == 0)
            {
                amount = inputAmount;
                amountNet = inputAmount;
                return;
            }

            if (taxInclude)
            {
                amount = GetAmount(arr, inputAmount);
                amountNet = inputAmount;
                return;
            }

            decimal s1 = 0, s2 = 0, s3 = 0;
            amountNet = 0;
            for (var i = 0; i < arr.Count; i++)
            {
                var mGT = (GenerateTransactionModel)arr[i];
                decimal currentAmount;
                if (mGT.BaseAmount == 0)
                    currentAmount = (mGT.Percentage * inputAmount) / 100;
                else if (mGT.BaseAmount == 1)
                    currentAmount = (mGT.Percentage * s1) / 100;
                else if (mGT.BaseAmount == 2)
                    currentAmount = (mGT.Percentage * s2) / 100;
                else
                    currentAmount = (mGT.Percentage * s3) / 100;

                if (mGT.Subtotal1 && !mGT.Subtotal2 && !mGT.Subtotal3)
                    s1 += currentAmount;
                else if (mGT.Subtotal1 && mGT.Subtotal2 && !mGT.Subtotal3)
                {
                    s1 += currentAmount;
                    s2 = currentAmount;
                }
                else if (mGT.Subtotal1 && !mGT.Subtotal2 && mGT.Subtotal3)
                {
                    s1 += currentAmount;
                    s3 = currentAmount;
                }
                else if (mGT.Subtotal1 && mGT.Subtotal2 && mGT.Subtotal3)
                {
                    s1 += currentAmount;
                    s2 = currentAmount;
                    s3 = currentAmount;
                }

                amountNet += currentAmount;
            }

            amount = inputAmount;
        }

        private static decimal GetAmount(ArrayList arr, decimal inputAmount)
        {
            var s1 = "B0";
            var s2 = "B0";
            var s3 = "B0";
            var result = "";
            for (var i = 0; i < arr.Count; i++)
            {
                var mGT = (GenerateTransactionModel)arr[i];
                string currentAmount;
                if (mGT.BaseAmount == 0)
                    currentAmount = "B" + Convert.ToString(Convert.ToDecimal(mGT.Percentage) / 100);
                else if (mGT.BaseAmount == 1)
                    currentAmount = "B" + (mGT.Percentage * GetNumber(s1)) / 100;
                else if (mGT.BaseAmount == 2)
                    currentAmount = "B" + (mGT.Percentage * GetNumber(s2)) / 100;
                else
                    currentAmount = "B" + (mGT.Percentage * GetNumber(s3)) / 100;

                if (mGT.Subtotal1 && !mGT.Subtotal2 && !mGT.Subtotal3)
                    s1 = "B" + (GetNumber(s1) + GetNumber(currentAmount));
                else if (mGT.Subtotal1 && mGT.Subtotal2 && !mGT.Subtotal3)
                {
                    s1 = "B" + (GetNumber(s1) + GetNumber(currentAmount));
                    s2 = currentAmount;
                }
                else if (mGT.Subtotal1 && !mGT.Subtotal2 && mGT.Subtotal3)
                {
                    s1 = "B" + (GetNumber(s1) + GetNumber(currentAmount));
                    s3 = currentAmount;
                }
                else if (mGT.Subtotal1 && mGT.Subtotal2 && mGT.Subtotal3)
                {
                    s1 = "B" + (GetNumber(s1) + GetNumber(currentAmount));
                    s2 = currentAmount;
                    s3 = currentAmount;
                }

                result = result.Equals("")
                    ? currentAmount
                    : "B" + (GetNumber(result) + GetNumber(currentAmount));
            }

            var divisor = GetNumber(result);
            return divisor == 0 ? inputAmount : inputAmount / divisor;
        }

        private static decimal GetNumber(string inputAmount) =>
            Convert.ToDecimal(inputAmount.Trim('B'));
    }

}
