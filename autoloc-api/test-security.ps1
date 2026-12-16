# Prints the 200 / 401 / 403 matrix for the Spring Security lab (take your screenshot of this output)
$base = "http://localhost:8081"
$routes = @("/api/public/ping", "/api/hello", "/api/admin/report")
$users = [ordered]@{ "Anonymous" = $null; "USER (student)" = "student:student123"; "ADMIN (admin)" = "admin:admin123" }

$rows = foreach ($r in $routes) {
    $row = [ordered]@{ Request = "GET $r" }
    foreach ($u in $users.Keys) {
        $curlArgs = @("-s", "-o", "NUL", "-w", "%{http_code}")
        if ($users[$u]) { $curlArgs += @("-u", $users[$u]) }
        $row[$u] = (& curl.exe @curlArgs "$base$r")
    }
    [pscustomobject]$row
}
$rows | Format-Table -AutoSize
