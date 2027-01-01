#!/bin/sh
# Prints what the recorder wrote down: every call in order with its exit status, then what the first
# `create` was given, then every setting in the two config.json files.
# Long container names become <id> and the folder Docker hands over becomes <bundle>, so that two
# runs can be compared.
cd "${1:-/run/recorder/calls}" || exit 1
short() {
    sed -E 's/[0-9a-f]{64}/<id>/g; s#(/var)?/run/docker/containerd/daemon/io.containerd.runtime.v2.task/moby/<id>#<bundle>#g'
}

last=
for call in *; do
    step=$(cat "$call/step")
    [ "$step" = "$last" ] || printf '\n== %s\n' "$step"
    last=$step
    printf '%s -> %s\n' "$(tr '\n' ' ' < "$call/args")" "$(cat "$call/exit" 2>/dev/null || echo 'no answer')"
done | short

# The folder of the first `create` made during a step.
first_create() { for call in *; do [ "$(cat "$call/step")" = "$1" ] && [ "$(cat "$call/command")" = create ] && echo "$call" && return; done; }

for step in "docker run hello-world" "docker run -it alpine sh"; do
    call=$(first_create "$step")
    printf '\n== what `create` was given: %s\n' "$step"
    {
        echo "working folder: $(cat "$call/cwd")"
        echo "called by: $(cat "$call/parent")"
        echo "descriptors:"; grep -o '[0-9]* -> .*' "$call/fds" | grep -v '/recorder$'
        echo "names in the environment: $(cut -d= -f1 "$call/env" | sort | tr '\n' ' ')"
        grep -E 'SigIgn|SigBlk|Umask' "$call/status"
        echo "the folder afterwards:"; tail -n +4 "$call/bundle-after"
    } | short
    # Every setting, one line each. A list's entries share a line. The long list of system calls
    # is left out (the names, not the rest of each entry).
    command -v jq >/dev/null || continue
    printf '\n== settings in config.json: %s\n' "$step"
    jq -r 'del(.linux.seccomp.syscalls[].names) | [paths(type != "object" and type != "array" or length == 0)
        | map(if type == "number" then "[]" else . end) | join(".")] | unique[]' "$call/config.json"
done
