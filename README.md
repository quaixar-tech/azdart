# Azdart by Quaixar

**Reproducible forensic infrastructure built on NixOS.**
Immutable, declarative, cryptographically verifiable.

> *"Don't trust our word. Trust the math."*

**Current release:** Azureus v0.5.0-alpha

---

## What is Azdart?

Azdart is a **forensic infrastructure** based on NixOS that allows examiners, defense teams, and courts to mathematically verify every step of a digital forensic analysis.

- **Bit-for-bit reproducible** analysis environments
- **Cryptographically verifiable** system binaries
- **Declarative and auditable** via a single `configuration.nix`
- **Ephemeral root** (impermanence) — zero cross-case contamination
- **System Signature** — unique hash of the entire analysis environment
- **Genesis Certificate** — verification against official release before analysis
- **Hash-Chained Logs** — tamper-evident audit trail (blockchain primitive)
- **Case Seal** — cryptographic binding of all case components
- **Anti-forensics detection** — YARA rules for timestomping and log tampering
- **Local AI** — 100% private, GDPR compliant (plugin, not evidence)

## Quick Start

```bash
git clone https://github.com/quaixar-tech/azdart.git
cd azdart

nix build .#azd-cli        # Build the CLI
./result/bin/azd --help     # Verify it works
nix flake check              # Validate all modules
```

**Prerequisites:** Nix >= 2.18 with flakes enabled, Git, Docker (optional for ISO).

## Architecture: Three Tiers

| Tier | What | Tools |
|------|------|-------|
| **TIER 1** | Native forensic tools | YARA, Sleuthkit, Wireshark, Ghidra, Binwalk, ClamAV... |
| **TIER 2** | Commercial tools in VMs | EnCase, Cellebrite, FTK, X-Ways (ephemeral or evidence mode) |
| **TIER 3** | Local AI/ML | Ollama (CodeLlama, Mistral), Whisper, Tesseract OCR |

## Project Structure

```
azdart/
├── flake.nix                  # Project entry point (inputs + outputs)
├── nixos/                     # NixOS modules
│   ├── base/                  #   System base (boot, networking, users)
│   ├── impermanence/          #   Ephemeral root filesystem (tmpfs /)
│   ├── security/              #   Hardening: AppArmor, Firejail
│   ├── evidence/              #   LUKS2, SHA-256 hashing, GPG signing, chain of custody
│   ├── audit/                 #   Immutable logging, auditd, SIEM export
│   ├── tools/                 #   Forensic tools by category
│   ├── vms/                   #   Forensic VMs (QEMU/KVM)
│   ├── ai/                    #   Local AI (Ollama, Whisper, OCR)
│   └── profiles/              #   Configuration profiles
├── cli/                       # `azd` CLI tool
├── iso/                       # Booteable ISO configuration
├── tests/                     # Integration + CLI tests
└── .github/workflows/         # CI/CD pipeline
```

## Key Features

- **LUKS2 full disk encryption** — Windows cannot see the Azdart disk
- **Forensic/Repair modes** — Read-only by default, read-write requires justification
- **Immutable audit trail** — All mode changes and disk mounts are logged (append-only)
- **XFCE desktop** with VSCodium, Firefox ESR, forensic tools
- **NTFS support** — Mount and analyze Windows drives

## CLI Usage

```bash
azd status                                       # System integrity
azd signature                                    # System Signature (for reports)
azd genesis 2025-001                             # Genesis Certificate
azd case create --id 2025-001 --type ransomware  # New case (auto-genesis + GPG)
azd case close 2025-001                          # Seal + sign + archive
azd case verify-seal case.azd-seal               # Independent verification
azd init                                         # Wizard (guided config)
azd profile set malware-sandbox                  # Switch case profile
azd logs verify                                  # Verify hash-chained logs
azd session replay --case 2025-001               # Replay analysis session
azd verify --evidence disk.E01 --hash abc123...  # Verify external evidence
azd report --case 2025-001 --lang es             # Expert report (ES/EN)
azd mode forensic                                # Set forensic mode (read-only)
azd mount /dev/sda1 /mnt/windows                 # Mount disk (respects mode)
azd vm start 2025-001 encase --preserve          # Start forensic VM
azd ai analyze malware.exe                       # AI triage (not evidence)
```

## Using as a NixOS Module

Import individual modules into your own NixOS configuration:

```nix
{
  inputs.azdart.url = "github:quaixar-tech/azdart";

  outputs = { self, nixpkgs, azdart, ... }: {
    nixosConfigurations.my-workstation = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        azdart.nixosModules.azd-base
        azdart.nixosModules.azd-tools
        azdart.nixosModules.azd-evidence
        ./hardware-configuration.nix
        { azd.enable = true; azd.tools.disk.enable = true; }
      ];
    };
  };
}
```

## Documentation

- **[DEVELOPMENT.md](docs/DEVELOPMENT.md)** — How to add tools, modify modules, build the ISO, and install on SSD

## License

GPL-3.0 — See [LICENSE](LICENSE)
