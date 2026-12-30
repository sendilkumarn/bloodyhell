{
  description = "Ichor — a native, GPU-accelerated terminal emulator written in Blood";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        ichor = pkgs.callPackage ./default.nix { };
        default = ichor;
      });

      apps = forAllSystems (pkgs: rec {
        ichor = {
          type = "app";
          program = "${self.packages.${pkgs.system}.ichor}/bin/ichor";
        };
        default = ichor;
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages =
            with pkgs;
            [
              clang
              tmux
            ]
            ++ pkgs.lib.optionals pkgs.stdenv.isLinux [
              lld
              pkg-config
              wayland
              libxkbcommon
              xorg.libxcb
              harfbuzz
              fontconfig
              freetype
              dbus
            ];
        };
      });
    };
}
