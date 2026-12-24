#!/usr/bin/env bash
set -euo pipefail
base=c2dec6dfb81255ba739eec13f186573318316fb8
root=$PWD
git init -q src
cd src
git remote add origin https://github.com/pbs05/ponwrt.git
git fetch --depth=1 origin "$base"
git checkout -q --detach FETCH_HEAD
test "$(git rev-parse HEAD)" = "$base"
cp ../feeds.conf .
./scripts/feeds update -a 2>&1 | tee ../feeds.log
while read -r kind feed url; do
    test "$(git -C "feeds/$feed" rev-parse HEAD)" = "${url##*^}"
done < feeds.conf
./scripts/feeds install -a 2>&1 | tee -a ../feeds.log
sed -i 's/--set=llvm\.download-ci-llvm=true/--set=llvm.download-ci-llvm=false/g' feeds/packages/lang/rust/Makefile || true
cp ../md.config .config
make defconfig
grep -Fx 'CONFIG_TARGET_airoha_an7581_DEVICE_nokia_xg-040g-md-ubi=y' .config
while read -r pkg; do
    grep -Fqx "CONFIG_PACKAGE_$pkg=y" .config || { echo "Missing package: $pkg"; exit 1; }
done < ../required.txt
mkdir -p files/etc/uci-defaults files/usr/bin files/usr/lib/adb files/etc/hotplug.d/usb
# Bundle native aarch64 musl adb + isolated libs (no conflict with OpenWrt /usr/lib)
docker run --rm --platform linux/arm64 -v "$PWD/files:/out" alpine:latest sh -c '
    apk add --no-cache android-tools &&
    cp /usr/bin/adb /out/usr/lib/adb/adb.bin &&
    chmod 755 /out/usr/lib/adb/adb.bin &&
    ldd /usr/bin/adb | grep -o "/[^ ]*\.so[^ ]*" | while read -r lib; do
        case "$lib" in
            /lib/ld-musl-*) ;;
            *) cp -L "$lib" /out/usr/lib/adb/ ;;
        esac
    done
'
test -s files/usr/lib/adb/adb.bin
cat >files/usr/bin/adb <<'ADBWRAP'
#!/bin/sh
export LD_LIBRARY_PATH=/usr/lib/adb
exec /usr/lib/adb/adb.bin "$@"
ADBWRAP
chmod 755 files/usr/bin/adb

cat >files/etc/hotplug.d/usb/99-adb-replug <<'ADBPLUG'
#!/bin/sh
[ "$ACTION" = "add" ] || exit 0
[ -f /tmp/adb-replug.lock ] && exit 0
[ -x /usr/bin/adb ] || exit 0
touch /tmp/adb-replug.lock
(
    sleep 3
    logger -t adb-replug "USB added ($DEVTYPE), restarting adb server"
    /usr/bin/adb kill-server >/dev/null 2>&1
    /usr/bin/adb start-server >/dev/null 2>&1
    rm -f /tmp/adb-replug.lock
) &
ADBPLUG
chmod 755 files/etc/hotplug.d/usb/99-adb-replug
cat >files/etc/uci-defaults/99-zz-md-docker <<'INIT'
#!/bin/sh
# Do not start containers or the web terminal on first boot.
for service in dockerd ttyd; do
    /etc/init.d/"$service" disable || exit 1
done
exit 0
INIT
chmod 755 files/etc/uci-defaults/99-zz-md-docker
make -j8 download 2>&1 | tee ../download.log
make -j"$(nproc)" 2>&1 | tee ../build.log || make -j1 V=s 2>&1 | tee ../retry.log
cd bin/targets/airoha/an7581
image=( *-nokia_xg-040g-md-ubi-squashfs-sysupgrade.itb )
test "${#image[@]}" = 1 && test -s "$image" || exit 1
manifest="${image%-sysupgrade.itb}.manifest"
if ! test -f "$manifest"; then
    set -- *.manifest
    test "$#" = 1
    manifest=$1
fi
"$root/src/staging_dir/host/bin/fwtool" -i "$root/metadata.json" "$image"
python3 "$root/verify.py" "$image" "$root/metadata.json" "$root/required.txt"
mkdir "$root/firmware"
cp "$image" "$manifest" "$root/metadata.json" "$root/firmware/"
cp "$root/src/.config" "$root/firmware/build.config"
cp "$root/feeds.conf" "$root/firmware/"
cd "$root/firmware"
sha256sum *.itb > SHA256SUMS
cat SHA256SUMS
