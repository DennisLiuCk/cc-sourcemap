# Shell 執行與安全機制：最強大也最危險的工具

## 讀完這篇你會知道

- BashTool 為什麼是 Claude Code 中最複雜的工具
- 指令從輸入到執行的完整安全流水線
- 系統如何偵測危險指令（如 rm -rf、git push --force）
- 沙箱（sandbox）機制如何保護你的系統
- 逾時處理和輸出截斷的設計

---

## 前言：一位謹慎的助理

想像你有一位助理，你可以叫他做任何事——寄信、搬東西、甚至拆房子。但正因為他什麼都能做，所以他每次動手之前都會仔細確認：「你確定要我這樣做嗎？」

BashTool 就是這樣一位助理。它可以執行任何 Shell 指令——安裝軟體、建立資料夾、執行測試、部署應用程式。但也正因為它的強大，系統在它身上建立了最嚴密的安全機制。

看看 BashTool 資料夾的檔案數量就知道了：

```
BashTool/
├── BashTool.tsx              ← 主程式（最龐大的工具主體）
├── bashSecurity.ts           ← 安全檢查引擎
├── bashPermissions.ts        ← 權限管理系統
├── shouldUseSandbox.ts       ← 沙箱判斷邏輯
├── destructiveCommandWarning.ts ← 危險指令警告
├── commandSemantics.ts       ← 指令語意理解
├── sedEditParser.ts          ← sed 指令解析器
├── sedValidation.ts          ← sed 安全驗證
├── modeValidation.ts         ← 模式驗證
├── pathValidation.ts         ← 路徑驗證
├── readOnlyValidation.ts     ← 唯讀模式驗證
├── prompt.ts                 ← 提示詞
├── utils.ts                  ← 工具函式
├── commentLabel.ts           ← 註解標籤
└── toolName.ts               ← 工具名稱
```

**15 個檔案**——其他工具通常只有 3-5 個。這充分說明了 BashTool 的複雜度。

---

## 一、指令執行的安全流水線

每當 AI 想執行一條 Shell 指令，都必須通過一連串的安全檢查。就像機場安檢一樣，任何一關沒過，指令就會被攔下。

```
┌──────────────────────────────────────────────────────────┐
│               BashTool 安全檢查流水線                      │
│                                                          │
│  使用者/AI 提交指令                                       │
│      ↓                                                   │
│  1. 語法解析（parseForSecurity）                          │
│      ↓ 理解指令結構，拆解複合指令                          │
│  2. 安全驗證（bashSecurity.ts）                           │
│      ↓ 偵測注入攻擊、隱藏指令、危險模式                    │
│  3. 權限檢查（bashPermissions.ts）                        │
│      ↓ 比對使用者設定的允許/拒絕規則                       │
│  4. 危險指令警告（destructiveCommandWarning.ts）           │
│      ↓ 標記可能造成不可逆損害的指令                        │
│  5. 沙箱判斷（shouldUseSandbox.ts）                       │
│      ↓ 決定是否在受限環境中執行                            │
│  6. 執行指令                                             │
│      ↓                                                   │
│  7. 結果處理（截斷過長輸出、解讀退出碼）                   │
│                                                          │
└──────────────────────────────────────────────────────────┘
```

---

## 二、語法解析：理解指令的結構

系統首先要「讀懂」指令的意思。這就像助理要先理解你的要求，才能判斷是否安全。

```typescript
// 來自 BashTool/BashTool.tsx — 匯入安全解析器
import { parseForSecurity } from '../../utils/bash/ast.js'
import {
  splitCommand_DEPRECATED,
  splitCommandWithOperators,
} from '../../utils/bash/commands.js'
```

系統使用 **AST（抽象語法樹）解析**來理解指令。舉例來說：

```
指令：git status && npm test
      ↓ 解析後
      ├── 指令 1: git status
      ├── 運算子: &&（前一個成功才執行下一個）
      └── 指令 2: npm test
```

為什麼要這樣拆？因為有人可能把危險指令藏在安全指令後面：

```
echo "hello" && rm -rf /    ← 看起來無害，其實會刪除整台電腦！
```

### 命令替換偵測

```typescript
// 來自 BashTool/bashSecurity.ts — 偵測各種命令替換模式
const COMMAND_SUBSTITUTION_PATTERNS = [
  { pattern: /<\(/, message: 'process substitution <()' },
  { pattern: />\(/, message: 'process substitution >()' },
  { pattern: /\$\(/, message: '$() command substitution' },
  { pattern: /\$\{/, message: '${} parameter substitution' },
  // ... 更多模式
]
```

