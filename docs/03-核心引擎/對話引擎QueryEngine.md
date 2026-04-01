# 對話引擎 QueryEngine：Claude Code 的「心臟」

## 讀完這篇你會知道

- QueryEngine 是什麼，為什麼它是整個 Claude Code 最核心的部分
- 一次對話從使用者輸入到 AI 回覆，中間經歷了哪些步驟
- 什麼是「系統提示」(system prompt)，它如何影響 AI 的行為
- 串流回應（streaming）是怎麼運作的——為什麼回覆是一個字一個字出現的
- 工具呼叫（tool calls）如何被偵測和分派

---

## 用比喻來理解：一位非常能幹的秘書

想像 QueryEngine 就是你身邊一位非常能幹的秘書。你交代一件事之後：

1. **你說話**（使用者輸入）——「幫我查一下上個月的銷售報告」
2. **秘書整理背景資料**（建構上下文）——秘書先翻出你的行事曆、之前的對話紀錄、公司規定
3. **秘書開始思考和回覆**（呼叫 API）——秘書把你的需求加上背景資料一起考慮
4. **秘書可能需要動手做事**（工具呼叫）——「我需要先打開檔案櫃拿資料」
5. **秘書把結果報告給你**（回覆顯示）——「找到了，上個月銷售額是...」
6. **等待你的下一個指示**（回到步驟 1）

這個循環不斷重複，就形成了你和 Claude Code 之間的對話。

---

## QueryEngine 的基本結構

打開 `QueryEngine.ts`，你會看到這個類別（class）的定義：

```typescript
// 檔案：restored-src/src/QueryEngine.ts

export class QueryEngine {
  private config: QueryEngineConfig       // 設定（用什麼工具、什麼模型等）
  private mutableMessages: Message[]       // 對話歷史紀錄
  private abortController: AbortController // 「緊急停止」按鈕
  private permissionDenials: SDKPermissionDenial[] // 被拒絕的權限紀錄
  private totalUsage: NonNullableUsage     // API 使用量統計
  private readFileState: FileStateCache    // 已讀檔案的快取

  constructor(config: QueryEngineConfig) {
    this.config = config
    this.mutableMessages = config.initialMessages ?? []
    // ^^^^^^^^^^^^^^^^^^^ 如果有之前的對話紀錄，就用它；否則從空白開始
    this.abortController = config.abortController ?? createAbortController()
    this.permissionDenials = []
    this.readFileState = config.readFileCache
    this.totalUsage = EMPTY_USAGE
  }
```

> **給初學者的解釋**：`class` 就像一張設計圖。`QueryEngine` 這張設計圖描述了「對話引擎」需要記住哪些東西（`private` 欄位）以及能做什麼事（方法）。`constructor` 是「建造過程」——根據設計圖蓋出一台真正的引擎。

### 設定物件 QueryEngineConfig

引擎需要知道很多資訊才能工作。就像秘書第一天上班需要知道：辦公室在哪、有哪些工具可用、老闆的偏好等等：

```typescript
export type QueryEngineConfig = {
  cwd: string                    // 目前的工作目錄（「辦公室在哪」）
  tools: Tools                   // 可用的工具清單（「有哪些文具和設備」）
  commands: Command[]            // 可用的指令清單（「有哪些 SOP 流程」）
  mcpClients: MCPServerConnection[] // 外部服務連線（「合作廠商的聯絡方式」）
  canUseTool: CanUseToolFn       // 權限檢查函式（「什麼事需要先問老闆」）
  customSystemPrompt?: string    // 自訂系統提示（「特殊的工作規範」）
  maxTurns?: number              // 最多幾輪對話（「今天最多處理幾件事」）
  maxBudgetUsd?: number          // 花費上限（「預算不能超過多少」）
  // ... 更多設定
}
```

---

## 對話循環：submitMessage 方法

`submitMessage` 是整個 QueryEngine 最重要的方法。每當使用者送出一則訊息，就會呼叫它一次。它是一個「非同步產生器」（AsyncGenerator），意思是它可以**一邊處理、一邊回傳結果**——這就是為什麼你看到 AI 的回覆是一個字一個字出現的。

```typescript
async *submitMessage(
  prompt: string | ContentBlockParam[],
  options?: { uuid?: string; isMeta?: boolean },
): AsyncGenerator<SDKMessage, void, unknown> {
```

