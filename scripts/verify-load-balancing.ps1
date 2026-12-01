<#
verify-load-balancing.ps1
Azure Internal Load Balancer lab: client-side verification

Run on client-vm (PowerShell). Checks:
  1. The Private DNS name resolves to an IP address
  2. The resolved IP accepts TCP connections on port 80
  3. The load balancer answers with HTTP 200
  4. Both web servers answer (traffic is distributed across the backend pool)

Usage:   .\verify-load-balancing.ps1 <fqdn> [requests]
Example: .\verify-load-balancing.ps1 www.<student-id>.mst300.com 20

Written by: Avraham Abel
#>

param(
    [Parameter(Position = 0)][string]$Fqdn,
    [Parameter(Position = 1)][int]$Requests = 20
)

if (-not $Fqdn) {
    Write-Host "Usage: .\verify-load-balancing.ps1 <fqdn> [requests]"
    exit 2
}

$script:Pass = 0
$script:Fail = 0

function Check {
    param([string]$Name, [bool]$Ok)
    if ($Ok) { Write-Host "[ OK ]   $Name"; $script:Pass++ }
    else     { Write-Host "[FAIL]   $Name"; $script:Fail++ }
}

# --- Splash screen ---------------------------------------------------------
Write-Host ('#' * 50)
Write-Host "  Azure Internal Load Balancer - Verification"
Write-Host "  Target:   $Fqdn"
Write-Host "  Requests: $Requests"
Write-Host ('#' * 50)

# --- 1. DNS resolution -----------------------------------------------------
Write-Host "`n1. Private DNS resolution"
$dns = Resolve-DnsName -Name $Fqdn -Type A -ErrorAction SilentlyContinue
$ip  = ($dns | Where-Object { $_.Type -eq 'A' } | Select-Object -First 1).IPAddress
Check "$Fqdn resolves to an IP ($ip)" ([bool]$ip)

# --- 2. TCP connectivity ---------------------------------------------------
Write-Host "`n2. TCP connectivity on port 80"
$tcp = Test-NetConnection -ComputerName $Fqdn -Port 80 -WarningAction SilentlyContinue
Check "TCP 80 reachable on $Fqdn" ([bool]$tcp.TcpTestSucceeded)

# --- 3. HTTP response ------------------------------------------------------
Write-Host "`n3. HTTP response"
$status = 0
try {
    $status = (Invoke-WebRequest -Uri "http://$Fqdn" -UseBasicParsing -DisableKeepAlive -TimeoutSec 10).StatusCode
} catch { }
Check "HTTP GET returns 200 (got $status)" ($status -eq 200)

# --- 4. Traffic distribution -----------------------------------------------
Write-Host "`n4. Traffic distribution across the backend pool"
$hits = @{ 'webserver1-vm' = 0; 'webserver2-vm' = 0 }
for ($i = 1; $i -le $Requests; $i++) {
    try {
        # New TCP connection per request so the load balancer can pick a different backend
        $body = (Invoke-WebRequest -Uri "http://$Fqdn" -UseBasicParsing -DisableKeepAlive -TimeoutSec 10).Content
        if ($body -match 'webserver(\d)-vm') { $hits["webserver$($Matches[1])-vm"]++ }
    } catch { }
}
Write-Host "   webserver1-vm: $($hits['webserver1-vm'])   webserver2-vm: $($hits['webserver2-vm'])"
Check "webserver1-vm answered" ($hits['webserver1-vm'] -gt 0)
Check "webserver2-vm answered" ($hits['webserver2-vm'] -gt 0)

# --- Result ----------------------------------------------------------------
Write-Host "`nResult: $script:Pass passed, $script:Fail failed"
exit $script:Fail
