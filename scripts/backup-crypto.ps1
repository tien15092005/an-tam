# Encryption for backups, using only .NET (works in Windows PowerShell 5.1 and PowerShell 7).
# File format: "ANTAMBK1" | salt (16) | IV (16) | AES-256-CBC ciphertext | HMAC-SHA256 of everything before (32).
# Keys come from the passphrase with PBKDF2-SHA256 (200,000 rounds): 32 bytes for AES, 32 for HMAC.
# Files are processed as streams, so a large photo archive never has to fit in memory.

function Get-BackupPassphrase([string]$root) {
    $env_file = Join-Path $root ".env"
    $line = if (Test-Path $env_file) { Get-Content $env_file | Where-Object { $_ -match '^\s*BACKUP_PASSPHRASE\s*=' } | Select-Object -First 1 }
    $value = if ($line) { ($line -split '=', 2)[1].Trim() } else { "" }
    if ($value.Length -lt 16) { throw "Set BACKUP_PASSPHRASE (at least 16 characters) in .env. Keep a copy outside this laptop." }
    return $value
}

function Get-BackupKeys([string]$passphrase, [byte[]]$salt) {
    $kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes($passphrase, $salt, 200000,
        [System.Security.Cryptography.HashAlgorithmName]::SHA256)
    $bytes = $kdf.GetBytes(64)
    $kdf.Dispose()
    return @{ Aes = [byte[]]$bytes[0..31]; Mac = [byte[]]$bytes[32..63] }
}

# HMAC of the first $length bytes of a file, read in blocks.
function Get-FileHmac([string]$path, [long]$length, [byte[]]$key) {
    $hmac = New-Object System.Security.Cryptography.HMACSHA256(,$key)
    $in = [System.IO.File]::OpenRead($path)
    try {
        $buffer = New-Object byte[] 1048576
        $left = $length
        while ($left -gt 0) {
            $n = $in.Read($buffer, 0, [int][Math]::Min($buffer.Length, $left))
            if ($n -le 0) { throw "$path is shorter than expected" }
            [void]$hmac.TransformBlock($buffer, 0, $n, $null, 0)
            $left -= $n
        }
        [void]$hmac.TransformFinalBlock((New-Object byte[] 0), 0, 0)
        return $hmac.Hash
    } finally {
        $in.Dispose(); $hmac.Dispose()
    }
}

function Protect-BackupFile([string]$plainPath, [string]$outPath, [string]$passphrase) {
    $salt = New-Object byte[] 16
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($salt) } finally { $rng.Dispose() }
    $keys = Get-BackupKeys $passphrase $salt
    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Key = $keys.Aes
    $aes.GenerateIV()
    $out = [System.IO.File]::Create($outPath)
    $crypto = $null
    $ok = $false
    try {
        $out.Write([System.Text.Encoding]::ASCII.GetBytes("ANTAMBK1"), 0, 8)
        $out.Write($salt, 0, 16)
        $out.Write($aes.IV, 0, 16)
        $crypto = New-Object System.Security.Cryptography.CryptoStream($out, $aes.CreateEncryptor(),
            [System.Security.Cryptography.CryptoStreamMode]::Write, $true)
        $in = [System.IO.File]::OpenRead($plainPath)
        try { $in.CopyTo($crypto) } finally { $in.Dispose() }
        $crypto.FlushFinalBlock()
        $ok = $true
    } finally {
        if ($crypto) { try { $crypto.Dispose() } catch { } }
        $out.Dispose(); $aes.Dispose()
        if (-not $ok -and (Test-Path $outPath)) { Remove-Item $outPath }  # a half-written file is not a backup
    }
    $length = (Get-Item $outPath).Length
    $tag = Get-FileHmac $outPath $length $keys.Mac
    $append = [System.IO.File]::Open($outPath, [System.IO.FileMode]::Append)
    try { $append.Write($tag, 0, 32) } finally { $append.Dispose() }
}

function Unprotect-BackupFile([string]$encPath, [string]$outPath, [string]$passphrase) {
    $total = (Get-Item $encPath).Length
    $in = [System.IO.File]::OpenRead($encPath)
    $head = New-Object byte[] 40
    try {
        if ($total -lt 40 + 16 + 32 -or $in.Read($head, 0, 40) -ne 40 -or
            [System.Text.Encoding]::ASCII.GetString($head, 0, 8) -ne "ANTAMBK1") {
            throw "$encPath is not an An Tam backup"
        }
        $in.Seek($total - 32, [System.IO.SeekOrigin]::Begin) | Out-Null
        $given = New-Object byte[] 32
        [void]$in.Read($given, 0, 32)
    } finally { $in.Dispose() }
    $salt = [byte[]]$head[8..23]; $iv = [byte[]]$head[24..39]
    $keys = Get-BackupKeys $passphrase $salt
    $tag = Get-FileHmac $encPath ($total - 32) $keys.Mac
    $diff = 0
    for ($i = 0; $i -lt 32; $i++) { $diff = $diff -bor ($tag[$i] -bxor $given[$i]) }
    if ($diff -ne 0) { throw "Wrong passphrase, or $encPath is damaged" }

    $aes = [System.Security.Cryptography.Aes]::Create()
    $aes.Key = $keys.Aes
    $aes.IV = $iv
    $in = [System.IO.File]::OpenRead($encPath)
    $out = [System.IO.File]::Create($outPath)
    $crypto = $null
    $ok = $false
    try {
        $in.Seek(40, [System.IO.SeekOrigin]::Begin) | Out-Null
        $crypto = New-Object System.Security.Cryptography.CryptoStream($out, $aes.CreateDecryptor(),
            [System.Security.Cryptography.CryptoStreamMode]::Write, $true)
        $buffer = New-Object byte[] 1048576
        $left = $total - 40 - 32
        while ($left -gt 0) {
            $n = $in.Read($buffer, 0, [int][Math]::Min($buffer.Length, $left))
            if ($n -le 0) { throw "$encPath is shorter than expected" }
            $crypto.Write($buffer, 0, $n)
            $left -= $n
        }
        $crypto.FlushFinalBlock()
        $ok = $true
    } finally {
        if ($crypto) { try { $crypto.Dispose() } catch { } }
        $in.Dispose(); $out.Dispose(); $aes.Dispose()
        # Never leave half of a decrypted file (family data in the clear) behind.
        if (-not $ok -and (Test-Path $outPath)) { Remove-Item $outPath }
    }
}