這些模式可以讓攻擊者在看似無害的指令中「偷渡」危險操作。例如 `$(rm -rf /)` 會先執行刪除操作，再把結果塞進原本的指令中。

### Zsh 特殊危險指令

```typescript
// 來自 BashTool/bashSecurity.ts — Zsh 特有的危險指令
const ZSH_DANGEROUS_COMMANDS = new Set([
  'zmodload',  // 載入模組，可能開啟危險功能
  'emulate',   // 模擬其他 Shell，等同於 eval
  'sysopen',   // 開啟檔案的底層操作
  'syswrite',  // 寫入檔案的底層操作
  'ztcp',      // 建立網路連線（可能外洩資料）
  'zf_rm',     // Zsh 內建的 rm（繞過一般的 rm 檢查）
  // ... 更多
])
```

Zsh 是 macOS 預設的 Shell，它有一些特殊功能可以繞過一般的安全檢查。系統專門列出了這些指令並加以阻擋。

---

## 三、危險指令偵測

系統維護了一份「危險指令清單」，涵蓋了各種可能造成不可逆損害的操作。

```typescript
// 來自 BashTool/destructiveCommandWarning.ts — 危險模式列表
const DESTRUCTIVE_PATTERNS: DestructivePattern[] = [
  // Git 相關的危險操作
  {
    pattern: /\bgit\s+reset\s+--hard\b/,
    warning: 'Note: may discard uncommitted changes',
    // 注意：可能會丟失未提交的修改
  },
  {
    pattern: /\bgit\s+push\b[^;&|\n]*--force\b/,
    warning: 'Note: may overwrite remote history',
    // 注意：可能會覆蓋遠端的歷史記錄
  },

  // 檔案刪除
  {
    pattern: /(^|[;&|\n]\s*)rm\s+-[a-zA-Z]*[rR][a-zA-Z]*f/,
    warning: 'Note: may recursively force-remove files',
    // 注意：可能會強制遞迴刪除檔案
  },

  // 資料庫操作
  {
    pattern: /\b(DROP|TRUNCATE)\s+(TABLE|DATABASE|SCHEMA)\b/i,
    warning: 'Note: may drop or truncate database objects',
    // 注意：可能會刪除或清空資料庫物件
  },

  // 基礎設施
  {
    pattern: /\bterraform\s+destroy\b/,
    warning: 'Note: may destroy Terraform infrastructure',
    // 注意：可能會銷毀 Terraform 基礎設施
  },
]
```

這些警告是**資訊性的**——它們不會阻止指令執行，但會在權限確認對話框中顯示警告，讓使用者知道這個操作的風險。

```
┌──────────────────────────────────────────────────┐
│           常見危險指令與警告對照表                  │
│                                                  │
│  git reset --hard     → 可能丟失未提交的修改       │
│  git push --force     → 可能覆蓋遠端歷史           │
│  git clean -f         → 可能永久刪除未追蹤檔案     │
│  rm -rf               → 可能遞迴強制刪除檔案       │
│  DROP TABLE           → 可能刪除資料庫表           │
│  terraform destroy    → 可能銷毀基礎設施           │
│  kubectl delete       → 可能刪除 Kubernetes 資源   │
│                                                  │
└──────────────────────────────────────────────────┘
```

---

## 四、沙箱機制：在安全的房間裡做危險的事

沙箱就像一間隔離室——指令在裡面執行，即使出了問題，也不會影響到外面的世界。

```typescript
// 來自 BashTool/shouldUseSandbox.ts — 決定是否使用沙箱
export function shouldUseSandbox(input: Partial<SandboxInput>): boolean {
  // 如果沙箱功能未啟用，不使用
  if (!SandboxManager.isSandboxingEnabled()) {
    return false
  }

  // 如果使用者明確要求關閉沙箱（且被允許），不使用
  if (
    input.dangerouslyDisableSandbox &&
    SandboxManager.areUnsandboxedCommandsAllowed()
  ) {
    return false
  }

  // 如果指令在排除清單中，不使用
  if (containsExcludedCommand(input.command)) {
    return false
  }

  return true  // 預設都使用沙箱
}
```

### 沙箱的限制範圍

