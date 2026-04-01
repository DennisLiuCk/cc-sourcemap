# API 通訊服務：Claude Code 如何與 Claude 大腦對話

## 讀完這篇你會知道

- Claude Code 如何將你的問題傳送給 Claude AI 並接收回答
- 什麼是「串流回應」，為什麼你能看到文字一個一個跑出來
- 當網路出錯時，系統如何自動重試
- 速率限制是什麼，為什麼有時候需要等待
- Token 計算與費用追蹤的運作方式

---

## 一、想像你在打電話叫外送

在開始之前，讓我們用一個日常比喻來理解整個流程。

想像 Claude Code 是你的私人秘書，而 Claude AI 是一位遠端的專家顧問。每次你問一個問題，秘書都要：

1. **整理你的問題**（建立請求）
2. **拿出你的會員卡**（認證身份）
3. **打電話給顧問**（發送請求）
4. **即時轉述顧問的回答**（串流回應）
5. **記錄通話費用**（計算 Token 費用）

這就是 API 通訊服務做的事情。

---

## 二、核心程式碼結構

Claude Code 的 API 通訊主要由以下檔案構成：

| 檔案 | 角色 |
|------|------|
| `services/api/claude.ts` | 主要的 API 呼叫邏輯，建構請求與處理回應 |
| `services/api/bootstrap.ts` | 啟動時取得伺服器端設定 |
| `services/api/client.ts` | 建立與管理 Anthropic SDK 客戶端 |
| `services/api/withRetry.ts` | 錯誤重試機制 |
| `services/api/errors.ts` | 錯誤訊息處理 |
| `services/api/logging.ts` | API 呼叫紀錄 |

---

## 三、請求的完整生命週期

```mermaid
sequenceDiagram
    participant 使用者
    participant Claude Code
    participant 認證模組
    participant Anthropic API
    participant 串流解析器
    participant 費用追蹤器

    使用者->>Claude Code: 輸入問題
    Claude Code->>Claude Code: 組裝訊息與工具清單
    Claude Code->>認證模組: 取得 API 金鑰或 OAuth Token
    認證模組-->>Claude Code: 回傳認證資訊
    Claude Code->>Anthropic API: 發送串流請求

    loop 每個回應片段
        Anthropic API-->>串流解析器: 傳送文字片段
        串流解析器-->>使用者: 即時顯示文字
    end

    Anthropic API-->>Claude Code: 回應完成（含 Token 用量）
    Claude Code->>費用追蹤器: 記錄 Token 數量與費用
    費用追蹤器-->>Claude Code: 更新累計費用
```

---

## 四、建構請求：把你的問題打包好

當你輸入一個問題，Claude Code 必須把很多資訊一起打包送出。在 `claude.ts` 的開頭，我們可以看到它匯入了大量的型別定義：

```typescript
// claude.ts - 匯入 Anthropic SDK 的訊息型別
import type {
  BetaContentBlock,           // 回應內容區塊
  BetaMessage,                // 完整的回應訊息
  BetaMessageStreamParams,    // 串流請求的參數
  BetaRawMessageStreamEvent,  // 串流事件
  BetaToolUnion,              // 工具定義
  BetaUsage,                  // Token 用量統計
  // ... 其他型別
} from '@anthropic-ai/sdk/resources/beta/messages/messages.mjs'
```

> **白話解釋：** 這些 `import type` 就像是在告訴程式：「等一下我要用到這些格式，先準備好。」就像你寄包裹前，要先準備好合適大小的箱子。

一個完整的請求包含：

- **訊息歷史**：之前的對話紀錄
- **系統提示詞**：告訴 Claude 它的角色和規則
- **工具清單**：Claude 可以使用的工具（讀檔案、執行指令等）
- **模型設定**：使用哪個模型、最大 Token 數、思考模式等

---

## 五、Bootstrap：開機時先問問伺服器

在你開始使用之前，Claude Code 會先向 Anthropic 伺服器要一些初始設定。這就是 `bootstrap.ts` 做的事：

