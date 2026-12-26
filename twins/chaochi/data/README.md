# 《潮尺》取证资料

潮位资料由香港特别行政区政府香港天文台经 [DATA.GOV.HK](https://data.gov.hk/en-data/dataset/hk-hko-rss-latest-tidal-info/resource/6cd6b151-ccb2-4de3-8b1b-1c1ba2053b6b) 发布。站位来自香港特别行政区政府及 [CSDI Portal 的 TIDE 图层](https://portal.csdi.gov.hk/server/rest/services/common/hko_rcd_1634874483073_96594/FeatureServer/0)。资料及其副本的知识产权归香港特别行政区政府及有关机构所有。使用和分发时请保留来源和归属，并查阅 [DATA.GOV.HK 使用条款](https://data.gov.hk/en/terms-and-conditions)和 [CSDI 使用条款](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC)。

2026 年 12 月 25 日约 22:35（香港时间）下载。各次接收时间精确到毫秒，见 [archive.json](archive.json) 和 [sources.json](sources.json)。接收时间、档案版本和行内观测时间是三件事。

- [archive.json](archive.json) 列出 2025 年 9 月 24 日 10:34 至 10:55 的全部七版原始 CSV、下载地址、版本、接收时间和 SHA-256。文件保留源站 UTF-8 BOM、LF 和末行，Git 禁止转换原件换行。命名取自档案时分。
- [csdi.json](csdi.json) 是空间查询原始响应。[stations.json](stations.json) 以简体源站名 `sourceName` 匹配，取 WGS84 东经、北纬至小数点后六位。显示名、索引和行号均不充当站点身份。短 ID 仅供项目内部绑定，未沿用发布方站号。
- [sources.json](sources.json) 记录两组数据的来源、单位、基准、时间和使用条款。按[香港天文台文件说明](https://data.weather.gov.hk/weatherAPI/hko_data/tide/File_layout_for_latest_tides_en.pdf)，潮位为海图基准面以上米数，观测使用香港时间（UTC+8）。兼容缺测标记 `---` 和 `----`，不推断缺测原因。发布值差异不代表仪器精度。

在仓库根目录运行 `node tests/check-chaochi-observations.cjs` 可离线核实份数、原始行、站位和比较规则。联网运行 `python twins/chaochi/data/verify.py` 会重新查询版本清单，逐字节比对七份 CSV，按站名核对原始坐标，不改动存档。若发布方修订资料，请人工复核差异并保留旧版。

本案例用于资料核对和教学，不提供航行、工程或防灾决策依据。
