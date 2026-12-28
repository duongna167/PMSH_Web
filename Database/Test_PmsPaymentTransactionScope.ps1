# Reproduce the payment lock/dirty-read failure using global TEMP tables only.
# No PMS/SMC business rows, card balances or catalogue settings are changed.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$settings=Get-Content (Join-Path $root 'WebApp/appsettings.json') -Raw | ConvertFrom-Json
$a=New-Object System.Data.SqlClient.SqlConnection($settings.ConnectionStrings.DefaultConnection)
$b=New-Object System.Data.SqlClient.SqlConnection($settings.ConnectionStrings.DefaultConnection)
$name='##PmsPaymentScope_'+[Guid]::NewGuid().ToString('N')
$tx=$null
function Scalar($connection,$transaction,[string]$sql,[int]$timeout=5) {
 $command=$connection.CreateCommand(); $command.CommandText=$sql; $command.CommandTimeout=$timeout
 if($transaction){$command.Transaction=$transaction}
 try {$command.ExecuteScalar()} finally {$command.Dispose()}
}
try {
 $a.Open(); $b.Open()
 [void](Scalar $a $null "CREATE TABLE $name(ID int IDENTITY PRIMARY KEY,InvoiceNo nvarchar(20),TransactionNo nvarchar(20),Amount decimal(18,2));")
 $tx=$a.BeginTransaction()
 [void](Scalar $a $tx "INSERT $name(InvoiceNo,TransactionNo,Amount) VALUES('190','194',-56700); SELECT SCOPE_IDENTITY();")
 $blocked=$false
 try {[void](Scalar $b $null "SELECT ISNULL(MAX(CAST(InvoiceNo AS INT)),0) FROM $name WITH(READCOMMITTEDLOCK);" 2)}
 catch {if($_.Exception.InnerException.Number -eq -2){$blocked=$true}else{throw}}
 if(-not $blocked){throw 'Expected the second connection to wait for the first transaction.'}
 Write-Output 'PASS: old second-connection numbering times out while the payment transaction holds its uncommitted adjustment.'
 if((Scalar $b $null "SELECT COUNT(*) FROM $name WITH(NOLOCK);") -ne 1){throw 'Expected dirty-read visibility.'}
 $tx.Rollback(); $tx.Dispose(); $tx=$null
 if((Scalar $b $null "SELECT COUNT(*) FROM $name;") -ne 0){throw 'Rollback should remove the temporary adjustment.'}
 Write-Output 'PASS: NOLOCK can show a pending negative row which disappears after rollback.'
 $tx=$a.BeginTransaction()
 $id=[int](Scalar $a $tx "INSERT $name(InvoiceNo,TransactionNo,Amount) VALUES('0','0',-113399); SELECT SCOPE_IDENTITY();")
 [void](Scalar $a $tx "UPDATE $name SET InvoiceNo=CONVERT(nvarchar(20),ID),TransactionNo=CONVERT(nvarchar(20),ID) WHERE ID=$id;")
 $tx.Commit(); $tx.Dispose(); $tx=$null
 [void](Scalar $b $null "INSERT $name(InvoiceNo,TransactionNo,Amount) VALUES('new','new',567000);")
 if((Scalar $b $null "SELECT Amount FROM $name WHERE ID=$id;") -ne -113399){throw 'The committed receipt must survive the next posting.'}
 Write-Output 'PASS: same-transaction receipt numbering commits and the receipt survives a subsequent charge.'
} finally {
 if($tx){try{$tx.Rollback()}catch{}; $tx.Dispose()}
 if($a.State -eq 'Open'){[void](Scalar $a $null "DROP TABLE IF EXISTS $name;")}
 $a.Dispose(); $b.Dispose()
}
