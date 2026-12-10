#!/usr/bin/env bash
# Installs the Upsun CLI from its GitHub release. Run by action.yml.
set -euo pipefail

repo=upsun/cli
releases_url=https://github.com/$repo/releases

fail() {
  echo "::error::$*" >&2
  exit 1
}

# Windows arm64 runs the amd64 build under emulation, as there is no arm64 build.
case "$RUNNER_OS/$RUNNER_ARCH" in
  Linux/X64) platform=linux_amd64; ext=tar.gz ;;
  Linux/ARM64) platform=linux_arm64; ext=tar.gz ;;
  macOS/X64 | macOS/ARM64) platform=darwin_all; ext=tar.gz ;;
  Windows/X64 | Windows/ARM64) platform=windows_amd64; ext=zip ;;
  *) fail "Unsupported runner: $RUNNER_OS $RUNNER_ARCH" ;;
esac

version=${INPUT_VERSION:-latest}
if [ "$version" = latest ]; then
  # The latest release redirects to its tag, which avoids an API request.
  url=$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' "$releases_url/latest") ||
    fail "Failed to find the latest release"
  version=${url##*/}
fi
version=${version#v}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$ ]] || fail "Invalid version: $version"

cache_dir=$RUNNER_TOOL_CACHE/upsun/$version/$RUNNER_ARCH
temp_dir=${RUNNER_TEMP:-/tmp}
if [ "$RUNNER_OS" = Windows ]; then
  cache_dir=$(cygpath -u "$cache_dir")
  temp_dir=$(cygpath -u "$temp_dir")
fi

if [ -f "$cache_dir.complete" ]; then
  echo "Found upsun $version in the tool cache"
else
  archive=upsun_${version}_${platform}.$ext
  tmp=$(mktemp -d "$temp_dir/setup-cli.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT

  echo "Downloading $archive"
  curl -fsSL --retry 3 -o "$tmp/$archive" "$releases_url/download/v$version/$archive" ||
    fail "Failed to download $archive"
  curl -fsSL --retry 3 -o "$tmp/checksums.txt" "$releases_url/download/v$version/checksums.txt" ||
    fail "Failed to download checksums.txt"

  expected=$(awk -v f="$archive" '$2 == f { print $1 }' "$tmp/checksums.txt")
  [ -n "$expected" ] || fail "$archive is not in checksums.txt"
  if command -v sha256sum >/dev/null; then
    actual=$(sha256sum "$tmp/$archive" | cut -d' ' -f1)
  else
    actual=$(shasum -a 256 "$tmp/$archive" | cut -d' ' -f1)
  fi
  [ "$actual" = "$expected" ] || fail "Checksum mismatch for $archive: expected $expected, got $actual"
  echo "Verified the checksum"

  # Releases are immutable, so GitHub attests their assets. The gh CLI is on GitHub-hosted runners.
  if [ "${GITHUB_SERVER_URL:-}" = https://github.com ] && [ -n "${GH_TOKEN:-}" ] &&
    command -v gh >/dev/null && gh release verify-asset --help >/dev/null 2>&1; then
    gh release verify-asset "v$version" "$tmp/$archive" --repo "$repo" ||
      fail "Failed to verify the release attestation of $archive"
  else
    echo "::notice::Skipped verifying the release attestation, as the gh CLI or a token is unavailable"
  fi

  mkdir -p "$tmp/extract"
  if [ "$ext" = zip ]; then
    # Windows' own tar (bsdtar) reads zip files, unlike Git Bash's, which may not have unzip.
    "$(cygpath -u "$SYSTEMROOT")/System32/tar.exe" -xf "$(cygpath -w "$tmp/$archive")" -C "$(cygpath -w "$tmp/extract")"
  else
    tar -xzf "$tmp/$archive" -C "$tmp/extract"
  fi

  rm -rf "$cache_dir"
  mkdir -p "$cache_dir"
  cp -R "$tmp/extract/." "$cache_dir/"
  touch "$cache_dir.complete"
fi

bin_dir=$cache_dir
if [ "$RUNNER_OS" = Windows ]; then
  bin_dir=$(cygpath -w "$cache_dir")
fi

echo "$bin_dir" >>"$GITHUB_PATH"
echo "UPSUN_CLI_NO_INTERACTION=1" >>"$GITHUB_ENV"
{
  echo "version=$version"
  echo "path=$bin_dir"
} >>"$GITHUB_OUTPUT"

echo "Installed upsun $version"
