# MCP 協定詳解：AI 的 USB 接口

## 讀完這篇你會知道

- 什麼是 MCP（Model Context Protocol），它為什麼重要
- MCP 的客戶端-伺服器架構如何運作
- Claude Code 如何發現、連線、管理 MCP 伺服器
- MCP 提供的三大資源類型：工具、提示詞、資源
- MCP 伺服器的認證流程
- 官方 MCP 註冊表是什麼
- 為什麼 MCP 是「AI 的 USB 接口」

---

## 一、USB 接口的比喻

想像你買了一台新電腦。這台電腦本身很強大，但如果沒有 USB 接口，你就無法連接滑鼠、鍵盤、隨身碟、印表機......

**MCP 就是 AI 的 USB 接口。**

- **電腦** = Claude Code（AI 應用程式）
- **USB 標準** = MCP 協定（統一的溝通規格）
- **USB 裝置** = MCP 伺服器（各種外部服務：GitHub、Slack、資料庫等）

有了 USB 標準，任何廠商都可以生產相容的裝置；同樣地，有了 MCP，任何開發者都可以建立 Claude Code 能使用的服務。

---

## 二、MCP 架構總覽

```mermaid
graph TB
    subgraph "Claude Code（MCP 客戶端）"
        A[MCPConnectionManager<br/>連線管理員] --> B[MCP Client<br/>客戶端]
        B --> C[工具發現]
        B --> D[資源讀取]
        B --> E[提示詞取得]
    end

    subgraph "傳輸層"
        F[stdio<br/>標準輸入輸出]
        G[SSE<br/>伺服器推送事件]
        H[HTTP<br/>網路請求]
        I[WebSocket<br/>雙向即時通訊]
    end

    subgraph "MCP 伺服器們"
        J[GitHub 伺服器]
        K[Slack 伺服器]
        L[資料庫伺服器]
        M[自訂伺服器]
    end

    B --> F
    B --> G
    B --> H
    B --> I
    F --> J
    G --> K
    H --> L
    I --> M

    subgraph "官方註冊表"
        N[Anthropic MCP Registry<br/>官方已驗證的伺服器清單]
    end

    A -.->|查詢| N
```

---

## 三、核心程式碼結構

MCP 相關的程式碼集中在 `services/mcp/` 目錄下：

| 檔案 | 角色 |
|------|------|
| `client.ts` | MCP 客戶端核心，負責連線與溝通 |
| `MCPConnectionManager.tsx` | React 元件，管理所有 MCP 連線的生命週期 |
| `config.ts` | 讀取和合併各層級的 MCP 設定 |
| `types.ts` | 所有 MCP 相關的型別定義 |
| `auth.ts` | MCP 伺服器的 OAuth 認證 |
| `officialRegistry.ts` | 官方 MCP 註冊表查詢 |
| `normalization.ts` | 伺服器名稱標準化 |
| `headersHelper.ts` | HTTP 標頭輔助工具 |

---

## 四、傳輸方式：各種溝通管道

MCP 支援多種傳輸方式，就像 USB 有不同版本（USB-A、USB-C、Thunderbolt）。在 `types.ts` 中定義了所有支援的傳輸類型：

```typescript
// types.ts - 支援的傳輸方式
export const TransportSchema = lazySchema(() =>
  z.enum(['stdio', 'sse', 'sse-ide', 'http', 'ws', 'sdk']),
)
```

| 傳輸方式 | 比喻 | 說明 |
|---------|------|------|
| `stdio` | 面對面講話 | 透過標準輸入/輸出直接溝通，最簡單 |
| `sse` | 收聽廣播 | 伺服器推送事件，適合遠端伺服器 |
| `http` | 寄信 | 標準 HTTP 請求，最通用 |
| `ws` | 打電話 | WebSocket 雙向即時通訊 |
| `sdk` | 內線電話 | SDK 直接控制，用於 IDE 整合 |

`client.ts` 中匯入了所有這些傳輸的實作：

```typescript
// client.ts - 各種傳輸方式的匯入
import { Client } from '@modelcontextprotocol/sdk/client/index.js'
import { SSEClientTransport } from '@modelcontextprotocol/sdk/client/sse.js'
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js'
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js'
import { WebSocketTransport } from '../../utils/mcpWebSocketTransport.js'
```

---

## 五、伺服器設定：每台 USB 裝置的規格書

每個 MCP 伺服器都需要一份設定，告訴 Claude Code 如何連線。以最常見的 stdio 類型為例：

