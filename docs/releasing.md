# Releasing Ichor

A release is a pull request. Nothing is tagged, built or published until that
pull request merges, and the version in the tree is the only source of truth
for what gets released.

## The flow

```
Actions -> "Prepare a release" -> version 0.2.0
        -> PR "release: v0.2.0"   (CI runs, you edit the changelog)
        -> merge
        -> tag.yml tags v0.2.0 and calls release.yml
        -> GitHub Release with every artifact
        -> PR against the Homebrew tap
```

1. **Run `Prepare a release`** from the Actions tab with the new version.
   `scripts/bump-version.sh` moves `package.blood`, `main.blood`'s `VERSION`
   constant and `CHANGELOG.md`, the workflow checks the result still builds,
   and it opens `release/v0.2.0` as a pull request.
2. **Edit the changelog on that branch.** The generated section is a list of
   commit subjects — a starting point, not release notes.
3. **Merge it.** `tag.yml` sees a version on `main` with no tag, creates
   `v0.2.0`, and calls `release.yml` directly. It has to call it rather than
   rely on the tag: a tag pushed with `GITHUB_TOKEN` starts no workflow.
4. **`release.yml` builds and publishes.** Three runners, six artifacts, one
   `SHA256SUMS.txt`, and notes from `scripts/release-notes.sh`.
5. **Merge the tap pull request** to make `brew install` serve the new version.

To rehearse the whole build without releasing anything, run `Release Ichor`
from the Actions tab with `publish` left off. It builds every artifact and
publishes none of them. Do that before the first real tag.

That rehearsal is the only pre-tag cover for macOS. `Test Ichor` runs
exclusively on Ubuntu, so it packages the Linux tarball and AppImage on every
change but never exercises `bundle.sh`, `codesign` or `hdiutil` — the macOS
bundle, its signature and the disk image are first built at release time
unless the rehearsal is run.

## What gets built

| Runner | Build base | Platform | Artifacts |
|---|---|---|---|
| `macos-26` | the runner | `macos-arm64` | `.dmg`, `.zip` |
| `ubuntu-24.04` | `ubuntu:22.04` container | `linux-x86_64` | `.tar.gz`, `.AppImage` |
| `ubuntu-24.04-arm` | `ubuntu:22.04` container | `linux-arm64` | `.tar.gz`, `.AppImage` |

