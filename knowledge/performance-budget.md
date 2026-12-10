# 中低階電腦效能基準

## 驗收目標

- 目標硬體：Intel Iris Xe／AMD Vega 8 內顯、GTX 1050 級入門獨顯，8 GB RAM。
- 1080p、60 FPS；P99 幀時間低於 16.67 ms。CPU、GPU、記憶體與 GC 分別量測，不能只看平均 FPS。
- Godot 4 Compatibility 與 Unity 6.3 URP Low 使用相同球場、22 名球員、鏡頭、解析度和畫面內容作對照。

## Godot 4 Compatibility 建議設定

專案目前已使用 `gl_compatibility`；實機驗證版維持此 renderer。

| 設定 | 建議值 |
|---|---|
| Renderer | Compatibility / OpenGL 3.3 |
| 3D MSAA | Disabled（0x） |
| 3D render scale | 100% 預設，可由 70% 調至 100% |
| SDFGI、SSAO、Volumetric Fog | 關閉 |
| 即時陰影 | 預設關閉；可選單層 1024 px、距離 50 m |
| 物理更新 | 60 ticks/s |
| FPS 上限 | 60 |
| HUD | 使用原生 1080p viewport；渲染縮放只作用於 3D |
| 抗鋸齒 | MSAA 關閉；FXAA 僅在 Compatibility 實際支援的實作上作為選配，不假設 Compatibility 可用 Forward+/Mobile 的 Screen-Space AA |

若 Godot 的 Project Settings 名稱在 4.x 小版本間調整，請在 Project Settings 對照同名渲染選項；此表記錄目標值，不依賴單一 `.godot` 內部鍵名。

## Unity 6.3 URP Low 對照組

| URP／Quality 項目 | 建議值 |
|---|---|
| Render Pipeline Asset | 專用 Low Asset；不與高品質設定共用 |
| HDR | Disabled |
| Depth Texture / Opaque Texture | Disabled |
| MSAA | Disabled（可另測 2x） |
| SRP Batcher | Enabled |
| SSAO、後處理堆疊、Volumetrics | Disabled |
| Render Scale | 1.0 預設，可調 0.7–1.0 |
| Shadow Distance / Resolution | 預設關閉；可選 50 m / 1024 |
| VSync / Target Frame Rate | 垂直同步依測試模式固定；目標 60 FPS |
| HUD | Native display resolution；與 3D render scale 分離 |

## 場景與角色預算

- 每名角色 800–1,500 三角面、最多 24 根骨骼、每頂點最多 2 個骨骼權重；22 名角色共用材質並以材質參數套隊色。
- 球員與足球預設使用 Blob Shadow。需要對照時才開單層即時陰影。
- 草皮用單一平面與程序化條紋，不建立 3D 草葉。看台採靜態低面數幾何和 GPU Instancing 紙片觀眾，目標 draw calls < 5。
- 球員和球分別使用 3D Render Scale 與原生解析度 HUD；低畫質可選 FXAA。

## CPU 更新預算

- `MatchCore` 移動與碰撞以固定 60 Hz 執行。
- AI 戰術、傳球掃描以每名球員 12–15 Hz 更新；更新工作錯峰分配到物理影格，未更新球員沿用上次決策，由 60 Hz 移動層平滑執行。
- 60 Hz 與渲染更新的 managed allocation 目標為 0 B/frame。包括被呼叫的 AI 方法；避免 LINQ、迭代器、裝箱、字串格式化、閉包、每幀建立集合／委派。
- 註冊 AI 可在初始化時配置陣列；執行中加入球員只可發生在載入／重置邊界。

## 量測方法

在實際目標電腦、1080p、22 人完整比賽場景量測至少 10 分鐘；記錄平均與 P99 幀時間、最差尖峰、CPU/GPU 時間、常駐記憶體和 GC bytes/frame。固定鏡頭與比賽狀況，分別記錄 Compatibility 和 URP Low，並測試 100%、85%、70% 3D render scale。這些數字是待實機驗證的驗收門檻，原型目前尚無此硬體量測結果。
