param([int]$Seconds=90)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$config=Get-Content (Join-Path $root 'WebApp/appsettings.json') -Raw | ConvertFrom-Json
$builder=New-Object System.Data.SqlClient.SqlConnectionStringBuilder($config.ConnectionStrings.DefaultConnection)
$builder['Connect Timeout']=5
$conn=New-Object System.Data.SqlClient.SqlConnection($builder.ConnectionString)
try {
 $conn.Open()
 $command=$conn.CreateCommand(); $command.CommandTimeout=5
 $command.CommandText=[IO.File]::ReadAllText((Join-Path $PSScriptRoot 'Observe_PmsPaymentBlocking.sql'))
 $until=[DateTime]::UtcNow.AddSeconds($Seconds)
 while([DateTime]::UtcNow -lt $until) {
  $adapter=New-Object System.Data.SqlClient.SqlDataAdapter($command)
  $data=New-Object System.Data.DataSet; [void]$adapter.Fill($data)
  foreach($table in $data.Tables) {
   foreach($row in $table.Rows) {
    if($table.Columns.Contains('BlockerSessionID') -and [int]$row.BlockerSessionID -gt 0) {
     $record=[ordered]@{ObservedAt=[DateTime]::UtcNow.ToString('o')}
     foreach($column in $table.Columns){$record[$column.ColumnName]=$row[$column]}
     $json=$record | ConvertTo-Json -Depth 4
     [IO.File]::WriteAllText((Join-Path $root 'outputs/smc-payment-live-blocking.json'),$json)
     Write-Output $json
     return
    }
   }
  }
  Start-Sleep -Milliseconds 700
 }
 Write-Output 'No blocked PMS request was observed in this interval.'
} finally {$conn.Dispose()}
