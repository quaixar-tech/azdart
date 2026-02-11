rule Timestomp_Tool_SetMace
{
    meta:
        description = "Detects SetMace or timestomp utilities"
        author = "Azdart"
        category = "antiforensics"
        severity = "high"

    strings:
        $s1 = "SetMace" ascii nocase
        $s2 = "timestomp" ascii nocase
        $s3 = "NtSetInformationFile" ascii
        $s4 = "SetFileTime" ascii
        $s5 = "FILE_BASIC_INFORMATION" ascii

    condition:
        uint16(0) == 0x5A4D and (any of ($s1, $s2) or 2 of ($s3, $s4, $s5))
}

rule Timestomp_PowerShell
{
    meta:
        description = "Detects PowerShell timestamp manipulation"
        author = "Azdart"
        category = "antiforensics"
        severity = "high"

    strings:
        $ps1 = "CreationTime" ascii nocase
        $ps2 = "LastWriteTime" ascii nocase
        $ps3 = "LastAccessTime" ascii nocase
        $ps4 = "Set-ItemProperty" ascii nocase
        $ps5 = "[System.IO.File]::SetCreationTime" ascii nocase
        $ps6 = "[System.IO.File]::SetLastWriteTime" ascii nocase
        $ps7 = "touch -t" ascii

    condition:
        2 of them
}

rule Timestomp_Touch_Abuse
{
    meta:
        description = "Detects scripts that manipulate timestamps via touch"
        author = "Azdart"
        category = "antiforensics"
        severity = "medium"

    strings:
        $t1 = "touch -t" ascii
        $t2 = "touch -d" ascii
        $t3 = "touch -r" ascii
        $t4 = "utime(" ascii
        $t5 = "utimensat(" ascii
        $t6 = "futimens(" ascii

    condition:
        2 of them
}

rule MFT_Manipulation
{
    meta:
        description = "Detects tools that directly modify NTFS MFT entries"
        author = "Azdart"
        category = "antiforensics"
        severity = "critical"

    strings:
        $m1 = "\\$MFT" ascii
        $m2 = "FILE0" ascii
        $m3 = "STANDARD_INFORMATION" ascii
        $m4 = "\\$STANDARD_INFORMATION" ascii
        $m5 = "SetMftTimestamp" ascii nocase

    condition:
        uint16(0) == 0x5A4D and 2 of them
}
