{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  unzip,
  vulkan-loader,
  wayland,
  libxkbcommon,
  xorg,
  harfbuzz,
  fontconfig,
  freetype,
  dbus,
}:

let
  version = "0.1.3";

  sources = {
    x86_64-linux = {
      url = "https://github.com/sendilkumarn/ichor/releases/download/v${version}/ichor-${version}-linux-x86_64.tar.gz";
      hash = "sha256-Z3j/i0kfJxRdyHtVbXaKF8Iu5Q9FMqHCd+EDTq4yR7c=";
    };
    aarch64-linux = {
      url = "https://github.com/sendilkumarn/ichor/releases/download/v${version}/ichor-${version}-linux-arm64.tar.gz";
      hash = "sha256-1I6VUP9QVj7u6sGFzOE24RXEPZm32ieMlGHD81qjbwQ=";
    };
    aarch64-darwin = {
      url = "https://github.com/sendilkumarn/ichor/releases/download/v${version}/ichor-${version}-macos-arm64.zip";
      hash = "sha256-nY4JVIIbYmSpV9pU6xc0vjqXN9ETZyzRkIvwXtbQcns=";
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
    lib.optionals stdenv.hostPlatform.isDarwin [ unzip ]
    ++ lib.optionals stdenv.hostPlatform.isLinux [ autoPatchelfHook ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux linuxRuntimeLibs;

  runtimeDependencies = lib.optionals stdenv.hostPlatform.isLinux [ vulkan-loader ];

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
        install -Dm755 ichor "$out/bin/ichor"
        install -Dm755 lib/libwgpu_native.so "$out/lib/libwgpu_native.so"
        install -Dm644 ${./LICENSE.wgpu-native} "$out/share/licenses/ichor/LICENSE.wgpu-native"
        addAutoPatchelfSearchPath "$out/lib"
        runHook postInstall
      '';

  # libwgpu_native.so loads libvulkan.so.1 via dlopen; autoPatchelfHook only adds
  # runtimeDependencies to executables, so give the library its own RUNPATH entry.
  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf --add-rpath "${lib.makeLibraryPath [ vulkan-loader ]}" "$out/lib/libwgpu_native.so"
  '';

  meta = with lib; {
    description = "A native, GPU-accelerated terminal emulator written in Blood";
    homepage = "https://github.com/sendilkumarn/ichor";
    license = licenses.mit;
    mainProgram = "ichor";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
