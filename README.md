# WorkTime

<p align="center"><img src="Assets/logo.png" width="160" alt="WorkTime logo"></p>

[![MIT License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

原生 macOS Touch Bar 工作倒计时工具，支持 macOS 12 及以上。

## 下载

从 [GitHub Releases](https://github.com/MGHTprog/WorkTime/releases) 下载应用，解压后将 `WorkTime.app` 拖入“应用程序”。当前发布包为 Intel（x86_64）版本；Apple Silicon Mac 可通过 Rosetta 运行，也可从源码原生构建。没有 Touch Bar 的 Mac 可使用窗口和菜单栏。

## 运行

```sh
zsh scripts/build-app.sh
open dist/WorkTime.app
```

也可以将 `dist/WorkTime.app` 拖入“应用程序”。构建需要 Apple Command Line Tools，应用无第三方依赖。构建产物使用本机临时签名，未做 Apple 公证。

## 使用

- 默认上班 09:00、午休 12:00–13:00、下班 18:00，可在窗口中修改，合法设置自动保存。
- 上午剩余时间计算到午休开始，下午剩余时间计算到下班；午休不计入工作时间。
- 上班前显示两个工作时段的完整时长，上午结束后上午归零，下午开始前下午保持完整时长，下班后全部归零。每天按本地时间重新计算。
- 勾选周一到周日中的工作日，默认周一至周五；非工作日隐藏 Touch Bar 倒计时，菜单栏保留一个入口，方便修改设置。可以取消全部工作日。
- 可选启用 macOS 日历假期／调休：授权后选择专用日历，自动读取全天事件（含跨日事件）。标题包含“补班”“调休上班”“工作日”“上班日”或括号中的“班／上班”表示工作日，可让周末正常计时；“不补班”“不上班”“非工作日”以及明确包含“放假／休息／假期／休假／调休”的事件作为休息日，也识别元旦、春节、清明节、劳动节、端午节、中秋节、国庆节的常见标题。节气、纪念日和其他未识别全天事件不改变星期规则。普通非全天会议不影响计时。日历读取使用 EventKit，仅在本机处理，不修改或上传事件。
- 日历 App 的内置地区节日不保证出现在 EventKit 日历列表中；节日也不一定代表法定放假。请在 macOS 日历中添加或订阅适合自己的假期日历。没有权限、未选日历或日历被删除时，按勾选的星期规则继续运行。
- 规则优先级：当天手动覆盖 > 日历中的补班 > 日历休息事件 > 星期规则。补班事件可覆盖同日的跨日假期；日历没有当天事件时按星期规则。设置界面显示当天日历的识别结果。
- “今天：补班／休息”可覆盖自动规则，次日自动恢复。需在所选日历中有明确的补班记录；不会只凭节日名称推算调休日期。
- 午休开始与结束设为相同时间可取消午休。仅支持同一天的班次。
- 不合法的时段会显示提示，倒计时继续使用上一次有效设置。
- 关闭窗口后菜单栏继续运行；点击菜单栏可重新打开窗口或退出。
- 作为菜单栏工具运行，不显示 Dock 图标，也不出现在 Command-Tab 应用切换列表中。
- Touch Bar 使用宽 156 点的两行紧凑布局显示上午、下午剩余时间及进度，每秒更新。
- Touch Bar 和窗口中的蓝色／青色进度条分别显示上午／下午已完成的工作比例：开始前为 0%，结束后为 100%，午休期间下午进度保持 0%。

Touch Bar 通过与 quota 相同的私有系统级 AppKit 接口常驻显示，可跨应用保留。系统面板、锁屏等界面仍可能接管 Touch Bar；未来 macOS 若移除该接口，窗口和菜单栏功能仍可使用。没有 Touch Bar 的 Mac 仍可使用窗口和菜单栏倒计时。

## 与 quota 共存

支持集成版 quota：quota 收到 WorkTime 的本机通知时，在额度右侧加入窄版工作倒计时，并保持整条 Touch Bar 显示。WorkTime 收到 quota 的确认后让出系统级展示权，避免互相覆盖。quota 退出后约 4 秒，WorkTime 恢复独立显示；WorkTime 退出后 quota 恢复原有显示策略。通知仅包含工作倒计时和进度，不传输 quota 账户或额度。

需要运行重新构建后的 quota 应用才能合并显示。集成脚本 `scripts/integrate-quota.py` 用于首次修改 quota 源码，已有集成时不会重复修改。

```sh
python3 scripts/integrate-quota.py /path/to/quota
```

脚本会修改所指定 quota 源码目录中的 Touch Bar 控制器并加入紧凑布局文件。请在可回滚的源码副本中执行，然后按 quota 的构建说明重新打包。未集成的 quota 与 WorkTime 都使用系统级展示时，可能互相覆盖。

## 验证

```sh
zsh scripts/test.sh
```

## License

源码和项目 logo 使用 [MIT License](LICENSE)。
