{ pkgs, ... }:

pkgs.testers.runNixOSTest {
  name = "azd-reproducibility";

  nodes = {
    machine1 = { ... }: {
      imports = [ ../../nixos/base ];
      azd.enable = true;
    };
    machine2 = { ... }: {
      imports = [ ../../nixos/base ];
      azd.enable = true;
    };
  };

  testScript = ''
    machine1.wait_for_unit("multi-user.target")
    machine2.wait_for_unit("multi-user.target")

    # Both machines must produce the same system hash
    hash1 = machine1.succeed("nixos-version --hash").strip()
    hash2 = machine2.succeed("nixos-version --hash").strip()
    assert hash1 == hash2, f"System hashes differ: {hash1} vs {hash2}"

    # Both machines must have the same hostname
    host1 = machine1.succeed("hostname").strip()
    host2 = machine2.succeed("hostname").strip()
    assert host1 == host2, f"Hostnames differ: {host1} vs {host2}"
  '';
}
