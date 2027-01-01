#!/bin/bash
# Sits where `runc` sits, and passes every call on to it. Around `create` it sets the watches that
# the trial asked for: some before the container's namespaces exist, some after, but before the app
# starts. That is what plaster will be able to do, because plaster will be the runtime.
. "$(dirname "$0")/common.sh"
bundle=$PWD before='' pid_file='' command=''
for word in "$@"; do
    case $before in --bundle) bundle=$word ;; --pid-file) pid_file=$word ;; esac
    case $word in create | start | state | kill | delete | exec) [ -n "$command" ] || command=$word ;; esac
    before=$word
done
[ "$command" = create ] || exec runc "$@"

root=$(jq -r .root.path "$bundle/config.json")
echo "$root" > $W/root
cp "$bundle/config.json" $W/config.json
tr '\0' '\n' < /proc/$$/environ > $W/runtime-env
printf '%s\n' "$@" > $W/runtime-args
start_watches $W/plan-before "$root"
runc "$@"
status=$?
[ $status != 0 ] || start_watches $W/plan-after "$root" "$(cat "$pid_file")" "$bundle/config.json"
exit $status
