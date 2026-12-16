#!/usr/bin/env bash
set -euo pipefail
base=f6977f2947eb355b106470354feae3d14868fbdd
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
sed -i 's/--set=llvm\.download-ci-llvm=true/--set=llvm.download-ci-llvm=false/g' feeds/packages/lang/rust/Makefile
grep -Fq -- '--set=llvm.download-ci-llvm=false' feeds/packages/lang/rust/Makefile
cp ../md.config .config
make defconfig
grep -Fx 'CONFIG_TARGET_airoha_an7581_DEVICE_nokia_xg-040g-md-ubi=y' .config
while read -r pkg; do
    grep -Fqx "CONFIG_PACKAGE_$pkg=y" .config || { echo "Missing package: $pkg"; exit 1; }
done < ../required.txt
mkdir -p files/etc/uci-defaults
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
