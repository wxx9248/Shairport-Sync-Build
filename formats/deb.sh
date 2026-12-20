# shellcheck shell=bash
# Format driver: Debian binary packages (.deb), built with dpkg-buildpackage.
# Sourced by scripts/lib.sh; the interface is described there.
#
# Target variables this driver reads, besides the common ones:
#
#   CODENAME   distribution codename, e.g. trixie. It goes into the changelog
#              and ends every version: 5.8.2-1+wxx9248.trixie. The suffix sorts
#              above a distribution package of the same upstream version and
#              revision, and keeps file names apart between Debian releases.
#
# Packaging layout: targets/<target>/<package>/debian/, without a changelog,
# because the changelog only carries the version and format_build writes it.

: "${CODENAME:?targets/$TARGET/target.env sets no CODENAME, which the deb format needs}"

format_platform() {
  case $1 in
    amd64) echo linux/amd64 ;;
    arm64) echo linux/arm64 ;;
    *) die "deb: no container platform known for architecture $1" ;;
  esac
}

format_version() {
  echo "$UPSTREAM_VERSION-$REVISION+$VENDOR.$CODENAME"
}

format_prepare() {
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq --no-install-recommends ca-certificates curl dpkg-dev
  # The build dependencies come from the package's own debian/control.
  apt-get build-dep -y -qq "$PACKAGING_DIR"
}

format_build() {
  local source_dir=$1 out_dir=$2 date
  command cp -R "$PACKAGING_DIR/debian" "$source_dir/debian"

  # Follows SOURCE_DATE_EPOCH when set, so rebuilds of one commit are identical.
  date=$(date -u -R -d "@${SOURCE_DATE_EPOCH:-$(date +%s)}")
  cat >"$source_dir/debian/changelog" <<EOF
$PACKAGE ($(format_version)) $CODENAME; urgency=medium

  * Upstream release $UPSTREAM_VERSION, packaging revision $REVISION.
    Source: https://github.com/$UPSTREAM_GITHUB/releases/tag/$UPSTREAM_VERSION

 -- $MAINTAINER  $date
EOF

  (cd "$source_dir" && dpkg-buildpackage --build=binary --no-sign)

  # dpkg-buildpackage writes next to the source tree. Take the packages but not
  # the -dbgsym ones, which are not published.
  find "$(dirname "$source_dir")" -maxdepth 1 -name '*.deb' ! -name '*-dbgsym_*' \
    -exec mv -t "$out_dir" {} +
}