```typescript
// 來自 BashTool/prompt.ts — 沙箱設定說明
const filesystemConfig = {
  read: {
    denyOnly: [...],         // 禁止讀取的路徑（例如 /etc/shadow）
  },
  write: {
    allowOnly: [...],        // 只允許寫入的路徑（例如專案目錄）
    denyWithinAllow: [...],  // 即使在允許範圍內也禁止的路徑
  },
}
```

```
┌──────────────────────────────────────────────────────┐
│                沙箱保護範圍                            │
│                                                      │
│  檔案系統限制：                                       │
│    ✓ 只能寫入專案目錄和暫存目錄                        │
│    ✗ 不能寫入系統目錄（/etc, /usr 等）                 │
│    ✗ 不能讀取敏感檔案（密碼、金鑰等）                  │
│                                                      │
│  網路限制：                                           │
│    ✓ 只能連線到允許的主機                              │
│    ✗ 不能連線到未知的伺服器                            │
│                                                      │
│  危險指令覆寫：                                       │
│    需要設定 dangerouslyDisableSandbox = true           │
│    → 系統會額外提示使用者確認                          │
│                                                      │
└──────────────────────────────────────────────────────┘
```

注意參數名稱是 `dangerouslyDisableSandbox`——**刻意用 "dangerously"（危險地）來命名**，提醒使用這個參數的人要三思。

---

## 五、指令語意理解

不同的指令有不同的「成功」定義。系統需要理解每個指令的退出碼代表什麼意思。

```typescript
// 來自 BashTool/commandSemantics.ts — 指令語意定義
const COMMAND_SEMANTICS: Map<string, CommandSemantic> = new Map([
  // grep: 0=找到匹配, 1=沒找到, 2+=錯誤
  ['grep', (exitCode) => ({
    isError: exitCode >= 2,
    message: exitCode === 1 ? 'No matches found' : undefined,
  })],

  // diff: 0=檔案相同, 1=檔案不同, 2+=錯誤
  ['diff', (exitCode) => ({
    isError: exitCode >= 2,
    message: exitCode === 1 ? 'Files differ' : undefined,
  })],

  // test/[: 0=條件為真, 1=條件為假, 2+=錯誤
  ['test', (exitCode) => ({
    isError: exitCode >= 2,
    message: exitCode === 1 ? 'Condition is false' : undefined,
  })],
])
```

這很重要！`grep` 找不到匹配時會回傳退出碼 1，但這**不是錯誤**——只是「沒找到」。如果系統不理解這個語意，就會錯誤地認為指令失敗了。

---

## 六、提示詞中的行為準則

BashTool 的提示詞包含了大量的行為指引，告訴 AI 什麼該做、什麼不該做。

```typescript
// 來自 BashTool/prompt.ts — 指引 AI 使用其他專門工具
const toolPreferenceItems = [
  `File search: Use ${GLOB_TOOL_NAME} (NOT find or ls)`,
  `Content search: Use ${GREP_TOOL_NAME} (NOT grep or rg)`,
  `Read files: Use ${FILE_READ_TOOL_NAME} (NOT cat/head/tail)`,
  `Edit files: Use ${FILE_EDIT_TOOL_NAME} (NOT sed/awk)`,
  `Write files: Use ${FILE_WRITE_TOOL_NAME} (NOT echo >/cat <<EOF)`,
  'Communication: Output text directly (NOT echo/printf)',
]
```

這段規則告訴 AI：**雖然 BashTool 什麼都能做，但應該優先使用專門的工具**。就像你有一把瑞士軍刀，但削蘋果時還是該用水果刀。

### Git 安全協議

```typescript
// 來自 BashTool/prompt.ts — Git 操作的安全規範
`Git Safety Protocol:
- NEVER update the git config
- NEVER run destructive git commands (push --force, reset --hard, ...)
  unless the user explicitly requests these actions
- NEVER skip hooks (--no-verify, --no-gpg-sign, etc)
- NEVER run force push to main/master
- CRITICAL: Always create NEW commits rather than amending`
```

這些是硬性規則——AI 在沒有使用者明確要求的情況下，**絕對不能**執行這些危險的 Git 操作。

---

## 七、逾時與輸出管理

長時間執行的指令和大量的輸出都需要特別處理。

