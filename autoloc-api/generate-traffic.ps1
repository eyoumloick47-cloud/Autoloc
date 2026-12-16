# Sends requests for ~2 minutes so the Grafana panels move
param([int]$Seconds = 120)
$end = (Get-Date).AddSeconds($Seconds)
$n = 0
while ((Get-Date) -lt $end) {
    curl.exe -s -o NUL "http://localhost:8081/api/public/ping"
    curl.exe -s -o NUL -u student:student123 "http://localhost:8081/api/hello"
    $n += 2
    if ($n % 100 -eq 0) { Write-Host "$n requests sent" }
    Start-Sleep -Milliseconds 100
}
Write-Host "Done: $n requests"
