/* AEGIS-OS YARA rules — bundled starter set (extend with signed updates) */
import "pe"
import "elf"

rule AEGIS_Webshell_Eval
{
    meta:
        author = "Piexed Inc Core Engineer"
        description = "PHP webshell eval/base64 pattern"
    strings:
        $a = "eval($_POST" nocase
        $b = "eval($_GET" nocase
        $c = "eval(base64_decode" nocase
        $d = "shell_exec($_" nocase
        $e = "passthru($_" nocase
    condition:
        any of them
}

rule AEGIS_Reverse_Shell_Bash
{
    meta:
        description = "Bash reverse shell one-liner"
    strings:
        $a = "/dev/tcp/"
        $b = "bash -i >&"
        $c = "0>&1"
    condition:
        2 of them
}

rule AEGIS_ELFM_Barebone_Malware
{
    meta:
        description = "ELF with no section headers (packed stub)"
    condition:
        uint32(0) == 0x464c457f and elf.number_of_sections == 0
}

rule AEGIS_SSH_AuthorizedKeys_Tamper
{
    meta:
        description = "Script that injects an SSH key"
    strings:
        $a = "authorized_keys"
        $b = "ssh-rsa " nocase
        $c = "ssh-ed25519 " nocase
    condition:
        $a and any of ($b, $c)
}
