#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Run the script as root: sudo bash $0"
  exit 1
fi

echo "Welcome to the Debian installation script!"
sleep 1
echo "Beginning installation process..."
sleep 1
apt install debootstrap arch-install-scripts dosfstools btrfs-progs gdisk nvme-cli parted -y
sgdisk --zap-all /dev/nvme0n1
nvme format /dev/nvme0n1 --ses=1 --force
partprobe || true
udevadm settle
sgdisk -o /dev/nvme0n1
sgdisk -n 1:0:+1.5G -t 1:ef00 /dev/nvme0n1
sgdisk -n 2:0:-8G -t 2:8300 /dev/nvme0n1
sgdisk -n 3:0:0 -t 3:8200 /dev/nvme0n1
udevadm settle
mkfs.fat -F32 /dev/nvme0n1p1
mkfs.btrfs -f /dev/nvme0n1p2
mkswap /dev/nvme0n1p3
mount /dev/nvme0n1p2 /mnt
btrfs subvolume create /mnt/@
btrfs subvolume create /mnt/@home
btrfs subvolume create /mnt/@snapshots
umount /mnt
mount -o subvol=@ /dev/nvme0n1p2 /mnt
mkdir -p /mnt/home /mnt/.snapshots /mnt/boot/efi
mount -o subvol=@home /dev/nvme0n1p2 /mnt/home
mount -o subvol=@snapshots /dev/nvme0n1p2 /mnt/.snapshots
mount /dev/nvme0n1p1 /mnt/boot/efi
swapon /dev/nvme0n1p3
debootstrap --arch=amd64 stable /mnt https://deb.debian.org/debian
genfstab -U /mnt | tee /mnt/etc/fstab
arch-chroot /mnt /bin/bash <<'EOF'
set -e
export TERM=xterm-256color
apt install btrfs-progs linux-image-amd64 linux-headers-amd64 -y
ln -sf /usr/share/zoneinfo/Asia/Kolkata /etc/localtime
apt install locales -y
sed -i 's/^# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
update-locale LANG=en_US.UTF-8
echo 'XKBLAYOUT="us"' > /etc/default/keyboard
echo "computer-btw" > /etc/hostname
echo "127.0.1.1       computer-btw.localdomain        computer-btw" >> /etc/hosts
apt install sudo -y
echo "root:123" | chpasswd
useradd -m -s /bin/bash dipangshu
echo "dipangshu:123" | chpasswd
usermod -a -G sudo,audio,video dipangshu
apt install grub-efi-amd64 efibootmgr -y
grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB --recheck
update-grub
apt install network-manager -y
systemctl enable NetworkManager
[ -f /etc/network/interfaces ] && mv /etc/network/interfaces /etc/network/interfaces.bak || true
systemctl disable systemd-networkd 2>/dev/null || true
apt install fastfetch vim -y
clear || true
fastfetch || true
sleep 0.5
echo -e '\033[1;32mInstallation complete!\033[0m'
sleep 1
echo -e '\033[1;37mPreparing for reboot...\033[0m'
sleep 7
EOF
umount -R /mnt
swapoff /dev/nvme0n1p3
sync
reboot
