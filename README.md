# 守·望

一个以永昌堡为舞台的掌机战棋原型。第一关「城门外」是一场三回合守城战。敌人的下一次攻击会提前标在 8×8 棋盘上。你负责部署藤牌手、指挥弓手，守住城门。

![城门外的初始布阵画面](docs/gate-battle.png)

## 开始游戏

- **安卓 / KTR2 独立试玩版**　从 [GitHub Releases](https://github.com/RinKokawa/shou-wang/releases/tag/v0.1.0-android-preview.2) 下载 APK，安装后点石门灯笼图标「守·望」即可玩，不需要 LÖVE 播放器。
- **LÖVE 11.5**　在仓库根目录运行 `love .`，从手绘标题页进入首关。Windows 也可以把项目文件夹拖到 `love.exe` 上。
- **浏览器试玩**　下载或克隆仓库后，直接用浏览器打开 [web/index.html](web/index.html)，从布阵开始。页面从本地读取游戏素材，无需构建。
- **水门移动原型**　运行 `love . --watergate` 进入原有像素标题页和水门关卡。操作与参考图见[水门原型说明](docs/watergate.md)。

从 preview.2 起，LÖVE 标题页支持 **开始游戏 / 继续游戏 / 设置 / 退出游戏**。上下选项、A 确认、B 返回，也可直接触摸。战局自动保存；重新启动后可恢复回合、光标和未完成的行动。胜负结算后清除续档，开始新局覆盖未结束战局前会再次确认。设置可开关战斗提示及左摇杆移动，退出后保留，十字键始终可用。Windows 可运行 `tests/verify.ps1 -Menu` 做跨进程续档与菜单回归。

首次试玩可以在默认位置连续按三次确认，依次部署藤牌手、原地站定、盾击。第一名来敌的攻击预告随即消失，弓手还有一次行动机会。城门有三点耐久，撑过三个回合或提前击退全部来敌即可获胜。

| 操作 | 手柄 | 键盘 |
| --- | --- | --- |
| 选格 | 十字键 / 左摇杆 | 方向键 / WASD |
| 部署、移动、攻击 | A | Enter / 空格 |
| 返回上一步 | B | Esc / Backspace |
| 切换可选目标 | 右肩键 | Tab |
| 结束回合 | Y | E / Y |
| 暂停、重开、返回标题（LÖVE） | Start | P |

鼠标和触屏可以点选格子、单位和界面按钮。LÖVE 桌面版支持 F1、F2 切换 4:3 和 3:2 测试窗口。

## 地形素材

LÖVE 和浏览器共用 [assets/battle/art/](assets/battle/art/)。地块顶面都是宽高比 2:1 的透明菱形，绘制时按格心对齐。地图外侧的厚度由渲染器绘制。

| 地面 | 运行时 PNG | 用途 |
| --- | --- | --- |
| 城门青石路 | `paving.png`、`paving-worn.png` | 普通石路与带裂纹的变体固定朝向混铺 |
| 城外夯土地 | `ground.png`、`ground-tracks.png`、`ground-grass.png` | 素土铺底，青石路旁留踩踏压痕，空地外沿零星布置疏草 |
| 护城河 | `water.png`、`water-shallow.png` | 主河道铺深水，靠岸两格浅水向河心渐深；全部水格不可通行 |

青石路、夯土地和护城河的透明原图保存在 [artwork/terrain/](artwork/terrain/)，保留了侧壁。运行时使用 128×64 的菱形顶面。素土取自疏草原图中央的裸土区域。河面向内取样以去掉原图边棱，浅水沿朝向主河道的一侧混入深水色。城门、墙、民居、树和角色各有独立 PNG。选框、部署范围和四向威胁箭头在 [assets/battle/markers/](assets/battle/markers/)。

## 项目图标

「青灰石门与琥珀灯笼」的透明原稿保存在 [artwork/icon.png](artwork/icon.png)。LÖVE 桌面窗口与浏览器标签页共用 [assets/icon.png](assets/icon.png)（256×256）。独立 APK 使用这张原稿生成多密度及自适应桌面图标。通过通用 LÖVE 播放器打开 `.love` 时，安卓桌面仍显示播放器图标。

## 打包与验证

独立 APK 的工具、构建及签名步骤见 [Android 打包说明](docs/android.md)。

在仓库根目录用 PowerShell 打包 LÖVE 的 Lua 文件和运行时素材，`main.lua` 位于压缩包第一层。

```powershell
Compress-Archive -Path .\*.lua, .\assets -DestinationPath .\watchpost.zip -Force
Move-Item -Force .\watchpost.zip .\watchpost.love
```

用 LÖVE 11.5 打开 `watchpost.love`。首关规则可在仓库根目录用 `lua tests/gate_rules.lua` 验证。水门原型保留了原有的 Windows + LÖVE 画面对照测试，见 [tests/verify.ps1](tests/verify.ps1)。
