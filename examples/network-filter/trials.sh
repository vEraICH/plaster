#!/bin/bash
# Tries the filter with real programs, as other users, beside Docker's filter, and with things going wrong.
# Run it in the throwaway machine of docs/lab.md. README.md says how to build the three programs it needs.
#
#     VM_TIMEOUT=600 $LAB/vmrun "$PWD" './trials.sh <networkfilter> <probe> <syscallfilter>'
[ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
# A network of its own, in which nothing but this machine can be reached.
[ -n "$OWN_NETWORK" ] || OWN_NETWORK=1 exec unshare --net "$0" "$@"
busybox ip link set lo up
filter=$1 probe=$2 docker="$3 $PWD/../system-call-filter/docker-default.json"
app="/usr/bin/python3 -I $PWD/app.py"
# Programs look for a service on this machine before they ask who a user is. Those lines are left out here.
short() { grep -v 'not the network' | sed -n 1,7p; }
user="setpriv --reuid 1000 --regid 1000 --clear-groups"

echo "== The example itself, five times"
for _ in 1 2 3 4 5; do "$filter" | sed 's/process [0-9]*/process N/'; done | sort | uniq -c
echo "== An app without the filter";               $app
echo "== The same app with it";                    "$filter" $app
echo "== In new namespaces of its own";            "$filter" unshare --pid --fork --mount-proc sh -c 'echo "app: I am process $$"; exec '"$app" | short
echo "== As user 1000, set after the filter";      "$filter" $user $app | short
echo "== Put on by user 1000";                     $user "$filter"
echo "== Put on by root without CAP_SYS_ADMIN";    setpriv --bounding-set -sys_admin "$filter"
echo "== Two such filters on one process";         "$filter" "$filter"
echo "== This one first, then Docker's";           "$filter" $docker $app | short
echo "== Other ways out, without the filter";      "$probe"
echo "== Other ways out, with it";                 "$filter" "$probe"

echo "== A process the app left behind";           "$filter" $app orphan; sleep 3
echo "== The supervisor itself under Docker's filter"; $docker "$filter"
echo "== The supervisor is killed"
"$filter" $app again 6 & sleep 2.2; kill -9 $!; sleep 3
echo "== The supervisor is killed while a question waits"
"$filter" $app again 6 & sleep 1.2; kill -STOP $!; sleep 2; echo "(killing it now)"; kill -9 $!; sleep 3
# This cannot be undone, so it comes last.
echo "== The machine forbids looking into other processes, even for root"
echo 3 > /proc/sys/kernel/yama/ptrace_scope && "$filter"
