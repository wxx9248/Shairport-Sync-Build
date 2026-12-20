# Shairport-Sync-Build

Distribution packages of [Shairport Sync](https://github.com/mikebrady/shairport-sync) with AirPlay 2, and of [NQPTP](https://github.com/mikebrady/nqptp), which AirPlay 2 needs for timing.

Today it builds for Debian 13 (trixie) on amd64 and arm64. Debian's own shairport-sync is the classic AirPlay 1 build and Debian has no nqptp, so these fill the gap. The packages are served from the apt repository at https://repo.wxx9248.top/debian.

## Layout

Three things vary independently, and each lives in one place.

```
sources/<package>.env           what to build: the upstream release and its tarball's SHA-256
targets/<target>/target.env     where it goes: format, container image, architectures
targets/<target>/<package>/     that target's packaging for one package, and its revision
formats/<format>.sh             how to build: one driver per package format
config.env                      vendor name and maintainer, shared by every format
scripts/                        the commands below, and lib.sh, which joins the three
```

A new upstream release is one change in `sources/`. A new distribution release is a new directory in `targets/`. A new package format is a new file in `formats/`. The workflows in `.github/workflows/` only call the scripts, so CI and a local build run the same code.

## Commands

```
scripts/container-build <target> <arch> <package>   build in the target's container (needs Docker)
scripts/build <target> <package>                    build on this machine, unprivileged
scripts/prepare <target> <package>                  install build dependencies, as root
scripts/fetch <package>                             download and verify an upstream tarball
scripts/manifest                                    every target, arch, package and version
scripts/matrix                                      the same, as the CI build matrix
scripts/release-plan                                the next release tag, if the manifest changed
scripts/check-upstream                              move sources/ to the latest upstream releases
```

Packages land in `out/<target>/`. For example:

```sh
scripts/container-build debian-trixie arm64 shairport-sync
```

## Versions and releases

A package's version is the upstream version, then the target's revision for that package, then whatever the format adds. The deb format adds the vendor and the codename: `5.8.2-1+wxx9248.trixie`. That sorts above a Debian package of the same version, and keeps file names apart between Debian releases.

To release a packaging change without a new upstream release, bump `targets/<target>/<package>/revision`. Every push to master builds, but it only releases when `scripts/manifest` differs from the `manifest.txt` of the latest release. Every release holds the packages for all targets, since repo.wxx9248.top publishes only the latest release of each source repository.

The release step needs the `REPO_DISPATCH_WEBHOOK_TOKEN` secret: a token with Contents read and write on `wxx9248/repo.wxx9248.top`.

## Adding a target

Make `targets/<name>/target.env` with `FORMAT`, `IMAGE`, `ARCHITECTURES`, and whatever its format driver asks for. For the deb format, that's `CODENAME`. Then add a `<package>/` directory, with packaging and a `revision` file containing `1`, for each package the target should build. A target builds only the packages it has directories for.

A second Debian release can start as a copy of `targets/debian-trixie/`, with a new `IMAGE` and `CODENAME`.

## Adding a format

Write `formats/<format>.sh` with the four functions that `scripts/lib.sh` describes:

- `format_platform`: the container platform for an architecture name.
- `format_version`: the package version.
- `format_prepare`: install build dependencies, as root.
- `format_build`: build from the unpacked source into the output directory.

`formats/deb.sh` is the example to follow. Package file names must not collide across targets, because a release puts every target's packages side by side.

## What the Debian packages do differently

Shairport Sync is built with AirPlay 2, PipeWire, ALSA, Avahi, libsoxr, metadata, and the D-Bus and MPRIS interfaces.

It runs as a systemd user service, because PipeWire runs in the user's session. The package creates no system user, no system service and no system bus policy. The user unit is installed but not enabled:

```sh
systemctl --user enable --now shairport-sync
loginctl enable-linger    # on a machine nobody logs in to
```

The configuration is `/etc/shairport-sync.conf`, a conffile that upgrades leave alone once edited.

NQPTP is enabled and started on install. It runs as a systemd dynamic user, with an ambient capability to bind UDP ports 319 and 320.
