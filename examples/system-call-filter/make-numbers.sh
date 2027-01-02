#!/bin/sh
# Writes numbers.blood: the number of every system call, by name, for five kinds of processor.
# They come from the tables in the kernel's own source, which are the same the kernel is built from.
#
#     ./make-numbers.sh v6.18 > numbers.blood
set -eu
version=$1
from=https://raw.githubusercontent.com/torvalds/linux/$version
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
curl -fsSL "$from/arch/x86/entry/syscalls/syscall_64.tbl" -o "$T/x86_64"   # holds x32 too
curl -fsSL "$from/arch/x86/entry/syscalls/syscall_32.tbl" -o "$T/x86"
curl -fsSL "$from/scripts/syscall.tbl" -o "$T/arm64"
curl -fsSL "$from/arch/arm/tools/syscall.tbl" -o "$T/arm"

# In each table: the number, the group it belongs to, the name.
pick() {   # pick <column> <table> <groups>: prints "column name number"
    awk -v column="$1" -v groups=" $3 " '$1 ~ /^[0-9]+$/ && index(groups, " " $2 " ") { print column, $3, $1 }' "$T/$2"
}
cat <<END
/// The number of every system call, by name. Written by \`make-numbers.sh\` from Linux $version.
/// Do not change it by hand.
namespace syscallfilter.numbers

/// One call on each line: its name, then its number on x86-64, on 32-bit x86, on x32, on 64-bit ARM
/// and on 32-bit ARM. A dash means that this kind of processor does not have it.
pub const TABLE: str = """
END
{
    pick 2 x86_64 "common 64"
    pick 3 x86 "i386"
    pick 4 x86_64 "common x32"
    pick 5 arm64 "common 64 renameat rlimit memfd_secret"   # as in arch/arm64/kernel/Makefile.syscalls
    pick 6 arm "common"
    # 32-bit ARM has five calls of its own, far above the others: arch/arm/include/uapi/asm/unistd.h.
    echo "6 breakpoint 983041"; echo "6 cacheflush 983042"; echo "6 usr26 983043"
    echo "6 usr32 983044"; echo "6 set_tls 983045"
    echo "6 sync_file_range2 341"   # another name for arm_sync_file_range, and the one settings use
} | awk '{ number[$2, $1] = $3; names[$2] = 1 }
    END { for (n in names) { line = n
        for (c = 2; c <= 6; c++) line = line " " ((n, c) in number ? number[n, c] : "-")
        print line } }' | LC_ALL=C sort
echo '"""'
