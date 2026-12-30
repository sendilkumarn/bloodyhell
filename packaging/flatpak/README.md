# Flatpak packaging for Ichor

Build and install Ichor as a Flatpak from a built Linux binary (`./ichor`):

```sh
# 1. Build the native ichor binary at the repository root
./build.sh build --frozen

# 2. Build and install the Flatpak locally
flatpak-builder --user --install --force-clean \
  build-flatpak packaging/flatpak/io.github.sendilkumarn.ichor.yml

# 3. Run it
flatpak run io.github.sendilkumarn.ichor
```

## Notes

- Uses `org.freedesktop.Platform` `24.08` with Wayland, fallback X11, DRI GPU
  acceleration, host filesystem access, and `org.freedesktop.Flatpak` so a
  shell can spawn host tools via `flatpak-spawn --host` when needed.
- Desktop entry and AppStream metainfo use application ID `io.github.sendilkumarn.ichor`.