> **給初學者的解釋**：`async *` 代表這是一個「非同步產生器」。想像一條生產線——產品做好一個就送出一個，不需要等全部做完。`yield` 就是「送出一個產品」的動作。

### 完整的對話循環

```mermaid
sequenceDiagram
    participant U as 使用者
    participant QE as QueryEngine
    participant SP as 系統提示建構器
    participant API as Claude API
    participant T as 工具系統

    U->>QE: submitMessage("幫我讀取 config.json")

    Note over QE: 第一步：處理使用者輸入
    QE->>QE: processUserInput() 解析輸入<br>（是否為斜線指令？是否有附件？）
    QE->>QE: 將訊息加入 mutableMessages

    Note over QE,SP: 第二步：建構上下文
    QE->>SP: fetchSystemPromptParts()
    SP-->>QE: 系統提示 + 使用者上下文 + 系統上下文

    Note over QE,API: 第三步：呼叫 API
    QE->>API: query({ messages, systemPrompt, tools, ... })

    loop 串流回應
        API-->>QE: yield 文字片段 "好的，"
        QE-->>U: 顯示 "好的，"
        API-->>QE: yield 文字片段 "我來讀取"
        QE-->>U: 顯示 "我來讀取"
        API-->>QE: yield 工具呼叫 { tool: "FileRead", path: "config.json" }

        Note over QE,T: 第四步：執行工具
        QE->>T: 檢查權限 → 執行 FileRead
        T-->>QE: 檔案內容
        QE->>API: 把工具結果回傳給 API

        API-->>QE: yield "檔案內容如下：..."
        QE-->>U: 顯示完整回覆
    end

    Note over QE: 第五步：記錄 & 結算
    QE->>QE: 記錄對話、統計用量
    QE-->>U: yield { type: 'result', success: true }
```

---

## 深入每個步驟

### 步驟一：處理使用者輸入

使用者輸入的文字不一定是純文字。它可能是：
- 一般的問題或指令
- 斜線指令（如 `/commit`、`/compact`）
- 帶有附件的訊息

`processUserInput()` 負責解析這些不同的輸入：

```typescript
const {
  messages: messagesFromUserInput,
  shouldQuery,       // 是否需要呼叫 API（斜線指令不需要）
  allowedTools,      // 這次對話允許使用哪些工具
  model: modelFromUserInput,  // 使用者有沒有指定模型
  resultText,        // 如果是本地指令，直接的結果文字
} = await processUserInput({
  input: prompt,
  mode: 'prompt',
  // ...
})

// 把新訊息加入對話歷史
this.mutableMessages.push(...messagesFromUserInput)
```

### 步驟二：建構系統提示

「系統提示」是什麼？想像你雇了一位新秘書，第一天你會給他一份「工作手冊」，裡面寫著：
- 你是誰、你的角色是什麼
- 工作規範和注意事項
- 可以使用哪些工具
- 目前的專案環境資訊

這份「工作手冊」就是系統提示（system prompt）。每次呼叫 API 時，它都會和對話歷史一起送出：

```typescript
const {
  defaultSystemPrompt,   // 預設的系統提示（Claude Code 內建的「工作手冊」）
  userContext,           // 使用者相關的上下文（專案資訊、CLAUDE.md 等）
  systemContext,         // 系統環境上下文（作業系統、Git 狀態等）
} = await fetchSystemPromptParts({
  tools,
  mainLoopModel: initialMainLoopModel,
  mcpClients,
  customSystemPrompt: customPrompt,
})

// 把各部分組合成完整的系統提示
const systemPrompt = asSystemPrompt([
  ...(customPrompt !== undefined ? [customPrompt] : defaultSystemPrompt),
  ...(memoryMechanicsPrompt ? [memoryMechanicsPrompt] : []),
  ...(appendSystemPrompt ? [appendSystemPrompt] : []),
])
```

### 步驟三：呼叫 Claude API

這是核心中的核心。QueryEngine 把組裝好的訊息送給 `query()` 函式，它負責和 Claude API 通訊：

```typescript
for await (const message of query({
  messages,           // 完整的對話歷史
  systemPrompt,       // 系統提示（「工作手冊」）
  userContext,         // 使用者上下文
  systemContext,       // 系統上下文
  canUseTool: wrappedCanUseTool,  // 權限檢查
  toolUseContext: processUserInputContext,
  fallbackModel,      // 備用模型
  querySource: 'sdk',
  maxTurns,           // 最大輪數限制
  taskBudget,         // 預算限制
})) {
  // 逐一處理 API 回傳的訊息...
}
```

