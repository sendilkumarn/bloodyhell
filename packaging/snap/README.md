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
- Verifies the pinned Linux release archive with SHA-256 and installs its
  executable and wgpu-native shared library together.
