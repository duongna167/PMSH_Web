-- Compatibility field required by DepositPaymentModel.
-- No deposit/payment transaction is created by this script.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF COL_LENGTH(N'dbo.DepositPayment',N'IsTransfer') IS NULL
    ALTER TABLE dbo.DepositPayment ADD IsTransfer bit NULL
        CONSTRAINT DF_DepositPayment_IsTransfer_Web DEFAULT (0) WITH VALUES;
COMMIT TRANSACTION;
