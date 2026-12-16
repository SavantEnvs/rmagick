#!/usr/bin/env bash
# mayhem/build.sh — build rmagick's C++ extension (RMagick2.so) twice and the fuzz harnesses.
#  1. mayhem/build-fuzz: the extension with $SANITIZER_FLAGS + SanCov + DWARF 3 (what the targets load)
#  2. one libFuzzer binary + one -standalone reproducer per Ruby fuzz script in mayhem/fuzz/
#  3. mayhem/build-test: the extension with the project's normal flags (what mayhem/test.sh loads)
# Ruby (/opt/toolchains/ruby) and ImageMagick (apt) come from the image; nothing is fetched here.
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
: "${SRC:=/mayhem}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS
RUBY=${RUBY:-ruby}
cd "$SRC"

TARGETS="from_blob read_inline marshal draw pixels color_struct profile imagelist image_methods"

# Ruby VALUEs must stay on the real stack for Ruby's conservative GC: no ASan fake stack.
SAN_EXTRA=""
case "$SANITIZER_FLAGS" in *address*) SAN_EXTRA="-fsanitize-address-use-after-return=never" ;; esac

build_ext() { # <dir> <cflags> <ldflags>
  local dir="$1" flags="$2" ldflags="$3"
  mkdir -p "$dir"
  ( cd "$dir"
    # mkmf re-runs are idempotent; it writes Makefile/extconf.h/mkmf.log into the build dir only.
    "$RUBY" "$SRC/ext/RMagick/extconf.rb" --with-cflags="$flags" --with-cxxflags="$flags" --with-ldflags="$ldflags" >/dev/null
    make -j"$MAYHEM_JOBS" V=0 >/dev/null )
}

# 1) instrumented extension
FUZZ_FLAGS="$SANITIZER_FLAGS $SAN_EXTRA $DEBUG_FLAGS -O1 -fsanitize=fuzzer-no-link"
build_ext "$SRC/mayhem/build-fuzz" "$FUZZ_FLAGS" "$SANITIZER_FLAGS"

# 2) harnesses
RB_INC="-I$("$RUBY" -rrbconfig -e 'print RbConfig::CONFIG["rubyhdrdir"]') -I$("$RUBY" -rrbconfig -e 'print RbConfig::CONFIG["rubyarchhdrdir"]')"
RB_LIBDIR="$("$RUBY" -rrbconfig -e 'print RbConfig::CONFIG["libdir"]')"
mkdir -p "$SRC/mayhem/bin"
OBJ="$SRC/mayhem/bin"
$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c "$SRC/mayhem/lsan_off.cc" -o "$OBJ/lsan_off.o"
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o "$OBJ/standalone_main.o"
for t in $TARGETS; do
  $CC $SANITIZER_FLAGS $SAN_EXTRA $DEBUG_FLAGS $RB_INC -DRMAGICK_SRC="\"$SRC\"" -DFUZZ_SCRIPT="\"$t\"" \
      -c "$SRC/mayhem/harness/fuzz_rmagick.c" -o "$OBJ/fuzz_$t.o"
  # linked with clang++ so the C++ UBSan runtime (vptr checks in RMagick2.so) is present
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE "$OBJ/fuzz_$t.o" "$OBJ/lsan_off.o" \
      -L"$RB_LIBDIR" -Wl,-rpath,"$RB_LIBDIR" -lruby -o "$SRC/fuzz_$t"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS "$OBJ/standalone_main.o" "$OBJ/fuzz_$t.o" "$OBJ/lsan_off.o" \
      -L"$RB_LIBDIR" -Wl,-rpath,"$RB_LIBDIR" -lruby -o "$SRC/fuzz_$t-standalone"
done

# 3) normal-flags extension for the functional oracle
build_ext "$SRC/mayhem/build-test" "-O2 $COVERAGE_FLAGS" "$COVERAGE_FLAGS"
echo "build.sh: done"
