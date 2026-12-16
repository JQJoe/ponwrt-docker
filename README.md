# Nokia XG-040G-MD UBI · PonWrt Docker

仅适用于标准 MD UBI。固定 PonWrt 提交 f6977f2947eb355b106470354feae3d14868fbdd，使用 snapshot-20261116 的七个 feeds 版本。配置以同版 config.buildinfo 为基础，改为单机型。仓库不含光猫配置、认证信息和备份。

## 在 GitHub 编译

将本目录连同隐藏的 .github 目录提交到独立仓库默认分支。在 Actions 中选择 PonWrt MD Docker，点击 Run workflow。只能手动触发，Linux runner 最长 350 分钟，可能消耗账户额度。不会发布 Release 或刷机。

成功后从该次运行的 Artifacts 下载 ponwrt-md-docker 开头的压缩包，保留期 7 天。解压后在该目录执行 `shasum -a 256 -c SHA256SUMS`。失败时查看 build-diagnostics 和 Actions 日志。校验程序读取实际 FIT 内的 SquashFS 软件包清单，检查机型和 required.txt 所列软件，不能替代实机测试。

## 使用前

先备份网络和 PON 配置，保留可用的旧版固件和恢复资料。只在 LuCI 验证机型、校验和和空间均正常后考虑升级。遇到不兼容提示请停止。首次启动脚本会禁用 dockerd 和 ttyd 开机服务。使用前应核实服务状态，按 UUID 挂载 Ext4 数据盘，确认 Docker 和 containerd 数据目录都位于外置盘，并配置挂载失败时禁止启动。没有预设格式化、自动挂载或暴露 Docker API 的操作。ZRAM 随固件安装。
