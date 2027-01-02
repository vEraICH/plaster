#!/bin/bash
# The same question, put to Docker itself. Run it through docker.sh of docs/lab.md, with its alpine image:
#
#     VM_TIMEOUT=900 $LAB/vmrun "$PWD" 'bash $LAB/docker.sh "bash try-docker.sh"'     ($LAB written out)
#
# `--device-cgroup-rule` adds lines to the setting. "All" makes the filter let everything through.
[ "$(hostname)" = throwaway-vm ] || { echo "only in the throwaway machine" >&2; exit 2; }
head -c 1M /dev/zero > /tmp/disk && printf 'the secret of the host\n' | dd of=/tmp/disk conv=notrunc status=none && losetup /dev/loop0 /tmp/disk
all=(--device-cgroup-rule 'b *:* rwm') image=alpine:3.22 make='mknod /new b 7 0 && head -c 22 /new; echo'
echo "== docker run alpine, makes a file for the host's disk";  docker run --rm $image sh -c "$make" 2>&1
echo "== the same, with the filter letting all disks through";  docker run --rm "${all[@]}" $image sh -c "$make" 2>&1
echo "== the same, without CAP_MKNOD";                          docker run --rm --cap-drop MKNOD "${all[@]}" $image sh -c "$make" 2>&1
echo "== an image that holds such a file already, without CAP_MKNOD"
docker run --name maker $image mknod /new b 7 0 && docker commit maker with-device > /dev/null && docker save with-device -o /tmp/image.tar &&
    docker rmi -f with-device > /dev/null && docker load -q -i /tmp/image.tar
docker run --rm --cap-drop MKNOD with-device sh -c 'ls -l /new; head -c 22 /new; echo' 2>&1
echo "== the same, with the filter letting all disks through";  docker run --rm --cap-drop MKNOD "${all[@]}" with-device sh -c 'head -c 22 /new; echo' 2>&1
