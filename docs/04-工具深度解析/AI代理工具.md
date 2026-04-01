# AI 代理工具：分派工作給團隊成員

## 讀完這篇你會知道

- 什麼是 AI 代理（Agent），它和一般工具有何不同
- AgentTool 如何產生子代理來獨立完成工作
- TaskCreate、TaskGet、TaskStop 等任務管理工具的運作方式
- Fork 子代理的概念：讓 AI 分身工作
- 代理之間如何溝通和回報結果

---

## 前言：從獨自工作到團隊合作

想像你是一位專案經理，手下有一群能幹的同事。當收到一個大型任務時，你不會自己做完所有事，而是把任務分派給不同的人，各自獨立完成後再彙報結果。

Claude Code 的 AgentTool 就是這樣的「專案經理工具」。它可以產生新的 AI 代理（子代理），每個代理都能獨立工作、使用各種工具，最後把結果回報給主代理。

---

## 一、什麼是 AI 代理？

普通的工具就像一把螺絲起子——你告訴它「轉這個螺絲」，它就轉，然後結束。

AI 代理不同。它更像一位**能獨立思考的同事**：你告訴它「修好這台機器」，它會自己判斷需要哪些工具、按什麼順序操作、遇到問題怎麼處理。

```
┌──────────────────────────────────────────────────┐
│           普通工具 vs AI 代理                      │
│                                                  │
│  普通工具（如 FileReadTool）：                     │
│    輸入 → 執行一個動作 → 輸出                     │
│    （一步完成，不會自己決定做什麼）                 │
│                                                  │
│  AI 代理（AgentTool）：                           │
│    輸入 → 思考 → 使用工具 → 思考 → 使用工具       │
│         → 判斷 → 使用工具 → ... → 回報結果        │
│    （多步驟、自主決策、迴圈執行）                   │
│                                                  │
└──────────────────────────────────────────────────┘
```

---

## 二、AgentTool 的核心設計

### 工具定義

```typescript
// 來自 AgentTool/constants.ts — 基本常數
export const AGENT_TOOL_NAME = 'Agent'
export const LEGACY_AGENT_TOOL_NAME = 'Task'  // 舊版名稱，保留向後相容

// 一次性內建代理（執行完就結束，不需要後續互動）
export const ONE_SHOT_BUILTIN_AGENT_TYPES: ReadonlySet<string> = new Set([
  'Explore',  // 探索型代理
  'Plan',     // 規劃型代理
])
```

### 輸入參數

```typescript
// 來自 AgentTool/AgentTool.tsx — 代理工具的輸入格式
const baseInputSchema = lazySchema(() => z.object({
  description: z.string()
    .describe('A short (3-5 word) description of the task'),
    // 任務簡述（3-5 個字）
  prompt: z.string()
    .describe('The task for the agent to perform'),
    // 代理要執行的具體任務
  subagent_type: z.string().optional()
    .describe('The type of specialized agent to use'),
    // 指定使用哪種專門代理
  model: z.enum(['sonnet', 'opus', 'haiku']).optional()
    .describe('Optional model override for this agent'),
    // 可選擇不同的 AI 模型
  run_in_background: z.boolean().optional()
    .describe('Set to true to run this agent in the background'),
    // 是否在背景執行
}))
```

---

## 三、代理的運作流程

### 啟動子代理

當主 AI 決定需要幫助時，它呼叫 AgentTool 並提供任務描述：

```
主 AI 的思考：
  「使用者要我在整個專案中找出所有安全漏洞。
   這是一個開放式的搜尋任務，需要大量檔案閱讀。
   我應該分派給一個代理來做，避免佔用我的注意力。」

呼叫 AgentTool：
  description: "Security audit"
  prompt: "Review all source files for potential security vulnerabilities.
           Check for SQL injection, XSS, and hardcoded credentials.
           Report findings with file paths and line numbers."
  subagent_type: "code-reviewer"
```

### 子代理如何工作

子代理會得到自己的工具集、自己的對話脈絡，然後獨立執行任務：

