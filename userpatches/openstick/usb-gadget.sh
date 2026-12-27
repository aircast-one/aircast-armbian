#!/bin/sh -e
modprobe libcomposite
gadget=/sys/kernel/config/usb_gadget/aircast
mkdir -p "$gadget/strings/0x409" "$gadget/configs/c.1/strings/0x409" "$gadget/functions/ncm.usb0" "$gadget/functions/acm.GS0"
echo 0x1d6b > "$gadget/idVendor"
echo 0x0104 > "$gadget/idProduct"
echo Aircast > "$gadget/strings/0x409/manufacturer"
echo "Aircast OpenStick" > "$gadget/strings/0x409/product"
cat /etc/machine-id > "$gadget/strings/0x409/serialnumber"
echo "NCM and serial" > "$gadget/configs/c.1/strings/0x409/configuration"
ln -sf "$gadget/functions/ncm.usb0" "$gadget/functions/acm.GS0" "$gadget/configs/c.1/"
ls /sys/class/udc > "$gadget/UDC"
