# Nokia XG-040G-MD UBI · PonWrt Docker

仅适用于标准 **Nokia XG-040G-MD UBI**。固定 PonWrt 提交 `f6977f2947eb355b106470354feae3d14868fbdd`，使用 `snapshot-20261116` 的七个 feeds 版本。配置以同版 `config.buildinfo` 为基础，改为单机型并集成 Docker、Containerd、LuCI Docker 管理界面（中文）、USB 3.0、Ext4 与 ZRAM。仓库不含光猫配置、认证信息和备份。

## 在 GitHub 编译

将本目录连同隐藏的 `.github` 目录提交到独立仓库默认分支。在 Actions 中选择 **PonWrt MD Docker**，点击 **Run workflow** 手动触发（Linux runner 最长 350 分钟，可能消耗账户额度；不会自动发布 Release 或刷机）。

- `build.sh` 会自动将 `feeds/packages/lang/rust/Makefile` 中的 `--set=llvm.download-ci-llvm=true` 替换为 `false`，避免因 Rust CI 旧版 LLVM 产物过期（404）导致编译中断。
- 成功后从该次运行的 **Artifacts** 下载 `ponwrt-md-docker-*` 压缩包（保留期 7 天），解压后执行：
  ```sh
  shasum -a 256 -c SHA256SUMS
  ```
- 失败时可查看 `build-diagnostics` 与 Actions 日志。`verify.py` 会校验 FIT 镜像中的 SquashFS 软件包清单与机型，但不能替代实机测试。

## 刷写与使用前准备

1. **备份原配置与 PON 参数**：刷前在 LuCI 备份网络配置，并记下旧光猫的 PON 认证参数（SN、LOID/Password、ONU 身份、VLAN ID、宽带账号密码）。
2. **仅使用 `sysupgrade` 升级**：已在 PonWRT UBI 上运行时，在 LuCI「系统 → 备份/升级」上传 `*-nokia_xg-040g-md-ubi-squashfs-sysupgrade.itb` 即可；切勿重刷 `preloader`、`fip`、`bosa` 或 `ri`。
3. **首次启动默认关闭的服务**：`99-zz-md-docker` 初始化脚本会在首次开机时自动禁用 `dockerd` 和 `ttyd` 自启，以避免未挂载外置盘时写满内置闪存，ZRAM 随固件自动生效。

## 挂载外置 U 盘并启用 Docker

首次进入 LuCI「Docker」页面时，如果出现：
> `Failed to connect to docker host at { "family": 1, "path": "/var/run/docker.sock" }`

属于正常现象（`dockerd` 尚未启用）。请按以下步骤通过 SSH 挂载 U 盘后再开启 `dockerd`：

### 1. 合并分区并格式化 U 盘为 Ext4（假设设备为 `/dev/sda`，会清空 U 盘数据）

```sh
# 查看设备名，确认 U 盘是 /dev/sda（切勿操作 mtdblock / ubiblock）
cat /proc/partitions
block info

# 卸载旧分区后重建单个主分区并格式化为 ext4
umount /mnt/sda1 2>/dev/null; umount /dev/sda1 2>/dev/null; umount /dev/sda2 2>/dev/null
parted -s /dev/sda mklabel msdos mkpart primary ext4 1MiB 100%
mkfs.ext4 -L usb_data /dev/sda1
```

### 2. 挂载并配置开机按 UUID 自动挂载

```sh
mkdir -p /mnt/sda1
mount /dev/sda1 /mnt/sda1
df -h /mnt/sda1

block detect > /etc/config/fstab
uci set fstab.@mount[0].enabled='1'
uci set fstab.@mount[0].target='/mnt/sda1'
uci commit fstab
/etc/init.d/fstab enable
/etc/init.d/fstab restart
```

> 仅将 U 盘挂载到 `/mnt/sda1`（未做 `extroot`），拔掉 U 盘不会影响 PonWRT 系统正常启动和上网。

### 3. 将 Docker 数据目录指向 U 盘并启动服务

```sh
mkdir -p /mnt/sda1/docker
uci set dockerd.globals.data_root='/mnt/sda1/docker'
uci commit dockerd

/etc/init.d/dockerd enable
/etc/init.d/dockerd start
```

验证服务状态：

```sh
ls -l /var/run/docker.sock
docker info
```
