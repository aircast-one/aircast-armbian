#!/usr/bin/env bash
set -euo pipefail

if [ $# -lt 2 ]; then
	echo "usage: $0 <image.img> <vX.Y.Z[-beta.N|-rc.N|-stage.N|-dev.N]> [aircastd deb version]" >&2
	exit 1
fi
img=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
version=$2
aircastd=${3:-}

case "$version" in
	*-dev.*)   distribution=development issuer=api.dev.aircast.one ;;
	*-stage.*) distribution=staging issuer=api.dev.aircast.one ;;
	*-rc.*)    distribution=testing issuer=api.dev.aircast.one ;;
	*)         distribution=stable issuer=api.aircast.one ;;
esac

docker run --rm --privileged -v "$(dirname "$img")":/img:ro debian:trixie bash -c '
nodes() { for p in /sys/block/${1#/dev/}/${1#/dev/}p*; do rm -f /dev/${p##*/}; mknod /dev/${p##*/} b $(tr : " " < $p/dev); done; }
labelled() { for p in ${L}p*; do [ "$(blkid -s LABEL -o value $p)" != "$1" ] || echo $p; done; }
L=$(losetup -fPr --show "/img/$1"); nodes $L; mkdir -p /r /b /k
R=$(labelled rootfs); B=$(labelled bootfs); K=$(labelled boot)
[ -n "$R" ] && [ -n "$B" ] || { echo "MISSING: rootfs or bootfs partition"; exit 1; }
mount -o ro $R /r && mount -o ro $B /b || { echo "mount failed"; exit 1; }
[ -z "$K" ] || mount -o ro $K /k || { echo "mount failed"; exit 1; }
bad=""
[ "$(cat /r/etc/hostname)" = aircast ] || bad="$bad hostname"
for p in aircastd cloud-init linux-sysctl-defaults; do
	dpkg-query --admindir=/r/var/lib/dpkg -W $p >/dev/null 2>&1 || bad="$bad pkg:$p"
done
[ -e /b/uInitrd ] || [ -e /k/vmlinuz ] || bad="$bad kernel"
! dpkg-query --admindir=/r/var/lib/dpkg -W "linux-image-*" >/dev/null 2>&1 || grep -qs "^Provides:.*linux-headers-armbian" /r/usr/share/aircast/apt/Packages || bad="$bad headers-package"
ls -d /r/usr/src/linux-headers-* >/dev/null 2>&1 && ! dpkg-query --admindir=/r/var/lib/dpkg -W "*-dkms" >/dev/null 2>&1 && bad="$bad headers-installed"
cat /b/armbianEnv.txt /b/extlinux/extlinux.conf 2>/dev/null | grep -q "cfg80211.ieee80211_regdom=" || bad="$bad regdom"
grep -q "\"distribution\": \"$2\"" /r/etc/aircast-release.json || bad="$bad distribution"
[ -z "$4" ] || grep -q "\"aircastd_version\": \"$4\"" /r/etc/aircast-release.json || bad="$bad aircastd"
grep -q "$3" /r/etc/aircast/oauth.json || bad="$bad issuer"
[ -L /r/etc/systemd/system/local-fs.target.wants/boot-firmware.mount ] || bad="$bad boot-firmware"
grep -qx "OPENSSHD_REGENERATE_HOST_KEYS=false" /r/etc/default/armbian-firstrun || bad="$bad firstrun-host-keys"
! ls /r/etc/ssh/ssh_host_* >/dev/null 2>&1 || bad="$bad baked-host-keys"
[ -z "$K" ] || umount /k; umount /r /b; losetup -d $L
[ -z "$bad" ] || { echo "MISSING:$bad"; exit 1; }
echo "image ok"' _ "$(basename "$img")" "$distribution" "$issuer" "$aircastd"
