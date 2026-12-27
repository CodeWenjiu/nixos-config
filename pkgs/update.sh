# Run via `nix run .#update-pkgs` from the repository root.
config=pkgs/nvfetcher.toml
sources=pkgs/_sources
if [[ ! -f $config || ! -f $sources/generated.json ]]; then
  echo 'Run update-pkgs from the nixos-config root.' >&2
  exit 1
fi

filter=()
if (( $# > 1 )); then
  echo 'Usage: update-pkgs [package]' >&2
  exit 1
elif (( $# == 1 )); then
  case "$1" in
    winc) filter=(-f '^winc(-agent|-plugins)?$') ;;
    zener) filter=(-f '^zener(-stdlib)?$') ;;
    *)
      if [[ ! $1 =~ ^[a-z0-9-]+$ || $1 == zener-stdlib || $1 == winc-agent || $1 == winc-plugins ]] ||
         ! jq -e --arg name "$1" 'has($name)' "$sources/generated.json" >/dev/null; then
        echo "Unknown package: $1" >&2
        exit 1
      fi
      filter=(-f "^$1$")
      ;;
  esac
fi

# nvfetcher cleans its output directory before fetching. Keep the working locks
# intact if an upstream is down or publishes only half of a Zener release.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp "$sources/generated.json" "$tmp/"
nvfetcher -c "$config" -o "$tmp" "${filter[@]}"
jq -e '.zener.version != null and .zener.version == .["zener-stdlib"].version' \
  "$tmp/generated.json" >/dev/null || { echo 'Zener release mismatch' >&2; exit 1; }

jq -e '.winc.version != null and .["winc-agent"].version != null and .["winc-agent"].version == .["winc-plugins"].version' \
  "$tmp/generated.json" >/dev/null || { echo 'Missing Winc release or mismatched Agent sources' >&2; exit 1; }

# nvfetcher indents empty outputHashes blocks with trailing spaces.
sed -i 's/[[:blank:]]*$//' "$tmp/generated.nix"

# Extracted lock files are read-only and live under content-addressed paths.
# Register new paths before switching the generated expressions (Git flakes).
for lock in "$tmp"/sha256-*/Cargo.lock; do
  dest="$sources/${lock#"$tmp/"}"
  if [[ ! -f $dest ]]; then
    install -Dm644 "$lock" "$dest"
  fi
  git add -N -- "$dest"
done
cp "$tmp/generated.json" "$tmp/generated.nix" "$sources/"
for lock in "$sources"/sha256-*/Cargo.lock; do
  if [[ ! -f "$tmp/${lock#"$sources/"}" ]]; then
    rm -- "$lock"
    rmdir -- "${lock%/*}"
  fi
done
