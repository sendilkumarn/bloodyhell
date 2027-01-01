# Nix packaging for Ichor

This directory provides a standalone Nix flake (`flake.nix`) and derivation
(`default.nix`) supporting `x86_64-linux`, `aarch64-linux`, and `aarch64-darwin`
(Apple silicon).

## Development shell

Enter a shell with all native build/runtime dependencies for Blood + Ichor:

```sh
nix develop ./packaging/nix
```

## Building / installing the release package

The derivation pins the release and its SHA-256 checksums. Build or run directly with

```sh
nix build ./packaging/nix
nix run ./packaging/nix -- --version
```

## Notes

- On Linux, `autoPatchelfHook` locates the bundled wgpu-native renderer and the Wayland, XCB,
  libxkbcommon, HarfBuzz, Fontconfig, FreeType, and D-Bus runtime libraries.
- On Apple silicon macOS, the derivation installs `Ichor.app` under
  `$out/Applications` and symlinks `$out/bin/ichor`.
- `x86_64-darwin` is intentionally omitted because Blood publishes no Intel
  macOS toolchain.
