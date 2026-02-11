rule Log_Cleaner_Windows
{
    meta:
        description = "Detects Windows event log clearing tools"
        author = "Azdart"
        category = "antiforensics"
        severity = "critical"

    strings:
        $s1 = "wevtutil cl" ascii nocase
        $s2 = "Clear-EventLog" ascii nocase
        $s3 = "ClearEventLog" ascii
        $s4 = "wevtutil.exe" ascii nocase
        $s5 = "Remove-EventLog" ascii nocase
        $s6 = "ELClearEventLogFile" ascii

    condition:
        2 of them
}

rule Log_Cleaner_Linux
{
    meta:
        description = "Detects Linux log clearing and tampering activity"
        author = "Azdart"
        category = "antiforensics"
        severity = "high"

    strings:
        $l1 = "truncate -s 0" ascii
        $l2 = "> /var/log/" ascii
        $l3 = "cat /dev/null >" ascii
        $l4 = "shred -zu" ascii
        $l5 = "rm -rf /var/log" ascii
        $l6 = "journalctl --vacuum" ascii
        $l7 = "history -c" ascii
        $l8 = "unset HISTFILE" ascii
        $l9 = "export HISTSIZE=0" ascii

    condition:
        2 of them
}

rule Log_Editor_Tool
{
    meta:
        description = "Detects known log editing/wiping tools"
        author = "Azdart"
        category = "antiforensics"
        severity = "critical"

    strings:
        $t1 = "logcleaner" ascii nocase
        $t2 = "zapper" ascii nocase
        $t3 = "utmpx" ascii
        $t4 = "wtmpx" ascii
        $t5 = "lastlog" ascii
        $t6 = "bleachbit" ascii nocase
        $t7 = "secure-delete" ascii nocase
        $t8 = "srm" ascii

    condition:
        3 of them
}

rule Evidence_Destructor
{
    meta:
        description = "Detects secure deletion and evidence destruction tools"
        author = "Azdart"
        category = "antiforensics"
        severity = "critical"

    strings:
        $d1 = "shred" ascii
        $d2 = "wipe" ascii
        $d3 = "secure-delete" ascii
        $d4 = "srm -sz" ascii
        $d5 = "dd if=/dev/urandom of=" ascii
        $d6 = "dd if=/dev/zero of=" ascii
        $d7 = "cipher /w:" ascii nocase
        $d8 = "sdelete" ascii nocase
        $d9 = "Eraser.exe" ascii nocase

    condition:
        2 of them
}

rule USN_Journal_Deletion
{
    meta:
        description = "Detects NTFS USN Journal manipulation"
        author = "Azdart"
        category = "antiforensics"
        severity = "critical"

    strings:
        $u1 = "fsutil usn deletejournal" ascii nocase
        $u2 = "\\$UsnJrnl" ascii
        $u3 = "FSCTL_DELETE_USN_JOURNAL" ascii
        $u4 = "DeviceIoControl" ascii

    condition:
        2 of them
}
