#!/usr/bin/env bash

set -euo pipefail

GO_TARGET='/usr/local/go'

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS] [VERSION]

Install or update Go on a Linux (amd64) host.

The version info and SHA256 checksum are fetched from go.dev unless both
VERSION and --sha256 are provided, in which case no network lookup is needed.

Arguments:
  VERSION              Go version to install (e.g. 1.24.0).
                       Defaults to the latest stable release.

Options:
  -s, --sha256 HASH    Expected SHA256 hash of the linux/amd64 tarball.
                       Requires VERSION. Skips the go.dev API lookup.
  -h, --help           Show this help message and exit.

Examples:
  $(basename "$0")                        Install the latest stable Go release.
  $(basename "$0") 1.23.4                Install Go 1.23.4 (hash fetched from go.dev).
  $(basename "$0") 1.23.4 --sha256 abc…  Install Go 1.23.4 with a known hash.
EOF
}

# Parse arguments
REQUESTED_VERSION=''
REQUESTED_SHA256=''
while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        -s|--sha256)
            if [[ $# -lt 2 || "$2" == -* ]]; then
                echo "error: --sha256 requires a value" >&2
                echo "" >&2
                usage >&2
                exit 1
            fi
            REQUESTED_SHA256="$2"
            shift 2
            ;;
        -*)
            echo "error: unknown option: $1" >&2
            echo "" >&2
            usage >&2
            exit 1
            ;;
        *)
            if [[ -n "$REQUESTED_VERSION" ]]; then
                echo "error: unexpected argument: $1" >&2
                echo "" >&2
                usage >&2
                exit 1
            fi
            REQUESTED_VERSION="$1"
            shift
            ;;
    esac
done

if [[ -n "$REQUESTED_SHA256" && -z "$REQUESTED_VERSION" ]]; then
    echo "error: --sha256 requires VERSION to be specified" >&2
    echo "" >&2
    usage >&2
    exit 1
fi

# Fetch version + SHA256 for linux/amd64 from the go.dev API.
# Prints two lines: the version number, then the SHA256 hash.
resolve_release() {
    local version="$1"
    local url

    if [[ -z "$version" ]]; then
        # Stable releases only — the first entry is the latest stable.
        url='https://go.dev/dl/?mode=json'
    else
        # Include all releases so we can look up any specific version.
        url='https://go.dev/dl/?mode=json&include=all'
    fi

    curl -fsSL "$url" | python3 -c "
import json, sys

data = json.load(sys.stdin)
requested = '$version'

for release in data:
    ver = release['version'].lstrip('go')
    if requested and ver != requested:
        continue
    for f in release.get('files', []):
        if f.get('os') == 'linux' and f.get('arch') == 'amd64' and f.get('kind') == 'archive':
            print(ver)
            print(f['sha256'])
            sys.exit(0)

label = repr(requested) if requested else '(latest)'
print(f'error: no linux/amd64 release found for Go {label}', file=sys.stderr)
sys.exit(1)
"
}

installed_version() {
    if [[ -x "$GO_TARGET/bin/go" ]]; then
        "$GO_TARGET/bin/go" version | awk '{print $3}' | sed 's/^go//'
    fi
}

if [[ -n "$REQUESTED_VERSION" && -n "$REQUESTED_SHA256" ]]; then
    GO_VERSION="$REQUESTED_VERSION"
    GO_SHA256_HASH="$REQUESTED_SHA256"
else
    echo "Fetching release info from go.dev ..."
    mapfile -t release < <(resolve_release "$REQUESTED_VERSION")
    GO_VERSION="${release[0]}"
    GO_SHA256_HASH="${release[1]}"
fi

GO_TAR_FILE="go${GO_VERSION}.linux-amd64.tar.gz"
GO_DOWNLOAD_URL="https://go.dev/dl/${GO_TAR_FILE}"

current="$(installed_version)"

if [[ "$current" == "$GO_VERSION" ]]; then
    echo "Go $GO_VERSION is already installed at $GO_TARGET. Nothing to do."
    exit 0
fi

if [[ -n "$current" ]]; then
    echo "Updating Go: $current -> $GO_VERSION"
else
    echo "Installing Go $GO_VERSION"
fi

WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT

echo "Downloading $GO_DOWNLOAD_URL ..."
wget -q --show-progress -O "$WORK_DIR/$GO_TAR_FILE" "$GO_DOWNLOAD_URL"

echo "Validating checksum ..."
echo "$GO_SHA256_HASH  $WORK_DIR/$GO_TAR_FILE" | sha256sum -c -

echo "Removing previous installation at $GO_TARGET ..."
sudo rm -rf "$GO_TARGET"

echo "Extracting archive ..."
sudo tar -C "$(dirname "$GO_TARGET")" -xzf "$WORK_DIR/$GO_TAR_FILE"

echo ""
"$GO_TARGET/bin/go" version
echo "Done."