The Linux artifacts are built inside a container of the oldest Ubuntu LTS still
in standard support, not on the runner's own 24.04. See [the glibc
floor](#the-glibc-floor) for why, and for when to raise it.

GitHub's macOS arm64 runners are capacity constrained, and a job can fail
without ever starting: *"The job was not acquired by Runner of type hosted even
after multiple attempts."* That has already happened on this repository. It is
not a problem with the build — re-run the failed job from the Actions tab. The
other platforms are unaffected, and `publish` will not run until every build
job succeeds, so a release is never published half-built.

Locally, `./scripts/dist.sh` builds whatever the host can build, into `dist/`.

**There is no Intel Mac artifact and there cannot be one.** Blood publishes no
`macos-x86_64` toolchain, and `blood build --target` offers only Apple arm64
slices plus Linux x86-64 and arm64. `ichor_platform` in `scripts/lib.sh`
refuses an Intel Mac rather than producing something broken.

## Homebrew: a formula, not a cask

Homebrew stopped accepting casks that fail Gatekeeper checks on 2026-09-01 and
removed the `--no-quarantine` flag
([Homebrew/brew#20755](https://github.com/Homebrew/brew/issues/20755)). Ichor is
ad-hoc signed but has no Developer ID signature and no notarization, so it
cannot ship as a cask at all.

A formula is not a workaround for that — it is a different mechanism. Homebrew
applies `com.apple.quarantine` only to cask artifacts, so a formula install
lands an app that launches normally. This was verified: a local tap install of
the generated formula produced an `Ichor.app` carrying only
`com.apple.provenance`, and `brew test` passed.

### Setting the tap up, once

```sh
gh repo create sendilkumarn/homebrew-tap --public \
  --description "Homebrew tap for Ichor"
```

Then, in this repository's settings:

- **Variable** `HOMEBREW_TAP_REPO` = `sendilkumarn/homebrew-tap`
- **Secret** `HOMEBREW_TAP_TOKEN` = a fine-grained token with
  *Contents: read and write* and *Pull requests: read and write* on the tap
  repository only

The variable is what the `homebrew` job keys off; without it the job is
skipped, and without the secret it warns and exits cleanly rather than failing
the release. Homebrew addresses the tap as `sendilkumarn/tap` — it drops the
`homebrew-` prefix — so users run:

```sh
brew install sendilkumarn/tap/ichor
```

## Signing and notarization, when you want it

Everything is in place except the certificate. `scripts/bundle.sh` already
seals the bundle with the hardened runtime and honours `CODESIGN_IDENTITY`, so
with an Apple Developer ID ($99/year) the change is:

1. Add secrets: the Developer ID Application certificate as a base64 `.p12`,
   its password, the Team ID, and an App Store Connect API key for notarytool.
2. In `release.yml`'s macOS build, import the certificate into a temporary
   keychain and set `CODESIGN_IDENTITY` to `Developer ID Application: ...`.
3. After `./scripts/dist.sh`, run `xcrun notarytool submit --wait` on the zip
   and `xcrun stapler staple` the app, then rebuild the DMG from the stapled
   bundle.

Once that is in place a cask becomes possible too. The core cask tap also
requires notability — roughly 75 stars, 30 forks or 30 watchers — so a
personal tap stays the route for a while regardless.

## Bumping the Blood toolchain

`.github/blood-toolchain.env` is the single pin for every workflow. Bump the
version and all three checksums together:

```sh
curl -fsSL https://github.com/anomalyco/blood/releases/download/v0.0.30/SHA256SUMS.txt
```

Run `blood toolchain use 0.0.30` with the target version to update the local
pin in `package.blood`. Then run `blood pkg update` to refresh Blood's packages
at the matching tag. Commit the manifest, CI pin and lockfile together.

## What guards the pipeline

| Workflow | When | Guards |
|---|---|---|
| `Test Ichor` | every change | check, test, the Linux tarball and AppImage packaged on the same old base as a release, then installed and opened |
| `Lint CI` | every change | actionlint over the workflows, shellcheck over the scripts |
| `macOS packaging check` | Sundays 05:00 UTC, or on demand | `bundle.sh`, `codesign`, `hdiutil`, and the zip's single-root layout |
| Dependabot | Sundays | pinned action SHAs |

The macOS check is a schedule rather than a pull-request job on purpose. GitHub's
macOS arm64 runners are capacity constrained enough that a job can fail without
ever starting; that is intolerable on a pull request and irrelevant overnight.
It verifies the things nothing else can: that the bundle's seal passes
`codesign --verify --deep --strict`, that the disk image mounts and the app
inside it runs and reports the right version, and that the zip still has
exactly one top-level entry — which is what lets Homebrew's strip find
`Ichor.app` where the formula expects it.

Dependabot covers the actions only. `.github/blood-toolchain.env` is bumped by
hand, because its three checksums have to move together.

## Provenance

Released artifacts carry a signed build attestation from
`actions/attest-build-provenance`, naming the workflow and the commit that
produced them. A checksum proves a file did not change in transit; provenance
proves which build made it. Anyone can check one:

```sh
gh attestation verify ichor-0.1.0-linux-x86_64.tar.gz --repo sendilkumarn/ichor
```

The `publish` job needs `id-token: write` to sign and `attestations: write` to
store them, which is why its permissions are wider than `contents: write`.

## The scripts

| Script | Does |
|---|---|
| `scripts/lib.sh` | version cross-check, platform slug, checksums, verified downloads |
| `scripts/bump-version.sh` | moves the tree to a new version and seeds the changelog |
| `scripts/bundle.sh` | builds and ad-hoc signs `Ichor.app` |
| `scripts/dmg.sh` | wraps the bundle in a drag-to-install disk image |
| `scripts/appimage.sh` | builds the Linux AppImage with a pinned `appimagetool` |
| `scripts/install-wgpu-native.sh` | installs the pinned wgpu-native the Linux renderer needs |
| `scripts/appimage-lint.sh` | applies appimage.github.io's name and AppDir rules locally |
| `scripts/install-probe.sh` | installs the artifacts the way a user does and runs them |
| `scripts/window-probe.sh` | runs the AppImage under Xvfb and fails unless a window appears |
| `scripts/glibc-floor.sh` | refuses a build that asks the host for too new a glibc |
| `scripts/dist.sh` | every artifact for the host platform, plus checksums |
| `scripts/homebrew-formula.sh` | renders the formula from a published `SHA256SUMS.txt` |
| `scripts/release-notes.sh` | writes the release body |
| `scripts/icons.sh` | regenerates the PNGs and `.icns` from the SVG |

Each one runs standalone and takes an optional output directory, so any step
can be reproduced by hand when a release goes wrong.

## What the AppImage does and does not do

It is not a dependency-free build, and it cannot be. Every library Ichor links
for windowing and text — `libwayland-client`, `libxcb`, `libfontconfig`,
`libfreetype`, `libharfbuzz` — is on the
[AppImage excludelist](https://github.com/AppImageCommunity/pkg2appimage/blob/master/excludelist),
meaning it has to come from the host or rendering breaks. `scripts/appimage.sh`
bundles only the direct dependencies that are safe to carry — `libxkbcommon`,
`libdbus-1` and `libwgpu_native.so`, the renderer, which is most of the
AppImage's size — and still needs the host for the rest. What the AppImage
buys is one executable file, a desktop entry and an icon — not portability
across distributions with no graphics stack.

It is named `Ichor-<version>-<arch>.AppImage` while every other artifact is
named `ichor-<version>-<platform>`, and the difference is deliberate. The
[appimage.github.io](https://appimage.github.io) catalog tests the name: an
AppImage must not carry `linux` in it, since they all are for Linux, and an
all-lowercase name marks a command line tool — one whose desktop file sets
`Terminal=true`, which Ichor's does not. Renaming it back breaks the catalog
entry.

## The glibc floor

Ichor's Linux binaries are built inside a container of the oldest Ubuntu LTS
release still in standard support, currently `ubuntu:22.04` (glibc 2.35), named
in `ichor.yml` and `release.yml`. That release ships Clang 14, below both
Blood's floor of 16 and `pkg/ui`'s of 19, so `setup-blood` installs LLVM 19
from apt.llvm.org on top of it.

This is not a preference. A dynamically linked binary can only ask for the
glibc it was linked against, and glibc is forward- but not backward-compatible:
a binary built on 24.04 references `GLIBC_2.38` and refuses to start anywhere
older, whatever the AppImage bundles, because `libc` itself has to come from
the host. The catalog tests on that oldest LTS and a 24.04 build dies there
before it opens a window. Bundling the C library with its loader would work
too, but not for an AppImage that takes `libwayland`, `libGL` and the rest of
the graphics stack from the host: those would then be loaded against two
different `libc`s.

A container rather than the `ubuntu-22.04` runner label, which GitHub
[retires on 2027-04-17](https://github.com/actions/runner-images/issues/14254),
with brownouts from March; the image stays pullable long after.

`scripts/glibc-floor.sh` enforces this. `scripts/appimage.sh` runs it over the
AppDir before packaging — on every build, in CI and locally alike — and it
fails if any file references a glibc above the floor or carries
`GLIBC_ABI_DT_RELR`. So a build base that drifts upward is caught there rather
than by a user whose terminal will not open. Given a finished `.AppImage`
instead of an AppDir it unpacks it and checks that, which is how to check one
that has already been released. Its floor is a default in the script; raise it
with the image.

**When 22.04 leaves standard support (April 2027), raise the image to the next
LTS**, so the floor keeps tracking what the catalog tests on rather than
sinking below it. Nothing bumps it for you: Dependabot's `github-actions`
ecosystem reads `uses:`, not `container.image`. It is named by tag rather than
digest on purpose — what the build depends on is the Ubuntu series, and the tag
is what keeps it on that series' latest patched build, exactly as the unpinned
`apt-get install` in `setup-blood` does for everything else it needs.

## The renderer

`pkg/ui` draws through [wgpu-native](https://github.com/gfx-rs/wgpu-native) on
Linux, and links it as `optional=wgpu_native`: **present only when its headers
were found at compile time, absent otherwise, and the build succeeds either
way.** A binary built without it starts, answers `--version`, runs every
headless test, and then exits 2 the moment it tries to open a window, saying
only:

```
ui linux: built without the wgpu-native v29 renderer; rebuild with
webgpu/webgpu.h and webgpu/wgpu.h on the include path.
```

Every Linux release up to and including 0.1.1 shipped exactly that. Nothing
caught it: the release confirmed `ichor --version`, which answers fine without
a renderer, and the catalog's first report was a glibc crash that happened
earlier and hid it.

So the build installs wgpu-native first:

```sh
sudo ./scripts/install-wgpu-native.sh     # -> /usr, beside the Wayland headers
./scripts/dist.sh
```

**Into a system prefix, which is not a detail.** `pkg/ui` decides whether to
compile its renderer with `__has_include(<webgpu/webgpu.h>)`, exactly as it
does for the Wayland, XCB and Fontconfig headers that come from `/usr/include`.
Its README describes reaching a private prefix with a `BLOOD_CC` Clang wrapper
and `-I`; that works inside `pkg/ui`'s own repository but not for a package
that merely depends on it, because Blood's store sandbox reads the files each
external package's C sources open and refuses any outside that package's root:

```
refused external package `ui`: `.../wgpu-native/include/webgpu/webgpu.h`
is outside package root `.../pkgs/<hash>`
```

`setup-blood` installs it for every Linux job, so the rehearsal and the release
build alike carry a renderer.

Three things now refuse a renderer-less Linux build, at the artifact rather
than the build log:

| Check | Refuses |
|---|---|
| `ichor_require_renderer` in `scripts/lib.sh` | a binary with no `libwgpu_native` in its `NEEDED` entries; runs on every build |
| `scripts/appimage.sh` | an AppDir the library did not travel into |
| `scripts/dist.sh` | a tarball whose `lib/` the library cannot be resolved for |

The library ships next to the binary — `lib/libwgpu_native.so` in the tarball,
`usr/lib/` in the AppImage — and the shipped copies of the executable are
repointed at it with `ichor_set_rpath`, so neither artifact needs
`LD_LIBRARY_PATH`. That uses `patchelf` rather than a link flag because Blood
accepts `-Wl,-rpath` only for system directories and refuses `$ORIGIN` on Linux
outright, so the linker cannot be asked for it. The build itself links the
renderer from `/usr/lib` and records no rpath, which is correct for the build
machine and useless on anyone else's.

**At runtime this needs a Vulkan driver**, because the renderer requests a
Vulkan adapter and nothing else. Without one it reports `ui wgpu: no Vulkan
graphics adapter` and exits. On Debian and Ubuntu that is `libvulkan1` plus the
driver for the GPU (`mesa-vulkan-drivers` covers Intel and AMD, and llvmpipe
for software rendering).

## What actually gets tested, and by what

Every bug that reached a user in 0.1.0 and 0.1.1 was the same shape: a green
build log and a broken artifact. The glibc floor, the AppImage's name, the
missing renderer, the formula that would have dropped it — none were visible
from the build, and all were visible in the thing that shipped. So the checks
read the artifact.

| Check | Asks | Catches |
|---|---|---|
| `ichor_require_renderer` | is the renderer linked? | a build with no `libwgpu_native` in `NEEDED` |
| `scripts/glibc-floor.sh` | what glibc does it demand? | a build on too new a base |
| `scripts/appimage-lint.sh` | does the catalog's test pass? | the name and desktop rules, locally |
| `scripts/install-probe.sh` | do the files land where the executable looks? | a dropped library, an rpath that is right only on the build machine |
| `scripts/window-probe.sh` | does a window open? | everything else, including what no static check can see |

Only the last one answers the question a user asks, and it is the one that was
missing. `ichor --version`, which is all the release used to check, answers
perfectly well from a binary that cannot draw.

The rehearsal and the release share one definition —
`.github/actions/package` — because twice in a row a release failed on a step
`ichor.yml` did not have, both times because the two were separate copies kept
in step by hand.
