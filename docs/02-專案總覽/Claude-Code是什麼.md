# Claude Code 是什麼？

## 讀完這篇你會知道

- Claude Code 是 Anthropic 推出的官方終端機 AI 工具
- 它能做哪些事情（編輯程式碼、操作檔案、執行指令等）
- 使用者如何與它互動
- 它跟 ChatGPT 等其他 AI 工具有什麼不同
- 它內建了多少工具和指令
- 真實的使用場景範例

---

## 一句話介紹

想像你有一個超級聰明的助理，住在你的電腦終端機裡面。你用打字跟它說話，它就能幫你寫程式、改檔案、查資料、執行指令——這就是 **Claude Code**。

## 基本資訊

根據 `package.json` 中的定義：

- **套件名稱**：`@anthropic-ai/claude-code`
- **版本**：`2.1.88`
- **作者**：Anthropic
- **官方描述**：「Use Claude, Anthropic's AI assistant, right from your terminal. Claude can understand your codebase, edit files, run terminal commands, and handle entire workflows for you.」（在終端機中使用 Anthropic 的 AI 助理 Claude。Claude 能理解你的程式碼庫、編輯檔案、執行終端機指令，並幫你處理完整的工作流程。）

簡單來說，Claude Code 是 Anthropic 公司推出的 **命令列介面（CLI, Command Line Interface）** AI 工具。

> **什麼是 CLI？** 你可以把它想像成「用打字跟電腦對話的方式」。不像一般 App 有按鈕和畫面可以點，CLI 就是一個黑底白字（或其他顏色）的視窗，你輸入文字指令，電腦就回應你。

---

## 它能做什麼？

Claude Code 不只是聊天機器人——它能直接「動手做事」。以下是它的核心能力：

### 1. 編輯程式碼和檔案

Claude Code 有一整套檔案操作工具：

| 工具名稱 | 功能 |
|---------|------|
| `FileReadTool` | 讀取檔案內容 |
| `FileEditTool` | 精準修改檔案中的特定段落 |
| `FileWriteTool` | 寫入全新的檔案 |
| `GlobTool` | 用模式搜尋檔案名稱（像是找出所有 `.js` 結尾的檔案） |
| `GrepTool` | 在檔案內容中搜尋特定文字 |
| `NotebookEditTool` | 編輯 Jupyter 筆記本 |

> **生活比喻**：想像你請一個助理幫你整理文件。`FileReadTool` 就像「幫我把那份文件拿過來看看」，`FileEditTool` 就像「把第三段改成這樣」，`GlobTool` 就像「幫我找出所有跟會議有關的文件」。

### 2. 執行終端機指令

| 工具名稱 | 功能 |
|---------|------|
| `BashTool` | 在 Linux/macOS 上執行 Shell 指令 |
| `PowerShellTool` | 在 Windows 上執行 PowerShell 指令 |
| `REPLTool` | 執行程式語言的互動式環境（如 Python、Node.js） |

這表示 Claude Code 可以幫你安裝套件、編譯程式、執行測試——幾乎任何你在終端機能做的事。

### 3. 版本控制（Git）操作

透過 `BashTool`，Claude Code 能直接執行 Git 指令，幫你：

- 建立新的分支（Branch）
- 提交變更（Commit）
- 推送到遠端倉庫（Push）
- 甚至建立 Pull Request

原始碼中有專門的指令如 `commit.ts`、`commit-push-pr.ts` 來處理這些工作流程。

### 4. 網路搜尋和資料擷取

| 工具名稱 | 功能 |
|---------|------|
| `WebSearchTool` | 搜尋網路資訊 |
| `WebFetchTool` | 擷取特定網頁的內容 |

### 5. 與外部服務溝通

| 工具名稱 | 功能 |
|---------|------|
| `MCPTool` | 連接 MCP 伺服器（Model Context Protocol，模型情境協定）上的外部工具 |
| `AgentTool` | 啟動子代理來處理複雜任務 |
| `SendMessageTool` | 在代理之間傳遞訊息 |
| `SkillTool` | 呼叫預定義的技能 |

### 6. 任務管理

| 工具名稱 | 功能 |
|---------|------|
| `TaskCreateTool` | 建立背景任務 |
| `TaskListTool` | 列出所有任務 |
| `TaskGetTool` | 查看任務狀態 |
| `TaskStopTool` | 停止任務 |
| `TodoWriteTool` | 管理待辦事項清單 |

---

## 工具生態系的規模

從原始碼還原中，我們發現 Claude Code 2.1.88 版包含：

- **40+ 個工具**（Tools）——AI 可以直接呼叫的能力
- **100+ 個指令**（Commands）——使用者用 `/` 觸發的操作
- **30+ 個服務**（Services）——在背後默默運作的基礎建設
- **140+ 個 UI 元件**（Components）——終端機中的顯示介面

這就像一間大型醫院：工具是醫療器材，指令是掛號窗口的服務項目，服務是水電空調等基礎設施，UI 元件是指示牌和螢幕。

---

## 使用者如何與它互動？

### 啟動方式

在終端機中輸入：

```bash
claude
```

這會啟動 Claude Code 的互動式介面（REPL, Read-Eval-Print Loop，讀取-執行-輸出 迴圈）。

### 對話方式

啟動後，你可以直接用自然語言跟它說話：

```
> 幫我建立一個新的 React 元件叫做 UserProfile

> 找出所有包含 "TODO" 的檔案

> 把 README.md 中的版本號從 1.0 改成 2.0

> 執行測試並告訴我哪些失敗了
```

