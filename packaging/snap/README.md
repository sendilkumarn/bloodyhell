# Snap packaging for Ichor

Build and install Ichor as a classic Snap on Linux (`amd64` and `arm64`):

```sh
# From the repository root
snapcraft pack --directory packaging/snap

# Install the resulting snap locally
sudo snap install --classic --dangerous ichor_*.snap
```

## Notes

- Uses `confinement: classic` (standard for terminal emulators) so shells and
  host developer tools run unrestricted.
- Downloads and SHA-256 verifies the exact Blood toolchain pinned in
  `.github/blood-toolchain.env`, then builds with `--frozen`.
