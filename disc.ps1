# Reads SYSTEM.CNF from a PS2 .iso (ISO9660, 2048-byte sectors) to tell which release it is.

$KnownDiscs = @{
    'SLUS-21315' = @{ Region = 'US (NTSC-U)';    Name = 'bulletproof-us' }
    'SLES-53734' = @{ Region = 'Europe (PAL)';   Name = 'bulletproof-eu' }
    'SLES-53994' = @{ Region = 'Europe (PAL)';   Name = 'bulletproof-eu2' }
}

function Read-Bytes($stream, [int64]$offset, [int]$count) {
    [void]$stream.Seek($offset, 'Begin')
    $buffer = New-Object byte[] $count
    $done = 0
    while ($done -lt $count) {
        $n = $stream.Read($buffer, $done, $count - $done)
        if ($n -le 0) { throw 'The file ends too early. Is the dump complete?' }
        $done += $n
    }
    ,$buffer
}

function Get-DiscSerial([string]$path) {
    $stream = [IO.File]::Open($path, 'Open', 'Read', 'Read')
    try {
        $pvd = Read-Bytes $stream 32768 2048
        if ([Text.Encoding]::ASCII.GetString($pvd, 1, 5) -ne 'CD001') { throw 'This is not a standard .iso disc image.' }
        $lba  = [BitConverter]::ToUInt32($pvd, 158)
        $size = [BitConverter]::ToUInt32($pvd, 166)
        if ($size -gt 1MB) { throw 'The disc directory looks damaged.' }
        $dir = Read-Bytes $stream ([int64]$lba * 2048) $size
        $pos = 0
        while ($pos -lt $dir.Length) {
            $len = $dir[$pos]
            if ($len -eq 0) { $pos = ([Math]::Floor($pos / 2048) + 1) * 2048; continue }
            $name = [Text.Encoding]::ASCII.GetString($dir, $pos + 33, $dir[$pos + 32])
            if ($name -eq 'SYSTEM.CNF;1') {
                $fileLba  = [BitConverter]::ToUInt32($dir, $pos + 2)
                $fileSize = [Math]::Min([BitConverter]::ToUInt32($dir, $pos + 10), 4096)
                $text = [Text.Encoding]::ASCII.GetString((Read-Bytes $stream ([int64]$fileLba * 2048) $fileSize))
                if ($text -match 'BOOT2\s*=\s*cdrom0:\\*([A-Z]{4})_(\d{3})\.(\d{2})') {
                    return '{0}-{1}{2}' -f $Matches[1].ToUpper(), $Matches[2], $Matches[3]
                }
                throw 'SYSTEM.CNF does not name a PS2 game.'
            }
            $pos += $len
        }
        throw 'No SYSTEM.CNF found. This is not a PS2 game disc.'
    }
    finally { $stream.Dispose() }
}
