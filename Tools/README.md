# 工程离线工具目录（Tools）

本目录存放项目中用于离线资产拆分、格式转换与自动化烘焙的辅助工具脚本（不参与游戏运行时加载）。

## 目录清单

| 路径 | 职责说明 | 运行环境 |
| :--- | :--- | :--- |
| [Avatar/build_avatar_assets.py](./Avatar/build_avatar_assets.py) | KayKit 角色包（`.glb`/`.gltf`）公用骨架提取、61 个身体/装备部件拆分、单骨骼刚体烘焙、PBR 材质与 49 张 UI 图标生成脚本 | Python 3.9+（`numpy`、`Pillow`） |
| [Avatar/AvatarBaker.lua](./Avatar/AvatarBaker.lua) | Leadwerks 5 批量资产烘焙实体组件：将 PNG 贴图转为 `DXT5`/无损 `.dds`，并将中转 `.glb` 导出为引擎原生 `.mdl` | Leadwerks 5（`test3.exe`） |
| [Avatar/run_leadwerks_bake.ps1](./Avatar/run_leadwerks_bake.ps1) | 一键串联 Python 拆分与 Leadwerks 无头批量烘焙的 PowerShell 调度脚本 | Windows PowerShell 5.1 |

## 快速执行示例

在项目根目录执行（仅当需要从源 `.glb` 重新拆分/烘焙角色资产时使用）：

```powershell
# 完整执行：Python 拆分 GLB/贴图/图标 + Leadwerks 自动烘焙为 .mdl/.dds
powershell -ExecutionPolicy Bypass -File Tools/Avatar/run_leadwerks_bake.ps1 -PackDir "<KayKit资源包根目录>"

# 仅执行 Python 拆分至 Models/Avatar/_staging，暂不触发引擎烘焙
python Tools/Avatar/build_avatar_assets.py --pack-dir "<KayKit资源包根目录>"
```

详细技术架构与模型制作/拆分标准请参阅 [../Docs/README.md](../Docs/README.md)。
