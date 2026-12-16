#!/usr/bin/env bash
# Called by the bundle stage after installing Racc from the local archive.
set -euo pipefail
lab=$(cd "$(dirname "$0")/../.." && pwd)
work=$lab/.work
out=$1
gems=$LAB_GEM_REPO/gems
racc=$gems/racc-1.8.1
test -s "$racc/lib/racc/cparse.so"
ruby -I"$work/gems/racc-1.8.1/lib" "$work/gems/racc-1.8.1/bin/racc" \
  -o "$out/tokens.rb" "$lab/steep/test/tokens.y"
ruby "$lab/steep/test/racc.rb" "$out/tokens.rb" >"$out/cruby/racc.out" 2>"$out/cruby/racc.err"
(
  unset RUBYLIB RUBYOPT GEM_HOME GEM_PATH
  "$ZRUBY_PREFIX/bin/zruby" \
    -I"$racc/lib:$gems/ast-2.4.3/lib:$gems/parser-3.3.14.0/lib" \
    -r"$lab/steep/lib/racc_adapter.rb" \
    "$lab/steep/test/racc.rb" "$out/tokens.rb"
) >"$out/zruby/racc.out" 2>"$out/zruby/racc.err"
diff -u "$out/cruby/racc.out" "$out/zruby/racc.out"
diff -u "$out/cruby/racc.err" "$out/zruby/racc.err"
