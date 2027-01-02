#!/bin/bash
# Sits where `runc` sits and passes every call on to it. Around `create` it leaves a watcher behind,
# and in `delete` it makes sure that the watcher is gone. Docker knows it as the runtime `left-behind`.
#
# try.sh chooses what each trial does by writing these into $W/settings:
KEEP=none       # what the watcher keeps of what it was given: none, extra (descriptors above 2), all
LINGER=0        # seconds the watcher goes on working after the container has ended
WAIT=30         # seconds `delete` waits for the watcher before it kills it. 0: does not look at all
CGROUP=outside  # `inside` puts the watcher into the container's own cgroup
FAIL=           # anything: `create` fails after the container and the watcher are both there
WATCHER=yes     # `no`: nothing is left behind, to compare times
SESSION=own     # `same` leaves the watcher in the session and process group it was born in
W=/run/left-behind
here=$(cd "$(dirname "$0")" && pwd)
. $W/settings

command='' pid_file='' log='' before=''
for word in "$@"; do
    case $before in --pid-file) pid_file=$word ;; --log) log=$word ;; esac
    case $word in create | start | state | kill | delete | exec | pause | resume | ps | features) [ -n "$command" ] || command=$word ;; esac
    before=$word
done
id=${!#}                     # Docker puts the container's id last
mine=$W/$id                  # what this runtime remembers of the container
note() { [ ! -d "$mine" ] || echo "$(date +%s.%N | cut -c7-14) runtime: $*" >> "$mine/notes"; }

[ $WATCHER = yes ] || exec runc "$@"
case $command in
create)
    mkdir -p "$mine"; rm -f "$mine/ready"
    (readlink /proc/$$/fd/* | grep -c '^socket') >> $W/sockets    # got by accident, see the report
    # The watcher is started first and told the process number later, through a pipe. Nobody else has
    # the pipe's writing end. So if this command fails, or is killed, the pipe closes and the watcher
    # knows that there is nothing to watch. `exec` makes the watcher a direct child of this command.
    exec 8> >(KEEP=$KEEP LINGER=$LINGER SESSION=$SESSION exec python3 "$here/watcher.py" "$mine")
    watcher=$!
    runc "$@" 8>&-           # the container must not get the pipe
    status=$?
    if [ $status = 0 ]; then
        pid=$(cat "$pid_file")
        [ $CGROUP != inside ] || echo $watcher > "/sys/fs/cgroup$(cut -d: -f3 /proc/"$pid"/cgroup)/cgroup.procs"
        echo "$pid" >&8
        # The app must not start before it is watched, so `create` ends only when the watcher is ready.
        until [ -e "$mine/ready" ]; do kill -0 $watcher || { status=1; break; }; sleep 0.05; done
    fi
    if [ $status = 0 ] && [ -n "$FAIL" ]; then
        echo '{"level":"error","msg":"left-behind: broken on purpose","time":"2027-01-01T00:00:00Z"}' >> "$log"
        status=1
    fi
    note "create ends with $status"
    exit $status
    ;;
delete)
    runc "$@"
    status=$?
    note "runc delete ended with $status"
    if [ $status = 0 ] && [ "$WAIT" != 0 ] && [ -e "$mine/lock" ]; then
        # The watcher holds a lock for as long as it lives. The kernel lets go of it, however the
        # watcher ends, so getting the lock proves that it is gone. A process number proves nothing:
        # it may already belong to somebody else.
        if flock -w "$WAIT" "$mine/lock" true; then
            note "the watcher is gone. Its last word: $(tail -1 "$mine/last-word" 2>/dev/null || echo none)"
        else
            kill -KILL "$(cat "$mine/pid")"; flock "$mine/lock" true
            note "the watcher did not end in $WAIT seconds, and was killed"
        fi
    fi
    exit $status
    ;;
*) exec runc "$@" ;;
esac
