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

# Some Ruby layouts have no corresponding compiler atom. An untyped slot
# accepts them, while a concrete slot must still reject the wrong class.
"$zruby" -e 'Record = Struct.new(:id)
items = [] #: Array[untyped]
items << (1..2)
records = {} #: Hash[String, untyped]
records["a"] = Record.new(42)
raise unless items.first == (1..2) && records["a"].id == 42'
expect_type_error 'items = [] #: Array[Integer]
items << (1..2)' 'expected Integer, got Range'
expect_type_error 'class Record; end
records = {} #: Hash[String, Record]
records["a"] = (1..2)' 'expected Record, got Range'
