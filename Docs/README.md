# 项目技术文档索引（Docs）

本目录沉淀 `test3`（Leadwerks Engine 5 Lua 项目）在角色换装系统、资产生产管线及美术建模规范上的设计文档，供后续扩展新职业套装、新角色体型或复刻同类系统参考。

## 文档列表

| 文档 | 核心内容 | 适用对象 |
| :--- | :--- | :--- |
| [角色换装系统技术概要与资产指南.md](./角色换装系统技术概要与资产指南.md) | 原型模型下载地址与许可、离线拆分/烘焙工具说明、运行时换装架构（`SetSkeleton` / 对象池 / 素体回退 / UI 联动）及工程资产汇总 | 客户端程序、技术美术（TA） |
| [模块化换装模型制作与拆分规范.md](./模块化换装模型制作与拆分规范.md) | 坐标系与比例、41 关节公用骨架命名标准、7 槽位拆件粒度与防穿模规则、刚体挂件逆绑定矩阵烘焙要求、材质贴图基线与验收清单 | 3D 角色美术、技术美术（TA） |

## 配套离线工具（Tools）

| 工具路径 | 作用 |
| :--- | :--- |
| [../Tools/Avatar/build_avatar_assets.py](../Tools/Avatar/build_avatar_assets.py) | KayKit `.glb`/`.gltf` 模型拆分、主骨架与刚体挂件提取、调色板改色与 UI 图标生成脚本 |
| [../Tools/Avatar/AvatarBaker.lua](../Tools/Avatar/AvatarBaker.lua) | Leadwerks 5 无头资产烘焙组件脚本（`.png` → `.dds`，`.glb` → `.mdl`） |
| [../Tools/Avatar/run_leadwerks_bake.ps1](../Tools/Avatar/run_leadwerks_bake.ps1) | 一键调度 Python 拆分与 Leadwerks 5 自动烘焙的 PowerShell 脚本 |

> 团队工程级编码规范、渲染配置与底层约束索引见 [../.agent/规范/规范文档列表.md](../.agent/规范/规范文档列表.md)。