```typescript
// types.ts - stdio 伺服器的設定格式
export const McpStdioServerConfigSchema = lazySchema(() =>
  z.object({
    type: z.literal('stdio').optional(),  // 類型（可省略，預設就是 stdio）
    command: z.string().min(1, 'Command cannot be empty'),  // 啟動指令
    args: z.array(z.string()).default([]),  // 指令參數
    env: z.record(z.string(), z.string()).optional(),  // 環境變數
  }),
)
```

> **白話解釋：** 這就像說「這個 USB 裝置需要用什麼驅動程式、插在哪個接口、需要什麼設定」。

設定可以來自多個層級（`scope`），就像規則可以來自公司、部門或個人：

```typescript
// types.ts - 設定的來源範圍
export const ConfigScopeSchema = lazySchema(() =>
  z.enum([
    'local',       // 本地（僅此目錄）
    'user',        // 使用者（全域）
    'project',     // 專案
    'dynamic',     // 動態（執行時產生）
    'enterprise',  // 企業（管理員設定）
    'claudeai',    // Claude.ai 雲端
    'managed',     // 受管理的設定
  ]),
)
```

---

## 六、連線管理：插上 USB 後會發生什麼

`MCPConnectionManager.tsx` 負責管理所有 MCP 伺服器的連線狀態：

```typescript
// MCPConnectionManager.tsx - 連線管理的核心介面
interface MCPConnectionContextValue {
  reconnectMcpServer: (serverName: string) => Promise<{
    client: MCPServerConnection;  // 連線物件
    tools: Tool[];                // 伺服器提供的工具
    commands: Command[];          // 伺服器提供的指令
    resources?: ServerResource[]; // 伺服器提供的資源
  }>;
  toggleMcpServer: (serverName: string) => Promise<void>;
}
```

每個 MCP 伺服器連線都有一個狀態，就像 USB 裝置插上後可能正常運作，也可能需要安裝驅動：

```typescript
// types.ts - 伺服器的五種狀態
export type MCPServerConnection =
  | ConnectedMCPServer   // 已連線，正常運作
  | FailedMCPServer      // 連線失敗
  | NeedsAuthMCPServer   // 需要認證（像是 USB 裝置要求輸入密碼）
  | PendingMCPServer     // 正在連線中
  | DisabledMCPServer    // 已停用
```

---

## 七、三大資源類型

MCP 伺服器可以提供三種東西給 Claude Code：

### 1. 工具（Tools）
讓 Claude 可以「做事情」的能力。例如：建立 GitHub Issue、發送 Slack 訊息。

```typescript
// client.ts - 工具相關匯入
import {
  CallToolResultSchema,     // 工具呼叫結果的格式
  ListToolsResultSchema,    // 工具清單的格式
} from '@modelcontextprotocol/sdk/types.js'

// MCPTool 是工具的包裝類別
import { MCPTool } from '../../tools/MCPTool/MCPTool.js'
```

### 2. 提示詞（Prompts）
預先定義好的對話範本。例如：「幫我寫一個 Pull Request 描述」。

```typescript
import {
  ListPromptsResultSchema,  // 提示詞清單的格式
  type PromptMessage,        // 提示詞訊息
} from '@modelcontextprotocol/sdk/types.js'
```

### 3. 資源（Resources）
可以讀取的資料來源。例如：讀取 Confluence 頁面、查看 Jira 工單。

```typescript
import { ListResourcesResultSchema } from '@modelcontextprotocol/sdk/types.js'

// 資源讀取工具
import { ReadMcpResourceTool } from
  '../../tools/ReadMcpResourceTool/ReadMcpResourceTool.js'
import { ListMcpResourcesTool } from
  '../../tools/ListMcpResourcesTool/ListMcpResourcesTool.js'
```

> **白話解釋：** 想像你插上一台多功能印表機（MCP 伺服器）：
> - **工具** = 印表機的「列印」「掃描」「影印」功能
> - **提示詞** = 印表機預設的列印範本（如信封格式、標籤格式）
> - **資源** = 印表機記憶卡裡的檔案

---

## 八、MCP 認證：裝置需要授權

有些 MCP 伺服器需要認證才能使用（就像某些 USB 裝置需要驅動程式或授權碼）。`auth.ts` 處理 MCP 伺服器的 OAuth 認證流程：

```typescript
// auth.ts - MCP OAuth 認證相關匯入
import {
  discoverAuthorizationServerMetadata,  // 探索認證伺服器資訊
  type OAuthClientProvider,             // OAuth 客戶端提供者介面
  auth as sdkAuth,                      // SDK 的認證功能
  refreshAuthorization as sdkRefreshAuthorization,  // 刷新授權
} from '@modelcontextprotocol/sdk/client/auth.js'
```

