# Disable HyperIsland

[![GitHub](https://img.shields.io/badge/GitHub-项目地址-blue?logo=github)](https://github.com/myh456/Disable-HyperIsland)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

一个用于关闭小米超级岛（HyperIsland）的 Magisk 模块。

> 🚫 本模块通过修改系统属性来禁用小米系统上的「超级岛」功能。

---

## ✨ 功能

- 关闭小米系统中的超级岛（HyperIsland）功能
- 模块轻量，仅通过 `system.prop` 注入属性，无需常驻进程

## 📌 原理

模块通过 `system.prop` 设置以下系统属性，从而关闭超级岛：

```properties
persist.sys.feature.island=false
feature.island.debug=false
```

## 🔧 安装

1. 确保设备已获取 Root 权限并安装了 **Magisk / KernelSU / APatch** 等模块管理器
1. 在模块管理器中安装本模块的 zip 包
1. 重启设备

## ❌ 卸载

1. 在模块管理器中移除本模块
1. 重启设备即可恢复系统默认行为

## 📱 兼容性

- 本模块已在Apatch上测试，运行正常，理论上同样支持Magisk / KernelSU
- 本人使用第三方定制版HyperOS 4，所以官方与非官方HyperOS 3 / 4应该同样支持
- 若出现兼容性问题，建议找AI解决，~~😔本人暂时没有资金在其他设备上测试~~

## 💡 灵感来源

本模块的灵感来源于 HyperCeiler 项目中的相关讨论：

- Issue: <https://github.com/ReChronoRain/HyperCeiler/issues/1426>

## 🙏 特别感谢

- 感谢 [@Aquarius223](https://github.com/Aquarius223) 在 Issue 中提出了超级岛的运行原理，本模块的实现直接受益于此。
- 感谢 [HyperCeiler](https://github.com/ReChronoRain/HyperCeiler) 项目及其社区的探索与讨论。

## 📄 许可证

本项目基于 [MIT License](LICENSE) 开源。