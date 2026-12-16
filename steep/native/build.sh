# Called by setup in .work. Hash preprocessed sources to include the actual
# headers selected by the compiler, even when switching ZRuby installations.
build_extension() (
  set -euo pipefail
  local output="$work/native/$1.so"
  shift
  local flags=(-shared -fPIC -I"$prefix/include/zruby-4.1.0" -I"$work/native" -include "$lab/steep/native/compat.h")
  local key
  key=$({
    cc --version
    printf '%s\0' "${flags[@]}" "$@" "${LIBRARY_PATH:-}"
    cc "${flags[@]}" -E "$@"
  } | sha256sum)
  if [[ -s $output && -f $output.key && $(<"$output.key") == "$key" ]]; then
    echo "Cached ${output##*/}"
    return
  fi
  echo "Building ${output##*/}"
  cc "${flags[@]}" "$@" -o "$output.tmp"
  mv "$output.tmp" "$output"
  echo "$key" > "$output.key"
)
