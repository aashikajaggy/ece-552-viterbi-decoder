#!/usr/bin/env bash
#
# build_bench_sw.sh
#
# Build and run the EEMBC th_lite benchmark with the SOFTWARE ACS engine
# (-DUSE_SW_ACS): the SAME computeACSLoop pipeline as the RTL build
# (build_bench_hw_vm.sh), but the per-column Add-Compare-Select runs in software
# instead of the Verilator viterbi_accelerator. The software ACS is a bit-exact
# twin of the RTL, so the decoded output and golden CRCs are identical -- only
# the per-column cost differs. Diff this build's harness timing against the
# -DUSE_HW_ACCEL build for the same dataset to measure how much the hardware
# accelerator contributes to performance.
#
# No Verilator and no hw_driver.cpp/model are needed, so this builds and runs
# anywhere with plain cc (not just the VM).
#
#   ./build_bench_sw.sh [DATA]      DATA: 1=gett(default) 2=toggle 3=ones 4=zeros
#   DUMP=1 ./build_bench_sw.sh 1    also writes decoded_<set>.dat for comparison
#
set -euo pipefail

TESTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRCDIR="$(cd "$TESTDIR/.." && pwd)"                       # viterb00/
ROOT="$(cd "$TESTDIR/../../.." && pwd)"                   # telebench-git/
THLITE="$ROOT/th_lite"
TELECOM="$ROOT/telecom"
BUILD="$TESTDIR/build"
DATA="${1:-1}"

for d in "$THLITE/src" "$THLITE/x86/al" "$TELECOM"; do
    [ -d "$d" ] || { echo "ERROR: missing harness tree: $d" >&2;
                     echo "       (th_lite/ and telecom/ live beside the repo, not inside it)" >&2; exit 1; }
done
CC="${CC:-cc}"
mkdir -p "$BUILD"

# Same EEMBC harness include dirs as the hardware build; hamming CRC check on.
INC=(-I "$SRCDIR" -I "$SRCDIR/datasets" -I "$SRCDIR/.." -I "$TELECOM" -I "$THLITE/x86/al" -I "$THLITE/src")
DEF=(-DUSE_SW_ACS -DDATA_$DATA -DNON_INTRUSIVE_CRC_CHECK)
[ "${DUMP:-0}" = 1 ] && DEF+=(-DDUMP_DECODED)

echo "== compiling (software ACS, -DUSE_SW_ACS -DDATA_$DATA) =="
$CC -O2 "${DEF[@]}" "${INC[@]}" -o "$BUILD/viterbi_bench_sw" \
    "$SRCDIR/bmark_lite.c" "$SRCDIR/viterb00.c" \
    "$THLITE/src/thlib.c" "$THLITE/src/crc.c" "$THLITE/src/heap.c" \
    "$THLITE/x86/al/thal.c"

echo "== running EEMBC harness over the software ACS (DATA_$DATA) =="
"$BUILD/viterbi_bench_sw"

# ----------------------------------------------------------------------------
# FILES NEEDED (relative to the telebench-git root):
#   ece-552-viterbi-decoder/viterb00/   viterb00.c algo.h bmark_lite.c datasets/
#   th_lite/src/   thlib.c crc.c heap.c  + *.h
#   th_lite/x86/al/   thal.c  + eembc_dt.h heapport.h thcfg.h
#   telecom/   harness.h
# (No Verilator, no hw_driver.cpp, no RTL -- this is the pure-software baseline.)
# ----------------------------------------------------------------------------
