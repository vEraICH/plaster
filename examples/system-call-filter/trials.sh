#!/bin/bash
# Compares this example with `runc`, and tries when a filter can be installed. Run it in the
# throwaway machine of docs/lab.md. It needs `runc`, `jq` and the two programs built outside:
#
#     blood build -o /tmp/filter && cc -O1 -static -o /tmp/probe probe.c
#     $LAB/vmrun "$PWD" './trials.sh /tmp/filter /tmp/probe'
[ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
filter=$1 probe=$2
W=/tmp/work; B=$W/bundle
mkdir -p $B/rootfs/proc $B/rootfs/dev && cp "$probe" $B/rootfs/probe && for name in sh sleep; do cp /usr/bin/busybox $B/rootfs/$name; done
(cd $B && runc spec && mv config.json plain.json)

# in_runc <setting> <program and arguments>: the same setting, installed by runc.
in_runc() {
    setting=$1; shift
    jq --slurpfile from "$setting" '.linux.seccomp = $from[0].linux.seccomp | .process.terminal = false
        | .process.noNewPrivileges = false | .process.args = $ARGS.positional' --args "$@" < $B/plain.json > $B/config.json
    runc run --bundle $B one
}
length() { echo "  $1: $(($("$probe" dump "$2" | wc -c) / 8)) instructions"; }

echo "== The example, as it is"
"$filter" docker-default.json

# Docker's list, and what Docker does not use: one processor only, every test, two conditions in one
# entry, two on one argument, entries that disagree, and the other actions.
jq '.linux.seccomp |= (.architectures = ["SCMP_ARCH_X86_64"] | .defaultErrnoRet = 5
    | .syscalls |= map(.names -= ["socket", "personality", "alarm", "pause", "sync", "readahead"] | select(.names != [])) + [
    {names: ["socket"], action: "SCMP_ACT_ALLOW", args: [{index: 0, value: 3, op: "SCMP_CMP_GT"}, {index: 1, value: 5, op: "SCMP_CMP_LE"}]},
    {names: ["socket"], action: "SCMP_ACT_ERRNO", errnoRet: 7, args: [{index: 0, value: 1, op: "SCMP_CMP_EQ"}]},
    {names: ["unshare"], action: "SCMP_ACT_ALLOW", args: [{index: 0, value: 255, valueTwo: 17, op: "SCMP_CMP_MASKED_EQ"}]},
    {names: ["readahead"], action: "SCMP_ACT_ALLOW", args: [{index: 1, value: 4294967295, op: "SCMP_CMP_GT"}]},
    {names: ["personality"], action: "SCMP_ACT_ALLOW", args: [{index: 0, value: 40, op: "SCMP_CMP_GE"}, {index: 0, value: 20, op: "SCMP_CMP_LT"}]},
    {names: ["alarm"], action: "SCMP_ACT_ERRNO", errnoRet: 7, args: [{index: 0, value: 1, op: "SCMP_CMP_NE"}]},
    {names: ["alarm"], action: "SCMP_ACT_ALLOW"},
    {names: ["pause"], action: "SCMP_ACT_TRAP"}, {names: ["sync"], action: "SCMP_ACT_KILL_PROCESS"},
    {names: ["vhangup"], action: "SCMP_ACT_KILL"}, {names: ["uselib"], action: "SCMP_ACT_LOG"}])' docker-default.json > $W/odd.json

for setting in docker-default.json $W/odd.json; do
    echo "== ${setting##*/}: every call, under this example and under runc"
    "$filter" $setting "$probe" calls > $W/mine
    in_runc $setting /probe calls > $W/runc
    echo "answers from this example:"; cut -d' ' -f5 $W/mine | sort | uniq -c
    # Calls with the same two answers become one line, with the first few of them.
    paste -d' ' $W/mine $W/runc | awk '$5 != $10 { n++; key = $1 ": " $5 ", with runc " $10
            if (!(key in seen)) order[++m] = key
            if (++seen[key] <= 12) which[key] = which[key] " " $2 "(" $3 "," $4 ")" }
        END { print n + 0, "answers differ from those of runc"
            for (i = 1; i <= m; i++) print "  " order[i] ", " seen[order[i]] " times:" which[order[i]] }'
done

echo "== How long the programs are, read back from the kernel"
"$filter" docker-default.json /usr/bin/sleep 60 & mine=$!
in_runc docker-default.json /sleep 60 & waiting=$!
until theirs=$(runc ps -f json one 2>/dev/null | jq '.[0]') && [ "${theirs:-null}" != null ] && grep -qz sleep /proc/$theirs/cmdline; do sleep 1; done
length "this example" $mine; length runc "$theirs"
grep -H Speculation_Store /proc/$mine/status /proc/$theirs/status
kill $mine; runc kill one KILL; wait $waiting $mine 2>/dev/null

echo "== Who may install it"
jq '.process.noNewPrivileges = true' docker-default.json > $W/given-up.json
jq '.linux.seccomp.syscalls |= map(.names -= ["execve"])' docker-default.json > $W/no-execve.json
show='grep -E "^(NoNewPrivs|Seccomp):" /proc/self/status | tr "\n\t" "  "; echo'
echo "root:";                                  "$filter" docker-default.json /bin/sh -c "$show"
echo "user 1000:";                             setpriv --reuid 1000 --clear-groups "$filter" docker-default.json /bin/sh -c "$show"
echo "user 1000, no new privileges:";          setpriv --reuid 1000 --clear-groups "$filter" $W/given-up.json /bin/sh -c "$show"
echo "root without CAP_SYS_ADMIN:";            setpriv --bounding-set -sys_admin "$filter" docker-default.json /bin/sh -c "$show"
echo "== What still works after it: plaster's own last steps"
"$filter" docker-default.json /usr/bin/python3 -I -c '
import ctypes, os
c = ctypes.CDLL(None, use_errno=True)
def tell(name, answer): print(" ", name, "works" if answer >= 0 else "error %d" % ctypes.get_errno())
tell("unshare", c.unshare(0x20000)); tell("sethostname", c.sethostname(b"x", 1)); tell("mount", c.mount(b"none", b"/tmp", None, 1 << 18, None))
tell("pivot_root", c.syscall(155, b".", b".")); tell("umount2", c.umount2(b"/nowhere", 2)); tell("chdir", c.chdir(b"/"))
tell("close_range", c.syscall(436, 100, 200, 0)); tell("prctl, drop one from the bounding set", c.prctl(24, 21, 0, 0, 0))
tell("setgroups", c.setgroups(0, None)); tell("setgid", c.setgid(1000)); tell("setuid", c.setuid(1000))'
echo "a setting without execve:"; "$filter" $W/no-execve.json /bin/sh -c "$show"
in_runc $W/no-execve.json /sleep 0; echo "runc ends with $?"