### 步驟四：串流回應與工具呼叫

API 的回應是以「串流」的方式一段一段傳回來的。就像秘書一邊想、一邊說，而不是全部想完才開口。

在串流過程中，AI 可能會決定使用工具。例如，當它說「我來幫你讀取檔案」時，API 會回傳一個特殊的「工具呼叫」訊息。QueryEngine 接到後會：

1. **權限檢查**：這個工具允許使用嗎？需要使用者確認嗎？
2. **執行工具**：呼叫對應工具的 `call()` 方法
3. **回傳結果**：把工具的輸出送回 API，讓 AI 繼續回覆

### 步驟五：記錄與結算

對話結束後，QueryEngine 會：
- 記錄對話到磁碟（用於恢復對話、歷史查詢）
- 統計 API 使用量和費用
- 回報最終結果

```typescript
yield {
  type: 'result',
  subtype: 'success',
  duration_ms: Date.now() - startTime,
  duration_api_ms: getTotalAPIDuration(),
  num_turns: messages.length - 1,
  total_cost_usd: getTotalCost(),
  usage: this.totalUsage,
  // ...
}
```

---

## 訊息管理：對話的記憶

`mutableMessages` 是一個陣列，儲存了整個對話的歷史。每則訊息都有類型：

| 類型 | 說明 | 比喻 |
|-----|------|------|
| `user` | 使用者說的話 | 老闆的指示 |
| `assistant` | AI 的回覆 | 秘書的回報 |
| `system` | 系統訊息 | 辦公室公告 |
| `tool_use` | AI 決定使用工具 | 秘書說「我去查一下」 |
| `tool_result` | 工具的執行結果 | 秘書查完回來報告 |

每次呼叫 API 時，整個對話歷史都會一起送出，這樣 AI 才能記住之前說過什麼。但隨著對話變長，歷史也會越來越大，佔用更多的 token（計費單位）。所以 Claude Code 有一個「壓縮」（compact）機制，可以摘要舊的對話內容。

---

## 權限包裝：安全守門員

QueryEngine 在呼叫工具之前，會透過 `wrappedCanUseTool` 檢查權限。這個包裝函式除了檢查權限，還會記錄被拒絕的操作：

```typescript
const wrappedCanUseTool: CanUseToolFn = async (
  tool, input, toolUseContext, assistantMessage, toolUseID, forceDecision,
) => {
  const result = await canUseTool(
    tool, input, toolUseContext, assistantMessage, toolUseID, forceDecision,
  )

  // 追蹤被拒絕的操作，方便 SDK 回報
  if (result.behavior !== 'allow') {
    this.permissionDenials.push({
      tool_name: sdkCompatToolName(tool.name),
      tool_use_id: toolUseID,
      tool_input: input,
    })
  }

  return result
}
```

這就像秘書在動手之前，會先確認「這件事我有權限做嗎？需不需要先問老闆？」

---

## 對話在不同模式下的運作

```mermaid
flowchart LR
    subgraph 互動模式
        A["REPL 介面"] --> B["使用者輸入"]
        B --> C["QueryEngine.submitMessage()"]
        C --> D["串流回應顯示在畫面上"]
        D --> B
    end

    subgraph 非互動模式
        E["命令列 -p 參數"] --> F["QueryEngine.submitMessage()"]
        F --> G["收集完整回應"]
        G --> H["輸出到 stdout"]
    end
```

不管是哪種模式，核心的對話邏輯都在 QueryEngine 裡面。差別只在於「輸入從哪裡來」和「輸出送到哪裡去」。

---

## 本章重點回顧

1. **QueryEngine 是 Claude Code 的心臟**——它管理整個對話的生命週期
2. **一次對話的循環**：使用者輸入 -> 建構上下文 -> 呼叫 API -> 處理回應 -> 執行工具 -> 回到等待輸入
3. **系統提示就像「工作手冊」**——告訴 AI 它的角色、規範、可用工具
4. **串流回應**讓使用者不用等全部完成就能看到回覆，體驗更好
5. **工具呼叫**是 AI 「動手做事」的方式——API 回傳工具呼叫請求，QueryEngine 執行後把結果回傳
6. **mutableMessages 是對話的記憶**——完整保存所有歷史，每次呼叫 API 都會送出
7. **權限系統**確保工具使用前都經過安全檢查
8. **同一個 QueryEngine 服務兩種模式**——互動式（REPL）和非互動式（-p）
