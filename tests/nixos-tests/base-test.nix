{ pkgs, ... }:

pkgs.testers.runNixOSTest {
  name = "azd-base-functionality";

  nodes.machine = { config, pkgs, ... }: {
    imports = [
      ../../nixos/base
      ../../nixos/evidence
      ../../nixos/audit
    ];
    azd.enable = true;
    azd.evidence.enable = true;
    azd.audit.enable = true;
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    # System boots and basic services are running
    machine.succeed("azd version")

    # /nix/store is read-only
    machine.fail("touch /nix/store/test-file")

    # Audit daemon is active
    machine.succeed("systemctl is-active auditd")

    # Core tools are available
    machine.succeed("sha256sum --version")
    machine.succeed("gpg --version")
    machine.succeed("jq --version")

    # Evidence directory is writable
    machine.succeed("mkdir -p /evidence/test && rm -rf /evidence/test")
  '';
}
