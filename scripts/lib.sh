# shellcheck shell=bash
# Shared by every script in this directory. Source it; don't run it.
#
# The repository has three axes, and each lives in one place:
#
#   sources/<package>.env        what to build: the upstream release, pinned
#   targets/<target>/            where it goes: one distribution release, with
#                                its own packaging for each package it builds
#   formats/<format>.sh          how to build: one driver per package format
#
# load_package joins the three. After it, a format driver sees:
#
#   PACKAGE              package name, the same in sources/ and targets/
#   TARGET, TARGET_DIR   target name and its directory
#   PACKAGING_DIR        targets/<target>/<package>, this package's packaging
#   UPSTREAM_GITHUB      owner/repository on GitHub
#   UPSTREAM_VERSION     release tag, which is also the upstream version
#   UPSTREAM_SHA256      SHA-256 of that tag's source tarball
#   REVISION             packaging revision, from targets/<target>/<package>/revision
#   VENDOR, MAINTAINER   from config.env
#   FORMAT, IMAGE, ARCHITECTURES and any other variable in the target.env
#
# A format driver defines these functions (see formats/deb.sh):
#
#   format_platform <arch>   container platform that builds <arch>, e.g. linux/arm64
#   format_version           the package version for this target
#   format_prepare           as root, in IMAGE: install the build dependencies
#   format_build <src> <out> unprivileged: build from the unpacked upstream
#                            source in <src>, leaving the packages in <out>.
#                            File names must not collide across targets.

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

die() {
  echo "${0##*/}: $*" >&2
  exit 1
}

# shellcheck source=../config.env
. "$ROOT/config.env"

list_targets() {
  local dir
  for dir in "$ROOT"/targets/*/; do
    basename "$dir"
  done
}

# Packages a target builds: those it has packaging for.
list_packages() {
  local dir
  for dir in "$ROOT/targets/$1"/*/; do
    if [ -f "$dir/revision" ]; then
      basename "$dir"
    fi
  done
}

# UPSTREAM_* are read by the format drivers and scripts/fetch.
# shellcheck disable=SC2034
load_source() {
  local GITHUB VERSION SHA256
  [ -f "$ROOT/sources/$1.env" ] || die "no such package: $1 (sources/$1.env missing)"
  # shellcheck source=/dev/null
  . "$ROOT/sources/$1.env"
  UPSTREAM_GITHUB=${GITHUB:?sources/$1.env sets no GITHUB}
  UPSTREAM_VERSION=${VERSION:?sources/$1.env sets no VERSION}
  UPSTREAM_SHA256=${SHA256:?sources/$1.env sets no SHA256}
}

load_target() {
  TARGET=$1
  TARGET_DIR=$ROOT/targets/$TARGET
  [ -f "$TARGET_DIR/target.env" ] || die "no such target: $TARGET (targets/$TARGET/target.env missing)"
  # shellcheck source=/dev/null
  . "$TARGET_DIR/target.env"
  : "${FORMAT:?targets/$TARGET/target.env sets no FORMAT}"
  : "${IMAGE:?targets/$TARGET/target.env sets no IMAGE}"
  : "${ARCHITECTURES:?targets/$TARGET/target.env sets no ARCHITECTURES}"
  [ -f "$ROOT/formats/$FORMAT.sh" ] || die "target $TARGET uses unknown format $FORMAT"
  # shellcheck source=/dev/null
  . "$ROOT/formats/$FORMAT.sh"
}

load_package() {
  load_target "$1"
  PACKAGE=$2
  PACKAGING_DIR=$TARGET_DIR/$PACKAGE
  [ -f "$PACKAGING_DIR/revision" ] || die "target $TARGET has no packaging for $PACKAGE"
  load_source "$PACKAGE"
  REVISION=$(<"$PACKAGING_DIR/revision")
  [[ $REVISION =~ ^[1-9][0-9]*$ ]] || die "targets/$TARGET/$PACKAGE/revision is not a positive integer"
}

# Where scripts/fetch keeps verified upstream tarballs.
tarball_path() {
  echo "$ROOT/build/sources/$PACKAGE-$UPSTREAM_VERSION.tar.gz"
}
