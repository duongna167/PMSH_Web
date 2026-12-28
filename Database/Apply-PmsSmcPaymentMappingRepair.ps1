param([switch]$Apply)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$settings=Get-Content (Join-Path $root 'WebApp/appsettings.json') -Raw | ConvertFrom-Json
$conn=New-Object System.Data.SqlClient.SqlConnection($settings.ConnectionStrings.DefaultConnection)
$stamp=[DateTime]::Now.ToString('yyyyMMdd-HHmmss')
$directory=Join-Path $root ('outputs/smc-payment-mapping-repair/'+$stamp+$(if($Apply){'-applied'}else{'-preview'}))
[void](New-Item -ItemType Directory -Path $directory -Force)
try {
 $conn.Open()
 if($Apply) {
  foreach($item in @(
   @{Name='transactions';Sql='SELECT * FROM dbo.Transactions FOR JSON PATH'},
   @{Name='transaction-map';Sql='SELECT * FROM [oneSSMC_NewModel_WEB].dbo.SmcBenefitPmsTransactionMap FOR JSON PATH'},
   @{Name='group-map';Sql='SELECT * FROM [oneSSMC_NewModel_WEB].dbo.SmcBenefitPmsGroupMap FOR JSON PATH'}
  )) {
   $backup=$conn.CreateCommand();$backup.CommandText=$item.Sql
   $reader=$backup.ExecuteReader();$parts=[Text.StringBuilder]::new()
   try {while($reader.Read()){[void]$parts.Append($reader.GetString(0))}}finally{$reader.Dispose();$backup.Dispose()}
   [IO.File]::WriteAllText((Join-Path $directory ('before-'+$item.Name+'.json')),$parts.ToString())
  }
 }
 $command=$conn.CreateCommand();$command.CommandTimeout=60
 $sql=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Repair_All_PmsSmcPaymentMappings.sql'))
 if($Apply){$sql=$sql.Replace('DECLARE @Apply bit = 0;','DECLARE @Apply bit = 1;')}
 $command.CommandText=$sql
 $adapter=New-Object System.Data.SqlClient.SqlDataAdapter($command)
 $data=New-Object System.Data.DataSet;[void]$adapter.Fill($data)
 $plan=@(foreach($row in $data.Tables[0].Rows){
  $entry=[ordered]@{};foreach($column in $data.Tables[0].Columns){$entry[$column.ColumnName]=$row[$column]};[pscustomobject]$entry
 })
 $plan | Export-Csv -LiteralPath (Join-Path $directory 'repair-plan.csv') -Encoding utf8
 $plan | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $directory 'repair-plan.json') -Encoding utf8
 for($i=1;$i -lt $data.Tables.Count;$i++) {$data.Tables[$i] | Format-Table -AutoSize | Out-String | Write-Output}
 Write-Output ('Report directory: '+$directory)
}finally{$conn.Dispose()}
