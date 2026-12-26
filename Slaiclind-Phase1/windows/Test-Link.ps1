$ErrorActionPreference = 'Stop'
try {
    $Address = Read-Host 'Bazzite Radmin IPv4 (26.x.x.x)'
    $Parsed = $null
    if (-not [Net.IPAddress]::TryParse($Address,[ref]$Parsed) -or $Address -notmatch '^26\.\d{1,3}\.\d{1,3}\.\d{1,3}$') { throw 'Expected a 26.x.x.x Radmin IPv4 address.' }
    $Port = Read-Host 'Port shown on Bazzite (normally 8767)'
    if ($Port -notmatch '^\d{1,5}$' -or [int]$Port -lt 1 -or [int]$Port -gt 65535) { throw 'Invalid port.' }
    $Token = Read-Host 'One-time token shown on Bazzite'
    if ($Token -notmatch '^[0-9a-f]{32}$') { throw 'Invalid token.' }
    $Url = 'http://{0}:{1}/link/{2}' -f $Parsed,$Port,$Token
    $Request = [Net.HttpWebRequest]::Create($Url)
    $Request.Proxy = $null
    $Request.AllowAutoRedirect = $false
    $Request.Timeout = 10000
    $Request.ReadWriteTimeout = 10000
    $Response = $Request.GetResponse()
    try {
        $Reader = [IO.StreamReader]::new($Response.GetResponseStream())
        try { $Text = $Reader.ReadToEnd() } finally { $Reader.Dispose() }
        if ($Text.Trim() -ne 'SLAICLIND LINK OK') { throw 'Unexpected response.' }
    } finally { $Response.Dispose() }
    Write-Host 'PASS: Windows reached the Bazzite lab listener.'
} catch { Write-Error ('Link test failed: ' + $_.Exception.Message); exit 1 }