```typescript
// bootstrap.ts - 啟動時向伺服器取得設定資料
async function fetchBootstrapAPI(): Promise<BootstrapResponse | null> {
  // 如果使用者關閉了非必要流量，就跳過
  if (isEssentialTrafficOnly()) {
    logForDebugging('[Bootstrap] Skipped: Nonessential traffic disabled')
    return null
  }

  // 只有使用 Anthropic 第一方服務才需要
  if (getAPIProvider() !== 'firstParty') {
    logForDebugging('[Bootstrap] Skipped: 3P provider')
    return null
  }
  // ...向 /api/claude_cli/bootstrap 端點請求資料
}
```

> **白話解釋：** 這就像你每天上班前，先看一下公司公告欄有沒有新的規定。Bootstrap 會回傳額外的模型選項等伺服器端設定，並把結果快取到本地磁碟，只有真正有變動時才會寫入。

---

## 六、串流回應：看直播 vs 下載電影

這是整個 API 通訊中最有趣的部分。

### 傳統方式（非串流）
就像**下載一部電影** -- 你按下下載，等待整部電影下載完成，然後才能開始看。如果電影很長，你可能要等好幾分鐘什麼都看不到。

### 串流方式（Claude Code 採用的方式）
就像**看直播** -- 影片一邊錄一邊播，你立刻就能看到畫面。即使整場直播還沒結束，你已經在享受內容了。

Claude Code 使用串流（Streaming）來接收 Claude 的回答。程式碼中匯入了串流相關的型別：

```typescript
// claude.ts - 串流相關匯入
import type { Stream } from '@anthropic-ai/sdk/streaming.mjs'
import type { StreamEvent } from '../../types/message.js'
```

每當 API 傳回一小段文字，系統就會立刻處理並顯示給你。這就是為什麼你能看到文字一個字一個字地出現在螢幕上。

串流事件的類型包括：
- `content_block_start`：一個內容區塊開始了
- `content_block_delta`：收到一小段新的文字
- `content_block_stop`：這個區塊結束了
- `message_stop`：整個回應結束了

---

## 七、錯誤處理與自動重試

網路通訊不總是順利的。Claude Code 有一套完善的重試機制，定義在 `withRetry.ts` 中：

```typescript
// withRetry.ts - 重試機制的核心常數
const DEFAULT_MAX_RETRIES = 10    // 最多重試 10 次
const MAX_529_RETRIES = 3         // 伺服器過載（529）最多重試 3 次
export const BASE_DELAY_MS = 500  // 基礎等待時間 500 毫秒
```

> **白話解釋：** 這就像你打電話叫外送，如果第一次沒打通，你會過一會兒再試。但你不會無限地打，試了幾次還不通就放棄了。

重試策略會根據不同的錯誤類型做不同的處理：

| 錯誤類型 | 處理方式 |
|---------|---------|
| 網路連線超時 | 自動重試，逐漸延長等待時間 |
| 伺服器過載（529） | 最多重試 3 次，僅限前景查詢 |
| 認證失敗（401） | 嘗試刷新 OAuth Token |
| 使用者取消 | 立即停止，不重試 |

值得注意的是，系統會區分「前景」和「背景」請求：

```typescript
// 只有使用者正在等待的查詢才會重試 529 錯誤
const FOREGROUND_529_RETRY_SOURCES = new Set<QuerySource>([
  'repl_main_thread',  // 主要對話執行緒
  'sdk',               // SDK 呼叫
  'compact',           // 壓縮操作
  // ... 等等
])
```

這代表如果是背景任務（如產生標題、建議等），遇到伺服器過載就不會重試，避免雪上加霜。

---

## 八、速率限制：排隊等候的禮貌

就像熱門餐廳有人數限制，API 也有使用限制。`claudeAiLimits.ts` 負責追蹤這些限制：

```typescript
// claude.ts 中匯入限制相關功能
import {
  currentLimits,                     // 目前的限制狀態
  extractQuotaStatusFromError,       // 從錯誤中提取配額資訊
  extractQuotaStatusFromHeaders,     // 從回應標頭提取配額資訊
} from '../claudeAiLimits.js'
```