```typescript
// 來自 BashTool/prompt.ts — 逾時設定
export function getDefaultTimeoutMs(): number {
  return getDefaultBashTimeoutMs()  // 預設 2 分鐘
}

export function getMaxTimeoutMs(): number {
  return getMaxBashTimeoutMs()      // 最多 10 分鐘
}
```

```typescript
// 來自 BashTool/BashTool.tsx — 背景執行與進度顯示
const PROGRESS_THRESHOLD_MS = 2000  // 2 秒後顯示進度
const ASSISTANT_BLOCKING_BUDGET_MS = 15_000 // 助理模式 15 秒超時
```

```
┌──────────────────────────────────────────────────┐
│             指令執行的時間管理                      │
│                                                  │
│  0-2 秒：正常等待                                 │
│  2 秒後：開始顯示進度指示器                        │
│  超時：                                           │
│    - 前景任務：2 分鐘（預設）                      │
│    - 可延長至 10 分鐘                              │
│    - 背景任務：可用 run_in_background 執行         │
│                                                  │
│  輸出管理：                                       │
│    - 超長輸出會被截斷                              │
│    - 結尾保留（看到最新的結果）                    │
│    - 截斷時會加上提示訊息                          │
│                                                  │
└──────────────────────────────────────────────────┘
```

### 背景執行

```typescript
// 來自 BashTool/prompt.ts — 背景執行說明
`You can use the \`run_in_background\` parameter to run the command
in the background. Only use this if you don't need the result immediately
and are OK being notified when the command completes later.`
```

有些指令（如安裝依賴、跑長時間的測試）不需要等待結果。系統允許把它們放到背景執行，完成後會自動通知 AI。

---

## 八、指令分類：搜尋、讀取與修改

系統還會判斷一個指令是「唯讀」還是「修改」操作：

```typescript
// 來自 BashTool/BashTool.tsx — 指令分類
const BASH_SEARCH_COMMANDS = new Set([
  'find', 'grep', 'rg', 'ag', 'ack', 'locate', 'which', 'whereis'
])

const BASH_READ_COMMANDS = new Set([
  'cat', 'head', 'tail', 'less', 'more',
  'wc', 'stat', 'file', 'strings',
  'jq', 'awk', 'cut', 'sort', 'uniq', 'tr'
])

const BASH_SILENT_COMMANDS = new Set([
  'mv', 'cp', 'rm', 'mkdir', 'rmdir',
  'chmod', 'chown', 'touch', 'ln', 'cd'
])
```

這個分類影響了指令在介面上的顯示方式——搜尋類指令可以被摺疊起來，不佔太多畫面空間。

---

## 九、完整安全流程範例

讓我們追蹤一條指令通過所有安全層的過程：

```
使用者透過 AI 執行：npm test && git push --force origin main

第 1 層（語法解析）：
  → 拆分成兩條指令：
    ├── npm test
    └── git push --force origin main

第 2 層（安全驗證）：
  → npm test：通過 ✓
  → git push --force：偵測到命令替換風險？否 ✓

第 3 層（權限檢查）：
  → npm test：已被自動允許 ✓
  → git push --force：需要使用者確認 ⚠

第 4 層（危險指令警告）：
  → git push --force：匹配 "may overwrite remote history"
  → 在確認對話框中顯示警告

第 5 層（沙箱判斷）：
  → git push 需要網路存取，在沙箱中執行

第 6 層（使用者確認）：
  → 顯示：「git push --force origin main」
  → 警告：「Note: may overwrite remote history」
  → 使用者選擇：允許 / 拒絕
```

---

## 本章重點回顧

| 安全層 | 功能 | 類比 |
|--------|------|------|
| 語法解析 | 理解指令結構 | 助理先聽懂你的要求 |
| 安全驗證 | 偵測注入攻擊和隱藏指令 | 檢查包裹中是否有違禁品 |
| 權限檢查 | 比對允許/拒絕規則 | 確認你有權限做這件事 |
| 危險警告 | 標記高風險操作 | 在危險物品上貼警告標籤 |
| 沙箱執行 | 在受限環境中執行 | 在防爆房間裡打開可疑包裹 |
| 語意理解 | 正確解讀退出碼 | 理解「找不到」不等於「出錯了」 |

**核心哲學**：BashTool 就像一位謹慎的助理——它有能力做任何事，但每次動手前都會仔細確認，確保不會造成無法挽回的損害。安全不是靠單一機制，而是靠**多層防護**的疊加。
