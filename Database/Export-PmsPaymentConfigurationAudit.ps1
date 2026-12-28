$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$settings=Get-Content (Join-Path $root 'WebApp/appsettings.json') -Raw | ConvertFrom-Json
$connection=New-Object System.Data.SqlClient.SqlConnection($settings.ConnectionStrings.DefaultConnection)
try {
 $connection.Open()
 $command=$connection.CreateCommand(); $command.CommandTimeout=45
 $command.CommandText=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Audit_PmsSmcPaymentConfiguration.sql'))
 $adapter=New-Object System.Data.SqlClient.SqlDataAdapter($command)
 $data=New-Object System.Data.DataSet; [void]$adapter.Fill($data)
 $directory=Join-Path $root 'outputs/smc-payment-config-audit'
 [void](New-Item -ItemType Directory -Path $directory -Force)
 $result=[ordered]@{}
 $labels=@('A01_SUMMARY','A02_USED_OR_MANUAL_INVALID','A03_OTHER_INVALID','A04_REVENUE_MAPPING_REVIEW',
   'A05_PAYMENT_CODE','A06_UNCATALOGUED_OPEN_CHARGES','A07_SMC_PAYMENT_SERVICE',
   'A08_SMC_WALLET_PAYMENT_TYPE','A09_STAY_BENEFITS','A10_OVERLAPPING_STAY_RULES','A11_SMC_PAYMENT_AMOUNT_SCHEMA')
 $tableIndex=0
 foreach($table in $data.Tables) {
  $rows=@(foreach($row in $table.Rows) {
   $entry=[ordered]@{}
   foreach($column in $table.Columns){$entry[$column.ColumnName]=if($row.IsNull($column)){ $null } else { $row[$column] }}
   [pscustomobject]$entry
  })
  $name=if($rows.Count){[string]$rows[0].ResultSet}elseif($tableIndex -lt $labels.Count){$labels[$tableIndex]}else{$table.TableName}
  $result[$name]=$rows
  if($rows.Count){$rows | Export-Csv -LiteralPath (Join-Path $directory ($name+'.csv')) -Encoding utf8}
  else {
   $header=($table.Columns | ForEach-Object {'"'+$_.ColumnName.Replace('"','""')+'"'}) -join ','
   Set-Content -LiteralPath (Join-Path $directory ($name+'.csv')) -Value $header -Encoding utf8
  }
  $tableIndex++
 }
 $result | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $directory 'audit.json') -Encoding utf8
 foreach($name in $result.Keys) {
  if($name -eq 'A03_OTHER_INVALID') { Write-Output ($name+': '+$result[$name].Count+' rows (saved to CSV)') }
  else { $result[$name] | Format-Table -AutoSize | Out-String -Width 240 | Write-Output }
 }
} finally {$connection.Dispose()}
