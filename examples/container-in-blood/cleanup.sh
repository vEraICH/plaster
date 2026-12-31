#!/bin/sh
# Removes the container's root folder.
umount /tmp/plaster-box 2>/dev/null
rmdir /tmp/plaster-box 2>/dev/null
echo "cleaned up"
