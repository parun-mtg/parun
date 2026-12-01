#!/usr/bin/env bash
# Cloud environment setup for parun (docs/agents/cloud-environment.md): find
# or install Nix, enter the dev shell, configure cabal, fetch card data, build
# dependencies. The project itself changes too often for a prebuilt copy to
# stay useful, so sessions build it themselves.
set -euo pipefail
cd "$(dirname "$0")/.."
export USER=root HOME=/root PATH="/root/.nix-profile/bin:$PATH"
export NIX_CONFIG='experimental-features = nix-command flakes'

# 1. Use the image's Nix if it has one, else install it. An installed Nix
# builds as root: the image has no nixbld group, so the group is left empty.
if ! command -v nix >/dev/null; then
  mkdir -p /etc/nix
  printf 'build-users-group =\n%s\n' "$NIX_CONFIG" > /etc/nix/nix.conf
  curl -fsSL https://releases.nixos.org/nix/nix-2.35.2/install | sh -s -- --no-daemon --yes
fi

# 2. Enter the dev shell. The session's GitHub proxy refuses github: inputs,
# so fetch each as an archive tarball, nested inputs by their path. Sessions
# never load the shell, so link its tools into /usr/local/bin, which is on
# their PATH. The wasm toolchain comes from release assets, which sessions
# can fetch but only this script can install.
overrides=()
while read -r name url; do overrides+=(--override-input "$name" "$url"); done < <(jq -r '
  . as $lock
  | def inputs($node; $path): ($lock.nodes[$node].inputs // {}) | to_entries[]
      | select(.value | type == "string") | [$path + [.key], .value] as $edge
      | $edge, inputs($edge[1]; $edge[0]);
  inputs($lock.root; []) | $lock.nodes[.[1]].locked as $l | select($l.type == "github")
  | "\(.[0] | join("/")) https://github.com/\($l.owner)/\($l.repo)/archive/\($l.rev).tar.gz"' flake.lock)
shell() { nix develop --no-write-lock-file "${overrides[@]}" . --command bash -c "$1"; }
shell 'for tool in ghc cabal cabal-gild hooky hlint ormolu nixfmt \
  wasm32-wasi-ghc wasm32-wasi-cabal wasm-opt wasmtime node; do
  path=$(command -v "$tool") || { echo "no $tool in the dev shell" >&2; exit 1; }
  ln -sf "$(dirname "$path")"/* /usr/local/bin/; done'

# 3. Configure cabal. cabal.project already turns off shared and dynamic objects.
# GHC gets -j4 directly: the machine has four cores, the package graph is nearly
# a chain, and the shared semaphore is unreliable.
cat > cabal.project.local <<'EOF'
benchmarks: True
flags: +pedantic
ignore-project: False
jobs: 4
tests: True

program-options
  ghc-options: -j4 +RTS -A64m -RTS
EOF

# 4. Fetch MTGJSON and mtgish into _scratch/ beside the build, which they
# must not push past the snapshot's time limit. mtgish comes as a tarball,
# like the flake inputs. A failure here must not stop sessions starting.
mkdir -p _scratch
mtgjson() {
  curl -fsSL "https://mtgjson.com/api/v5/$1.json.gz" | gunzip > "_scratch/$1.json.part" &&
    mv "_scratch/$1.json.part" "_scratch/$1.json"
}
(mtgjson AllPrintings) || true &
(mtgjson AtomicCards &&
  jq -f script/ingest/candidates.jq _scratch/AtomicCards.json > _scratch/candidates.json) || true &
(rm -rf _scratch/mtgish && mkdir _scratch/mtgish &&
  curl -fsSL https://github.com/i5jb/mtgish/archive/HEAD.tar.gz |
  tar -xz --strip-components=1 -C _scratch/mtgish) || true &

# 5. Build dependencies. A failure here must not stop sessions starting.
shell 'cabal update && cabal build all --only-dependencies' || true
wait
