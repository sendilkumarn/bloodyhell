{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  wayland,
  libxkbcommon,
  xorg,
  harfbuzz,
  fontconfig,
  freetype,
  dbus,
}:

let
  version = "0.1.0";

  sources = {
    x86_64-linux = {
      url = "https://github.com/sendilkumarn/bloodyhell/releases/download/v${version}/ichor-${version}-linux-x86_64.tar.gz";
      # Run `nix-prefetch-url` or replace with the SRI hash for a release build.
      hash = lib.fakeHash;
    };
    aarch64-linux = {
      url = "https://github.com/sendilkumarn/bloodyhell/releases/download/v${version}/ichor-${version}-linux-arm64.tar.gz";
      hash = lib.fakeHash;
    };
    aarch64-darwin = {
      url = "https://github.com/sendilkumarn/bloodyhell/releases/download/v${version}/ichor-${version}-macos-arm64.zip";
      hash = lib.fakeHash;
    };
  };

  platformSource =
    sources.${stdenv.hostPlatform.system}
      or (throw "Unsupported system for ichor: ${stdenv.hostPlatform.system}");

  linuxRuntimeLibs = [
    wayland
    libxkbcommon
    xorg.libxcb
    harfbuzz
    fontconfig
    freetype
    dbus
  ];
in
stdenv.mkDerivation {
  pname = "ichor";
  inherit version;

  src = fetchurl {
    inherit (platformSource) url hash;
  };

  nativeBuildInputs =
    [ makeWrapper ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux linuxRuntimeLibs;

  sourceRoot = ".";

  installPhase =
    if stdenv.hostPlatform.isDarwin then
      ''
        runHook preInstall
        mkdir -p "$out/Applications" "$out/bin"
        cp -R Ichor.app "$out/Applications/"
        ln -s "$out/Applications/Ichor.app/Contents/MacOS/ichor" "$out/bin/ichor"
        runHook postInstall
      ''
    else
      ''
        runHook preInstall
        bin="$(find . -maxdepth 2 -type f -name ichor | head -n 1)"
        install -Dm755 "$bin" "$out/bin/ichor"
        wrapProgram "$out/bin/ichor" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath linuxRuntimeLibs}"
        runHook postInstall
      '';

  meta = with lib; {
    description = "A native, GPU-accelerated terminal emulator written in Blood";
    homepage = "https://github.com/sendilkumarn/bloodyhell";
    license = licenses.mit;
    mainProgram = "ichor";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
