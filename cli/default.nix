{ lib, stdenv, makeWrapper, bash, coreutils, gnupg, jq, findutils }:

stdenv.mkDerivation rec {
  pname = "azd-cli";
  version = "0.6.0-alpha";

  src = ./.;

  nativeBuildInputs = [ makeWrapper ];
  buildInputs = [ bash coreutils gnupg jq findutils ];

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/lib/azd

    # Install library modules
    cp lib/*.sh $out/lib/azd/

    # Install main CLI
    cp azd $out/bin/azd
    chmod +x $out/bin/azd

    # Patch library path
    substituteInPlace $out/bin/azd \
      --replace 'AZDART_LIB_DIR="$(dirname "$(readlink -f "$0")")/lib"' \
                'AZDART_LIB_DIR="'"$out"'/lib/azd"'

    # Wrap with runtime dependencies
    wrapProgram $out/bin/azd \
      --prefix PATH : ${lib.makeBinPath [ coreutils gnupg jq findutils ]}

    # Install shell completions
    mkdir -p $out/share/bash-completion/completions
    mkdir -p $out/share/zsh/site-functions
    cp completions/azd.bash $out/share/bash-completion/completions/azd 2>/dev/null || true
    cp completions/azd.zsh  $out/share/zsh/site-functions/_azd          2>/dev/null || true

    runHook postInstall
  '';

  meta = with lib; {
    description = "Azdart CLI — forensic infrastructure management";
    license = licenses.gpl3Only;
    platforms = platforms.linux;
    mainProgram = "azd";
  };
}
