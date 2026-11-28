# S.M.A.R.T Bracelet - Sandstorm SWEP & Firemode Compatibility Patch

![Preview](preview.jpg)

A lightweight, non-destructive compatibility and enhancement patch for **S.M.A.R.T: An Intelligent Bracelet**, built primarily for **Sandstorm SWEP Base** while also adding universal firemode detection for major Garry's Mod weapon bases.

一个轻量、无侵入式的 **S.M.A.R.T 智能战术手环** 兼容与功能扩展补丁，专为适配 **Sandstorm SWEP Base（叛乱：沙漠风暴武器底座）** 打造，同时为常见主流武器底座增加了全息快慢机（开火模式）显示支持。

---

## Features / 主要功能

- **3D2D Holographic Firemode Display / 全息开火模式显示**
  - Seamlessly extends the bracelet's 3D2D wrist ammo spine using Sandstorm's native firemode icons + *Bender* font labels (`AUTO`, `3-BURST`, `2-BURST`, `SEMI`, `BOLT`, `PUMP`, dual-tube `T1 / T2`), plus holographic pill badges for `SAFE` and underbarrel launchers (`GL - M203 / GP-25 / Masterkey`).
  - 在手环原版 3D2D 弹药面板下方无缝延伸标尺并显示当前开火模式，支持全自动、点射、半自动、栓动、泵动、双弹仓切换提示，以及保险（`SAFE`）和下挂武器（`GL - M203 / GP-25`）全息胶囊徽章。
- **Sandstorm Magazine & Reserve Ammo Fix / 独立弹匣与备弹兼容修复**
  - Reads `GetSpareRounds` and `GetMagSize` from Sandstorm SWEP's magazine pool, fixing permanent `0` reserve / flashing `EMPTY` alerts and `+1` chambered round detection with extended or drum magazines. Optional `MAGS` counter tag included.
  - 适配 Sandstorm 独立弹匣系统，修复原版手环备弹恒为 `0`、常驻闪烁红色 `EMPTY` 以及扩容弹匣/弹鼓下 `+1` 膛内弹误判问题；可选开启剩余弹匣数（`MAGS`）标签。
- **Underbarrel Grenade Launcher (UBGL) Support / 下挂榴弹模式兼容**
  - Shows total underbarrel grenades in the secondary ammo slot during rifle mode, and switches primary clip/reserve display to grenade status when entering UBGL mode.
- **Universal Weapon Base Support / 多武器底座通用快慢机识别**
  - Supports **ARC9, ArcCW, TacRP, TFA Base, Modern Warfare Base (MWB), CW 2.0, FAS:2**, and standard HL2 SWEPs (with procedural icon fallback when Sandstorm SWEP Base is not mounted).
- **Stability Fixes / 稳定性修复**
  - Prevents client Lua errors in the original bracelet addon when tossing disposable launchers (`NULL` active weapon) or running without `VManip`.

## Installation / 安装方式

Copy the `S.M.A.R.T Sandstorm Compatibility Patch` folder into your `GarrysMod/garrysmod/addons/` directory, or subscribe via the Steam Workshop.

将 `S.M.A.R.T Sandstorm Compatibility Patch` 文件夹放入 `GarrysMod/garrysmod/addons/` 目录即可。

## Customization / 自定义设置

In-game Spawnmenu (`Q`) -> **Utilities** -> **S.M.A.R.T Bracelet** -> **Compatibility Patch**
