# 《潮尺》本机联网模式

在解压的《潮尺》目录中运行 `python server.py`。需要 Python 3.9 或更高版本，无需安装第三方包。浏览器会打开 [本机页面](http://127.0.0.1:8765/)。端口占用时用 `python server.py --port 0` 自动分配，地址以终端输出为准。可加 `--no-open` 手动打开。按 Ctrl+C 停止服务。直接双击 `index.html` 或用普通静态服务器浏览时只读内嵌档案。

请将 `server.py`、`index.html` 和 `data/stations.json` 作为同一版本保留。服务只绑定 `127.0.0.1`，不提供目录或任意网址代理功能。此入口面向个人电脑，不用于公网部署、航行、工程或防灾判断。

## 来源与时效

- 潮位来自香港特别行政区政府香港天文台经 [DATA.GOV.HK](https://data.gov.hk/en-data/dataset/hk-hko-rss-latest-tidal-info/resource/6cd6b151-ccb2-4de3-8b1b-1c1ba2053b6b) 发布的[简体中文 CSV](https://data.weather.gov.hk/weatherAPI/hko_data/tide/ALL_sc.csv)。相关知识产权归政府及有关机构所有。测量时间用香港时间，单位为海图基准面以上米数，见[文件说明](https://data.weather.gov.hk/weatherAPI/hko_data/tide/File_layout_for_latest_tides_en.pdf)。
- 页面首次请求时下载一次。同一服务实例的各个窗口共享结果。成功后五分钟内直接读缓存，失败后按三十秒间隔重试。所有页面关闭后不主动向外请求。浏览器后台节流或电脑休眠会延后检查，切回页面时会重新查询。
- 服务保留最近 72 个原文变化的有效快照。同一份原文反复收到时，最近成功时间会前进，测量时间和该版首次接收时间保持不变。停止服务会清空进程缓存。轮询可能漏掉两次采集之间的版本，历史七版使用独立的真实档案。
- 连接失败时先看最近成功时间，再逐站检查测量时间。测站记录缺少数值时保留缺测标记。缺站、陌生站名、重复行、表头或单位变化等会拒收整批并保留上次成功结果。若提示观测时刻晚于接收时间，请核对系统时钟和原文。

## 接入与复核

服务在返回 HTML 时只替换一次 `<!--CHAOCHI_SERVICE-->` 标记，不修改磁盘上的文件。同源 `GET /api/tides` 返回 `snapshots`、`lastSuccess`、`error` 和 `retryAfter`。上游失败时本机接口仍返回 HTTP 200，页面必须检查 `error`。每个快照保留来源地址、香港时间接收戳和完整 UTF-8 原文，`version` 为 `null`，因为滚动接口不提供档案版本号。

页面使用 `ChaochiSync.start(stations, onChange)` 接入。`onChange` 在异步初始化、请求开始和结束、连接状态变化时收到 `enabled`、`loading`、`snapshots`、`lastSuccess`、`error` 和 `nextCheck`。快照已由 `ChaochiData.parse` 校验。返回对象的 `refresh()` 复核服务缓存，`stop()` 停止请求与定时器。界面独立维护历史选择并按测量时间处理过期。

以下离线测试在仓库根目录运行。

```powershell
python -m unittest discover -s tests -p test_chaochi_server.py
node --test tests/check-chaochi-sync.cjs
```

实机复核时同时打开两个服务页面，记录相同的初次接收时间。保持一个页面在最新观测，另一个停在历史档案。等待下一次实际测量时刻变化，无需刷新页面。逐站对照原文中的站名、时刻和数值，确认最新页更新且历史页不跳转。断连接后保留旧值和明确提示，恢复后再核实一次。
