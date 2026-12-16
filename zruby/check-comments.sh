#!/usr/bin/env bash
set -euo pipefail
zruby=$1
expect_type_error() {
  local output
  if output=$("$zruby" -e "$1" 2>&1) || [[ $output != *"$2"* || $output != *"(TypeError)"* ]]; then
    printf 'Unexpected result for %s\n%s\n' "$1" "$output" >&2
    exit 1
  fi
}
expect_type_error '# Documentation
#: (Integer) -> Integer
# Other prose
def number(n); n; end
number("a")' 'expected Integer, got String'
expect_type_error 'Object.new #: Array[Integer]' 'names a class other than'
expect_type_error '# Outer comment
eval("Object.new #: Array[Integer]")' 'names a class other than'
