<#
.SYNOPSIS  Download Microsoft's Sysinternals Autologon, verify it is signed by Microsoft, and open it.
.DESCRIPTION
  You type your account password into Autologon yourself. This script never sees or stores it.
  (Autologon stores it encrypted in the Windows LSA secrets, which is the supported mechanism.)
#>
$dir = Join-Path $env:TEMP 'claude-revive-autologon'
New-Item -ItemType Directory -Force $dir | Out-Null
Invoke-WebRequest 'https://download.sysinternals.com/files/AutoLogon.zip' -OutFile "$dir\AutoLogon.zip" -UseBasicParsing
Expand-Archive "$dir\AutoLogon.zip" "$dir\x" -Force
$exe = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'Autologon64a.exe' } else { 'Autologon64.exe' }
$sig = Get-AuthenticodeSignature "$dir\x\$exe"
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation') { throw "Signature check failed for $exe ($($sig.Status)). Not opening it." }
Write-Host "Signature OK (Microsoft Corporation). Opening Autologon: enter your account password and click Enable."
Start-Process "$dir\x\$exe"
