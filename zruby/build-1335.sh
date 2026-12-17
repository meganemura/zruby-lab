#!/usr/bin/env bash
lab=$(cd "$(dirname "$0")/.." && pwd)
set -eu
git submodule update --init --depth=1 prism rbs test/cruby
git clone https://github.com/Hejsil/zig-clap clap
git -C clap checkout d7b9b57
git clone https://github.com/Vexu/arocc aro
git -C aro checkout 3db11bad
git clone https://github.com/jedisct1/translate-c translate-c
git -C translate-c checkout df05238
sed -i '/\.url/c\            .path = "../aro",
/\.hash/d' translate-c/build.zig.zon
sed -i 's/b\.package/b/g' translate-c/{build/Translator,test/cases}.zig
cp -r "$ZIG_LIB_DIR"/compiler/aro/* aro/src/
git -C translate-c restore --source=f200bb1 src
cp "$ZIG_LIB_DIR"/compiler/translate-c/*.zig "$ZIG_LIB_DIR"/compiler/util.zig translate-c/src/
sed -i 's|../util.zig|util.zig|' translate-c/src/main.zig
git apply "$lab/zruby/zig-1335.patch"
if [[ ${FAST_GENERATOR:-0} == 1 ]]; then
  git apply "$lab/zruby/generator.patch"
fi
git apply "$lab/zruby/arity.patch"
git apply "$lab/zruby/env.patch"
git apply "$lab/zruby/constants.patch"
git apply "$lab/zruby/const-missing.patch"
git apply "$lab/zruby/name-error.patch"
git apply "$lab/zruby/json-state.patch"
git apply "$lab/zruby/call-site.patch"
git apply "$lab/zruby/raise.patch"
git apply "$lab/zruby/untyped.patch"
git apply "$lab/zruby/variable-call.patch"
if [[ ${INDEX_COMMENTS:-0} == 1 ]]; then
  git apply "$lab/zruby/comment-index.patch"
fi
zig build -j4 "$@"