```
┌──────────────────────────────────────────────┐
│          子代理的獨立工作流程                   │
│                                              │
│  子代理啟動                                   │
│    ↓                                         │
│  閱讀任務指示                                 │
│    ↓                                         │
│  使用 GrepTool 搜尋可疑模式                   │
│    ↓                                         │
│  使用 FileReadTool 讀取可疑檔案               │
│    ↓                                         │
│  分析並記錄發現                               │
│    ↓                                         │
│  產生報告                                     │
│    ↓                                         │
│  回報結果給主 AI                              │
│                                              │
└──────────────────────────────────────────────┘
```

---

## 四、代理的使用準則

原始碼中的提示詞包含了詳細的使用指南：

```typescript
// 來自 AgentTool/prompt.ts — 何時不該使用代理
`When NOT to use the Agent tool:
- If you want to read a specific file path, use the Read tool
- If you are searching for a specific class definition like "class Foo",
  use the Glob tool instead
- If you are searching for code within a specific file or set of 2-3 files,
  use the Read tool instead`
```

簡單來說：**能用簡單工具解決的，不要派出代理**。就像你不會為了拿一杯水而叫一個同事幫你一樣。

### 如何寫好代理指令

```typescript
// 來自 AgentTool/prompt.ts — 如何給代理下達任務
`Brief the agent like a smart colleague who just walked into the room —
it hasn't seen this conversation, doesn't know what you've tried,
doesn't understand why this task matters.
- Explain what you're trying to accomplish and why.
- Describe what you've already learned or ruled out.
- Give enough context about the surrounding problem.`
```

這就像交辦工作給一位剛到的同事——你必須清楚說明：
1. 我們要做什麼？
2. 為什麼要做？
3. 我已經試過什麼了？
4. 目前的脈絡是什麼？

---

## 五、Fork 子代理：AI 的分身術

Fork 是一個進階功能，讓 AI 可以「分身」——創造一個繼承了所有對話脈絡的副本。

```typescript
// 來自 AgentTool/forkSubagent.ts — Fork 代理定義
export const FORK_AGENT = {
  agentType: 'fork',
  tools: ['*'],           // 擁有所有工具
  maxTurns: 200,          // 最多 200 輪對話
  model: 'inherit',       // 繼承父代理的模型
  permissionMode: 'bubble', // 權限提示會上報給父代理
}
```

### Fork 與一般代理的差異

```
┌──────────────────────────────────────────────────────┐
│          Fork 代理 vs 一般代理                         │
│                                                      │
│  一般代理（指定 subagent_type）：                      │
│    - 從零開始，沒有脈絡                               │
│    - 需要在 prompt 中提供完整背景                      │
│    - 使用專門的工具集                                  │
│    - 適合定義明確的任務                                │
│                                                      │
│  Fork 代理（不指定 subagent_type）：                   │
│    - 繼承父代理的完整對話脈絡                          │
│    - 共享 prompt 快取（更省資源）                       │
│    - 使用所有工具                                      │
│    - 適合需要脈絡但輸出不需保留的任務                   │
│                                                      │
└──────────────────────────────────────────────────────┘
```

### Fork 子代理的嚴格規則

```typescript
// 來自 AgentTool/forkSubagent.ts — Fork 子代理收到的指令
export function buildChildMessage(directive: string): string {
  return `STOP. READ THIS FIRST.

You are a forked worker process. You are NOT the main agent.

RULES (non-negotiable):
1. Do NOT spawn sub-agents; execute directly.
2. Do NOT converse, ask questions, or suggest next steps
3. USE your tools directly: Bash, Read, Write, etc.
4. If you modify files, commit your changes before reporting.
5. Keep your report under 500 words.
6. Your response MUST begin with "Scope:".`
}
```

這些規則確保 Fork 子代理保持「工人」的角色——專注做事，不要廢話。

---

## 六、任務管理工具群

除了 AgentTool，還有一系列工具用於管理任務的生命週期。

### TaskCreateTool：建立任務

```typescript
// 來自 TaskCreateTool/TaskCreateTool.ts — 建立任務
const inputSchema = lazySchema(() =>
  z.strictObject({
    subject: z.string().describe('A brief title for the task'),
    description: z.string().describe('What needs to be done'),
    activeForm: z.string().optional()
      .describe('Present continuous form shown in spinner (e.g., "Running tests")'),
  }),
)
```

### TaskGetTool：查詢任務狀態