當 API 回應中包含速率限制資訊時，系統會從 HTTP 標頭中提取這些資料，讓你知道還剩多少使用額度。

---

## 九、Token 計算與費用追蹤

每次 API 呼叫都會消耗「Token」-- 可以把 Token 想成是**文字的計量單位**，大約每 4 個英文字母算 1 個 Token。

```typescript
// claude.ts - 費用追蹤相關匯入
import { addToTotalSessionCost } from 'src/cost-tracker.js'
import { calculateUSDCost } from 'src/utils/modelCost.js'
import { tokenCountFromLastAPIResponse } from '../../utils/tokens.js'
```

每次 API 回應完成後，系統會：

1. 從回應中讀取 Token 使用量（輸入 Token、輸出 Token、快取讀取 Token 等）
2. 根據使用的模型，計算對應的美元費用
3. 加入本次工作階段的累計費用

```typescript
// cost-tracker.ts - 費用追蹤的匯出
export {
  getTotalCostUSD as getTotalCost,  // 取得總費用（美元）
  getTotalInputTokens,               // 總輸入 Token 數
  getTotalOutputTokens,              // 總輸出 Token 數
  getTotalCacheReadInputTokens,      // 快取讀取的 Token 數
  getTotalCacheCreationInputTokens,  // 快取建立的 Token 數
}
```

> **白話解釋：** 就像計程車的計費表。每走一段路（每處理一些文字），費用就會增加。你隨時都可以看到目前累計了多少。

---

## 十、Prompt 快取：聰明的記憶力

Claude Code 有一個聰明的優化功能：**Prompt 快取（Prompt Caching）**。

```typescript
// claude.ts - 快取相關功能
import {
  CACHE_TTL_1HOUR_MS,
  checkResponseForCacheBreak,
  recordPromptState,
} from './promptCacheBreakDetection.js'
```

這就像你每次去同一家餐廳，服務生已經記住你之前點過什麼了。系統提示詞和之前的對話歷史如果沒有改變，伺服器可以直接從快取中讀取，而不需要重新處理，這樣既省時又省錢。

快取讀取的 Token 費用遠低於正常輸入 Token 的費用，所以長時間的對話會越來越經濟實惠。

---

## 十一、額外的請求參數

Claude Code 還支援透過環境變數自訂 API 請求參數：

```typescript
// claude.ts - 額外的請求體參數
export function getExtraBodyParams(betaHeaders?: string[]): JsonObject {
  const extraBodyStr = process.env.CLAUDE_CODE_EXTRA_BODY
  let result: JsonObject = {}
  if (extraBodyStr) {
    // 解析使用者自訂的 JSON 參數
    const parsed = safeParseJSON(extraBodyStr)
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      result = { ...(parsed as JsonObject) }
    }
  }
  return result
}
```

這為進階使用者提供了彈性，可以傳送額外的參數給 API。

---

## 本章重點回顧

| 概念 | 說明 |
|------|------|
| **請求生命週期** | 組裝訊息 → 認證 → 發送 → 串流接收 → 解析 → 記錄費用 |
| **串流回應** | 像看直播一樣，文字即時顯示，不用等整個回答完成 |
| **自動重試** | 遇到網路問題最多重試 10 次，伺服器過載最多重試 3 次 |
| **速率限制** | API 有使用量限制，系統會追蹤你的配額狀態 |
| **Token 計費** | 每次對話都會計算 Token 消耗量和對應費用 |
| **Prompt 快取** | 重複的對話內容可以從快取讀取，降低費用和延遲 |
| **Bootstrap** | 啟動時先向伺服器取得最新的設定和模型選項 |

> **一句話總結：** Claude Code 的 API 通訊服務就像一位訓練有素的秘書，負責把你的問題包裝好、送出去、即時轉述回答、處理各種意外狀況，還順便幫你記帳。