認證的 Token 會安全地儲存在系統的鑰匙圈中：

```typescript
// auth.ts - 安全儲存
import { getSecureStorage } from '../../utils/secureStorage/index.js'
import { clearKeychainCache } from
  '../../utils/secureStorage/macOsKeychainHelpers.js'
```

MCP 還支援一種進階的「跨應用程式存取」（XAA），讓不同的應用程式可以安全地共享認證：

```typescript
import { performCrossAppAccess, XaaTokenExchangeError } from './xaa.js'
import { acquireIdpIdToken, isXaaEnabled } from './xaaIdpLogin.js'
```

---

## 九、官方 MCP 註冊表

Anthropic 維護了一個官方的 MCP 伺服器註冊表，就像一個「經過認證的 USB 裝置清單」：

```typescript
// officialRegistry.ts - 從官方註冊表取得已認證的伺服器 URL
export async function prefetchOfficialMcpUrls(): Promise<void> {
  const response = await axios.get<RegistryResponse>(
    'https://api.anthropic.com/mcp-registry/v0/servers?version=latest&visibility=commercial',
    { timeout: 5000 },
  )

  const urls = new Set<string>()
  for (const entry of response.data.servers) {
    for (const remote of entry.server.remotes ?? []) {
      const normalized = normalizeUrl(remote.url)
      if (normalized) {
        urls.add(normalized)
      }
    }
  }
  officialUrls = urls
}
```

> **白話解釋：** 就像你買 USB 裝置時，會想看看有沒有「經過 USB-IF 認證」的標誌。官方註冊表列出了 Anthropic 審核過的 MCP 伺服器。

可以用 `isOfficialMcpUrl` 來檢查一個伺服器是否在官方清單中：

```typescript
// officialRegistry.ts
export function isOfficialMcpUrl(normalizedUrl: string): boolean {
  return officialUrls?.has(normalizedUrl) ?? false
  // 如果還沒載入官方清單，預設回傳 false（安全優先）
}
```

---

## 十、為什麼 MCP 重要：不用改核心就能擴充

MCP 最大的價值在於**擴充性**。

**沒有 MCP 的世界：**
想要 Claude Code 能操作 GitHub？開發團隊必須修改 Claude Code 的核心程式碼，加入 GitHub 的功能。想加 Slack？又要改。每加一個服務就要改一次核心程式碼。

**有 MCP 的世界：**
任何人都可以開發一個 MCP 伺服器，Claude Code 只需要知道如何跟 MCP 伺服器溝通就好。就像你的電腦不需要為每個 USB 裝置重新設計主機板。

```
沒有 MCP:                    有 MCP:
┌──────────┐                ┌──────────┐
│ Claude   │                │ Claude   │
│ Code     │                │ Code     │──── MCP ──── GitHub
│          │                │          │──── MCP ──── Slack
│ +GitHub  │                │（核心不變）│──── MCP ──── 資料庫
│ +Slack   │                │          │──── MCP ──── 任何服務
│ +資料庫  │                └──────────┘
│ （越來越肥）│
└──────────┘
```

---

## 十一、MCP 伺服器的連線狀態圖

```mermaid
stateDiagram-v2
    [*] --> Pending: 開始連線
    Pending --> Connected: 連線成功
    Pending --> Failed: 連線失敗
    Pending --> NeedsAuth: 需要認證
    Connected --> Failed: 斷線
    Connected --> Disabled: 使用者停用
    NeedsAuth --> Connected: 認證完成
    NeedsAuth --> Failed: 認證失敗
    Failed --> Pending: 重新連線
    Disabled --> Pending: 使用者啟用
```

---

## 本章重點回顧

| 概念 | 說明 |
|------|------|
| **MCP 是什麼** | Model Context Protocol，AI 應用程式的標準化擴充協定 |
| **USB 比喻** | MCP 就像 USB 標準，讓任何相容的服務都能「插上」Claude Code |
| **傳輸方式** | 支援 stdio、SSE、HTTP、WebSocket 等多種溝通方式 |
| **三大資源** | 工具（做事）、提示詞（範本）、資源（讀資料） |
| **連線管理** | 五種狀態：已連線、失敗、需認證、連線中、已停用 |
| **認證** | 支援 OAuth，Token 安全儲存在系統鑰匙圈 |
| **官方註冊表** | Anthropic 維護的已認證伺服器清單 |
| **核心價值** | 不修改核心程式碼就能擴充功能 |

> **一句話總結：** MCP 就是 AI 世界的 USB 標準 -- 定義了統一的溝通規格，讓任何外部服務都能安全地「插入」Claude Code，擴展它的能力，而不需要修改 Claude Code 本身。