```typescript
// 來自 TaskGetTool/TaskGetTool.ts — 查詢任務
async call({ taskId }) {
  const task = await getTask(taskListId, taskId)
  return {
    data: {
      task: {
        id: task.id,
        subject: task.subject,
        status: task.status,       // pending, in_progress, completed
        blocks: task.blocks,       // 這個任務阻擋了哪些任務
        blockedBy: task.blockedBy, // 這個任務被哪些任務阻擋
      },
    },
  }
}
```

### TaskStopTool：停止任務

```typescript
// 來自 TaskStopTool/TaskStopTool.ts — 停止執行中的任務
async call({ task_id, shell_id }, { getAppState, setAppState }) {
  const id = task_id ?? shell_id  // 支援新舊兩種參數名稱
  const result = await stopTask(id, { getAppState, setAppState })
  return {
    data: {
      message: `Successfully stopped task: ${result.taskId}`,
      task_id: result.taskId,
      task_type: result.taskType,
    },
  }
}
```

### 任務生命週期

```
┌──────────────────────────────────────────────────┐
│              任務的生命週期                        │
│                                                  │
│  TaskCreate（建立）                               │
│    ↓ 狀態：pending                               │
│  代理開始工作                                     │
│    ↓ 狀態：in_progress                           │
│  TaskGet（監控進度）                              │
│    ↓                                             │
│  ┌─ 成功完成 → 狀態：completed                   │
│  ├─ 需要停止 → TaskStop → 狀態：stopped          │
│  └─ 執行失敗 → 狀態：failed                      │
│                                                  │
└──────────────────────────────────────────────────┘
```

---

## 七、前景執行 vs 背景執行

代理可以選擇在「前景」或「背景」執行：

```typescript
// 來自 AgentTool/prompt.ts — 前景與背景的選擇
`**Foreground vs background**: Use foreground (default) when you need the
agent's results before you can proceed — e.g., research agents whose
findings inform your next steps. Use background when you have genuinely
independent work to do in parallel.`
```

```
┌──────────────────────────────────────────────────┐
│           前景 vs 背景執行                         │
│                                                  │
│  前景（預設）：                                   │
│    主 AI 等待 → 子代理工作 → 結果回來 → 繼續       │
│    用途：需要結果才能繼續的任務                     │
│                                                  │
│  背景：                                           │
│    主 AI 繼續做其他事 ←→ 子代理同時工作             │
│                     ↓                            │
│              完成後通知主 AI                       │
│    用途：獨立的、不需要立即結果的任務               │
│                                                  │
│  平行啟動多個代理：                               │
│    主 AI → 同時啟動代理 A、B、C                    │
│         → 各自獨立工作                            │
│         → 逐一回報結果                            │
│                                                  │
└──────────────────────────────────────────────────┘
```

---

## 八、工作區隔離（Worktree）

代理可以在隔離的 Git 工作區中執行，避免影響主要的程式碼：

```typescript
// 來自 AgentTool/forkSubagent.ts — 工作區隔離通知
export function buildWorktreeNotice(
  parentCwd: string,
  worktreeCwd: string,
): string {
  return `You are operating in an isolated git worktree at ${worktreeCwd}
— same repository, same relative file structure, separate working copy.
Your changes stay in this worktree and will not affect the parent's files.`
}
```

這就像在影印一份文件之後修改影印本——即使改壞了也不會影響正本。

---

## 本章重點回顧

| 概念 | 說明 | 類比 |
|------|------|------|
| AgentTool | 產生獨立工作的子代理 | 把任務分派給同事 |
| Fork 代理 | 繼承脈絡的分身代理 | 把記憶複製給分身 |
| 一般代理 | 從零開始的專門代理 | 雇用新人處理特定任務 |
| TaskCreate | 建立和追蹤任務 | 在白板上寫待辦事項 |
| TaskGet | 查詢任務進度 | 問同事「做到哪了？」 |
| TaskStop | 停止執行中的任務 | 叫同事停下手邊的工作 |
| Worktree | 隔離的工作環境 | 在影印本上做修改 |

**核心理念**：AI 代理系統讓 Claude Code 從「一個人做所有事」進化為「一個團隊協作」。主 AI 負責理解需求和分配工作，子代理負責專注執行，整個系統因此能處理更複雜、更大規模的任務。
