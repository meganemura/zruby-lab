# Run from any directory after setting lab and work.
unpack_gems() (
  set -euo pipefail
  cd "$work/cache"
  manifest="$lab/steep/deps/$1.sha256"
  while read -r digest archive; do
    if [[ ! -f $archive ]]; then
      curl -fsSL --retry 2 "https://rubygems.org/gems/$archive" -o "$archive.part"
      echo "$digest  $archive.part" | sha256sum --quiet -c -
      mv "$archive.part" "$archive"
    fi
  done < "$manifest"
  sha256sum --quiet -c "$manifest"
  while read -r digest archive; do
    [[ -d ../gems/${archive%.gem} ]] || ruby -S gem unpack "$archive" --target ../gems
  done < "$manifest"
)
