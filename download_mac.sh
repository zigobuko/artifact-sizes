#!/bin/bash
# Downloads the latest Artifact Sizes app for this Mac into Downloads.
# Usage: bash download_mac.sh [password]   (asks for the password if it isn't given)

owner="zigobuko"
repo="artifact-sizes"
pass=$1

fail() {
    echo "ERROR: $1" >&2
    exit 1
}

[ -d "$HOME/Downloads" ] || fail "No Downloads folder found."

# Detect architecture (Silicon / Intel)
if [[ "$(uname -m)" == "arm64" ]]; then
    arch_name="mac-silicon"
else
    arch_name="mac-intel"
fi

if [ -z "$pass" ]; then
    read -rsp "Password: " pass </dev/tty   # from the keyboard, also in "curl ... | bash"
    echo
    [ -n "$pass" ] || fail "No password given."
fi

# Temp folder, removed at the end in any case (the DMG is unmounted first)
temp_folder=$(mktemp -d) || fail "Can't create a temp folder."
mount_point="$temp_folder/mount"
mounted=""
cleanup() {
    if [ -n "$mounted" ]; then
        hdiutil detach "$mount_point" >/dev/null 2>&1 || hdiutil detach "$mount_point" -force >/dev/null 2>&1
    fi
    rm -rf "$temp_folder"
}
trap cleanup EXIT

# The "latest release" page forwards to .../releases/tag/v<version>
latest_url=$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$owner/$repo/releases/latest") \
    || fail "Can't reach the releases on GitHub. Check the internet connection."
case "$latest_url" in
    */releases/tag/*) tag=${latest_url##*/} ;;
    *) fail "No release found." ;;
esac

# Download the DMG
filename="artifact-sizes-${tag#v}-$arch_name.dmg"
echo "Downloading $filename..."
curl -fL --progress-bar "https://github.com/$owner/$repo/releases/download/$tag/$filename" -o "$temp_folder/$filename" \
    || fail "Couldn't download $filename."

# Mount the password-protected DMG (no Finder window)
mkdir "$mount_point"
hdiutil_error=$(printf '%s' "$pass" | hdiutil attach "$temp_folder/$filename" -stdinpass -nobrowse -readonly \
    -mountpoint "$mount_point" 2>&1 >/dev/null) \
    || fail "Can't open the DMG. The password is wrong, or this macOS version can't read the DMG.
$hdiutil_error"
mounted=1

app_file=$(find "$mount_point" -maxdepth 1 -type d -name "*.app" | head -n 1)
[ -n "$app_file" ] || fail "No app found in the DMG."

# Copy the app to Downloads
app_name=$(basename "$app_file")
target="$HOME/Downloads/$app_name"
if [ -e "$target" ]; then
    echo "$app_name is already in Downloads."
    exit 0
fi
if ! cp -R "$app_file" "$HOME/Downloads/"; then
    rm -rf "$target"   # only a part of it was copied
    fail "Couldn't copy the app to Downloads."
fi

echo "Done: $app_name is in Downloads."