### 斜線指令

除了自然語言，你還可以使用以 `/` 開頭的特殊指令：

```
/help          查看幫助
/config        修改設定
/compact       壓縮對話歷史
/cost          查看目前花費
/model         切換 AI 模型
/memory        管理記憶
/resume        恢復之前的對話
/vim           切換 Vim 模式
/theme         更換介面主題
/plan          進入規劃模式
```

從原始碼中我們可以看到完整的指令清單，包括 `branch`、`commit`、`diff`、`review`、`doctor`、`export`、`share` 等等——幾乎涵蓋了軟體開發的每一個環節。

### 非互動模式

Claude Code 也可以用「一次性」的方式執行，不需要進入互動介面：

```bash
claude -p "解釋這個專案的架構"
```

這種方式特別適合在自動化腳本或 CI/CD 流程中使用。

---

## 跟其他 AI 工具有什麼不同？

```mermaid
graph LR
    subgraph "ChatGPT / Claude.ai 網頁版"
        A[使用者] -->|打字| B[網頁瀏覽器]
        B -->|發送訊息| C[AI 回覆文字]
    end

    subgraph "Claude Code 終端機版"
        D[使用者] -->|打字| E[終端機]
        E -->|理解意圖| F[AI 選擇工具]
        F -->|執行| G[實際操作電腦]
        G -->|回報結果| E
    end
```

| 比較項目 | ChatGPT / Claude.ai 網頁版 | Claude Code |
|---------|---------------------------|-------------|
| 介面 | 網頁瀏覽器 | 終端機（命令列） |
| 操作方式 | 只能聊天 | 能直接動手改檔案、執行指令 |
| 適用對象 | 所有人 | 主要是開發者 |
| 能否操作你的電腦 | 不能 | 能（在你授權的範圍內） |
| 工作範圍 | 一次一個對話 | 能管理整個專案 |
| 權限控制 | 無需（因為不碰你的電腦） | 有完整的權限系統 |

> **關鍵差異**：ChatGPT 像是一個「顧問」，只能給你建議；Claude Code 像是一個「助手」，能直接幫你把事情做完。

---

## 真實使用場景

### 場景一：修復程式碼中的錯誤

```
你：這個函式在輸入空陣列時會報錯，幫我修好它

Claude Code 的做法：
1. 用 FileReadTool 讀取相關檔案
2. 分析問題所在
3. 用 FileEditTool 修改程式碼
4. 用 BashTool 執行測試確認修復成功
```

### 場景二：建立新功能

```
你：幫我加一個使用者登入頁面

Claude Code 的做法：
1. 用 GlobTool 了解專案結構
2. 用 FileReadTool 閱讀現有程式碼風格
3. 用 FileWriteTool 建立新的元件檔案
4. 用 FileEditTool 在路由設定中加入新頁面
5. 用 BashTool 安裝需要的套件
```

### 場景三：程式碼審查

```
你：/review

Claude Code 的做法：
1. 用 BashTool 執行 git diff 查看變更
2. 逐一分析每個修改
3. 提出改善建議
4. 必要時直接幫你修改
```

### 場景四：理解陌生的程式碼庫

```
你：解釋這個專案的架構和主要功能

Claude Code 的做法：
1. 用 GlobTool 掃描目錄結構
2. 用 FileReadTool 閱讀關鍵檔案（如 package.json、主進入點）
3. 用 GrepTool 搜尋重要的模式和關鍵字
4. 整合資訊，給你一份清晰的架構說明
```

---

## 技術需求

根據 `package.json`：

- **Node.js 版本**：需要 18.0.0 或以上
- **執行環境**：使用 Bun 打包（一種快速的 JavaScript 執行引擎）
- **模組系統**：ESM（ECMAScript Modules）
- **支援平台**：macOS（ARM 和 x64）、Linux（ARM 和 x64）、Windows（ARM 和 x64）

> **什麼是 Node.js？** 它是讓 JavaScript（一種程式語言）可以在電腦上直接執行的環境，不需要透過瀏覽器。就像你需要安裝 Java 才能玩 Minecraft 一樣，你需要安裝 Node.js 才能使用 Claude Code。

---

## 安全機制

Claude Code 並不是毫無限制地操作你的電腦。從原始碼中我們可以看到完整的權限系統：

- **權限模式（Permission Mode）**：控制 AI 能做什麼
- **永遠允許規則（Always Allow Rules）**：你明確同意的操作
- **永遠拒絕規則（Always Deny Rules）**：你明確禁止的操作
- **每次詢問規則（Always Ask Rules）**：每次都要你確認的操作

這就像手機上的 App 權限管理——你可以決定哪些事情 Claude Code 可以自己做，哪些事情它必須先問你。

---

## 本章重點回顧

1. **Claude Code** 是 Anthropic 公司的官方 CLI AI 工具，版本 2.1.88
2. 它不只是聊天——能**直接操作**你的電腦（編輯檔案、執行指令、管理 Git 等）
3. 內建 **40+ 個工具**、**100+ 個斜線指令**，涵蓋軟體開發全流程
4. 透過終端機互動，支援自然語言和斜線指令兩種方式
5. 相比網頁版 AI 助手，Claude Code 的核心優勢是**能直接動手做事**
6. 有完整的**權限系統**保護你的電腦安全
7. 需要 Node.js 18+ 環境，支援主流作業系統
