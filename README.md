# install-go

A bash script to install or update [Go](https://go.dev) on a Linux (amd64) host.

By default it installs the latest stable release. The SHA256 checksum is always
verified before extracting — either fetched from the go.dev API or supplied
directly via `--sha256`.

## Requirements

- `curl`
- `wget`
- `python3`
- `sudo` (to write to `/usr/local/go`)

## Usage

```
install-go.sh [OPTIONS] [VERSION]
```

| Argument / Option | Description |
|---|---|
| `VERSION` | Go version to install (e.g. `1.24.0`). Defaults to the latest stable release. |
| `-s`, `--sha256 HASH` | SHA256 hash of the linux/amd64 tarball. Requires `VERSION`. Skips the go.dev API lookup. |
| `-h`, `--help` | Show help and exit. |

## Examples

```sh
# Install the latest stable release
./install-go.sh

# Install a specific version (checksum fetched from go.dev)
./install-go.sh 1.23.4

# Install a specific version with a known checksum (no API call)
./install-go.sh 1.23.4 --sha256 <hash>
```

## How it works

1. Resolves the target version and its SHA256 checksum from the
   [go.dev downloads API](https://go.dev/dl/?mode=json) (skipped when both
   `VERSION` and `--sha256` are provided).
2. Checks whether that version is already installed at `/usr/local/go` — exits
   early if so.
3. Downloads the tarball to a temporary directory.
4. Verifies the SHA256 checksum.
5. Removes any previous installation and extracts the new one to `/usr/local/go`.

## Adding Go to your PATH

The script installs Go to `/usr/local/go` but does not modify your shell
configuration. Add the following to your `~/.bashrc`, `~/.zshrc`, or equivalent:

```sh
export PATH="$PATH:/usr/local/go/bin"
```
