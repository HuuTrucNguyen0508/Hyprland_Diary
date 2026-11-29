#!/usr/bin/env bash

base_dir="/mnt/games/Wuthering Waves"

if ! command -v bbe >/dev/null 2>&1; then
    echo "Error: bbe is not installed."
    exit 1
fi

version_dir=$(find "$base_dir" -maxdepth 1 -type d -name "[0-9]*.[0-9]*.[0-9]*.[0-9]*" | sort -V | tail -n1)

if [ -z "$version_dir" ]; then
    echo "No Wuthering Waves version directory found."
    exit 1
fi

echo "Using version directory: $version_dir"
cd "$version_dir" || exit 1

if ! grep -a -q $'\x12AllowsTransparency' launcher_main.dll; then
    echo "launcher_main.dll is already patched or does not contain the expected pattern."
    exit 0
fi

if [ ! -f launcher_main.dll.bak ]; then
    cp launcher_main.dll launcher_main.dll.bak
fi

bbe -e 's/\x12AllowsTransparency/\x09IsEnabled\x1bA\x00\x03AAAAA/' launcher_main.dll.bak > launcher_main.dll

echo "Patch applied successfully."
