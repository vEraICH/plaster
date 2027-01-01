#!/bin/sh
# Sits where `runc` sits. Writes down one call from Docker, then passes it on to the real `runc`
# and gives back runc's exit status.
#
# Each call gets a folder of its own under $CALLS. try.sh installs this file as $HOME_DIR/recorder.
HOME_DIR=/run/recorder
CALLS=$HOME_DIR/calls
REAL=/usr/bin/runc

# The start time in nanoseconds makes the folders sort in the order the calls began.
D=$CALLS/$(date +%s%N)-$$
mkdir -p "$D"

# --- What we were given. Taken first, before this script changes anything. ---
# /proc/$$ is this shell itself. The brackets start a child process, and only the child's output is
# redirected, so the list holds the descriptors the caller passed, plus this script's own file. The
# script's file is marked "close on exec" (flag 02000000). An inherited descriptor never is.
(ls -l /proc/$$/fd) > "$D/fds"
# 2>/dev/null, because Docker reads what a runtime writes to standard error, too.
(grep flags /proc/$$/fdinfo/* 2>/dev/null) > "$D/fd-flags"
tr '\0' '\n' < /proc/$$/environ > "$D/env"        # not `env`: a shell adds variables of its own
readlink /proc/$$/cwd > "$D/cwd"
tr '\0' ' ' < /proc/$PPID/cmdline > "$D/parent"
cat /proc/$$/status > "$D/status"                 # users, groups, and which signals are ignored
cat /proc/$$/cgroup > "$D/cgroup"
for word in "$@"; do printf '%s\n' "$word"; done > "$D/args"
cp $HOME_DIR/step "$D/step" 2>/dev/null

# --- The files the arguments name. ---
command='' bundle='' log='' pid_file='' process='' socket='' before=''
for word in "$@"; do
    case $before in
        --bundle) bundle=$word ;; --log) log=$word ;; --pid-file) pid_file=$word ;;
        --process) process=$word ;; --console-socket) socket=$word ;;
    esac
    case $word in create|start|state|kill|delete|exec|features|pause|resume|ps|events|update|--version)
        [ -n "$command" ] || command=$word ;;
    esac
    before=$word
done
echo "$command" > "$D/command"
if [ -n "$bundle" ]; then
    cp "$bundle/config.json" "$D/config.json"
    ls -la "$bundle" > "$D/bundle-before"
fi
[ -z "$process" ] || cp "$process" "$D/process.json"
[ -z "$socket" ] || ls -l "$socket" > "$D/socket"

# --- Pass it on, or fail on purpose. ---
# try.sh can leave a file named fail-<command>. The recorder then plays a runtime that breaks. The
# file's first word says where the reason goes, `stderr` or `log`. The rest is the reason.
if [ -f "$HOME_DIR/fail-$command" ]; then
    read -r where why < "$HOME_DIR/fail-$command"
    case $where in
        stderr) echo "$why" >&2 ;;
        log) printf '{"level":"error","msg":"%s","time":"2027-01-01T00:00:00Z"}\n' "$why" >> "$log" ;;
    esac
    status=1
elif [ "$command" = create ] || [ "$command" = exec ]; then
    # These two hand their input and output to the app, so nothing may stand between.
    "$REAL" "$@"
    status=$?
    # try.sh can leave a file named linger. The recorder then plays a runtime that leaves a process
    # of its own behind, as plaster will with its watcher, still holding the output it was given.
    if [ -f $HOME_DIR/linger ] && [ "$command" = create ]; then sleep 20 & fi
else
    # The others answer on standard output. Keep a copy of the answer.
    "$REAL" "$@" > "$D/stdout"
    status=$?
    cat "$D/stdout"
fi

# --- What the call left behind. ---
echo $status > "$D/exit"
date +%s%N > "$D/end"
[ -z "$log" ] || cp "$log" "$D/log" 2>/dev/null
[ -z "$pid_file" ] || cp "$pid_file" "$D/pid-file" 2>/dev/null
[ -z "$bundle" ] || ls -la "$bundle" > "$D/bundle-after" 2>/dev/null
exit $status
