# 終端機 UI 框架：用 React 在文字世界蓋房子

## 讀完這篇你會知道

- 什麼是 Ink 框架，以及為什麼 Claude Code 選擇它
- 傳統終端機輸出與 React 式終端機 UI 的差別
- Ink 如何把 React 元件「畫」成終端機上的文字
- 元件在終端機環境中的生命週期運作方式
- 為什麼用 React 來做命令列工具是聰明的選擇

---

## 類比時間：用樂高積木排報紙版面，但全是文字

想像你在做一份報紙。傳統做法是拿一張白紙，從上到下一行一行寫，寫完就印出去，想改就得整張重寫。

但如果你用樂高積木呢？每個積木是一個「區塊」——標題區塊、文章區塊、廣告區塊。你可以隨意組合、替換，改一個區塊不影響其他的。

Ink 框架就是讓你用「樂高積木」的方式，在終端機（那個黑底白字的視窗）裡蓋出漂亮的介面。每個積木就是一個 React 元件。

---

## 傳統終端機輸出 vs React 式終端機 UI

### 傳統做法：像打字機

傳統的命令列程式就像打字機——`console.log("Hello")` 印一行，再 `console.log("World")` 印下一行。文字一旦印出去就固定了，想更新畫面只能清空螢幕重來。

### React 式做法：像電子看板

Ink 框架讓終端機變成電子看板——你宣告「這裡要顯示 A，那裡要顯示 B」，當資料改變時，框架自動幫你算出哪些地方需要更新，只重新畫那些部分。

---

## Ink 框架的核心架構

Claude Code 的入口檔案 `src/ink.ts` 是整個 UI 系統的大門。讓我們看看它做了什麼：

```typescript
// src/ink.ts — UI 系統的入口

// 引入 React 和 ThemeProvider（主題提供者）
import { createElement, type ReactNode } from 'react'
import { ThemeProvider } from './components/design-system/ThemeProvider.js'

// 所有畫面都用 ThemeProvider 包起來，確保顏色主題一致
// 就像報紙有統一的字體和配色規範
function withTheme(node: ReactNode): ReactNode {
  return createElement(ThemeProvider, null, node)
}

// render 函式：把 React 元件「畫」到終端機上
export async function render(
  node: ReactNode,
  options?: NodeJS.WriteStream | RenderOptions,
): Promise<Instance> {
  return inkRender(withTheme(node), options)
}
```

這段程式碼告訴我們：每次畫面要顯示時，都先用 `ThemeProvider` 包裹，就像每篇報紙文章都要套用統一的排版規則。

---

## 虛擬 DOM：終端機裡的隱形藍圖

### 什麼是虛擬 DOM？

如果你要裝修房間，不會直接在牆上亂敲——你會先畫一張設計圖，確認好了再動工。虛擬 DOM 就是這張設計圖。

Ink 框架在記憶體中維護一棵「DOM 樹」（Document Object Model，文件物件模型），跟網頁瀏覽器很像，但節點類型完全不同：

```typescript
// src/ink/dom.ts — 終端機版的 DOM 節點類型

// 這些是終端機裡的「HTML 標籤」
export type ElementNames =
  | 'ink-root'          // 根節點，像 <html>
  | 'ink-box'           // 容器，像 <div>
  | 'ink-text'          // 文字，像 <span>
  | 'ink-virtual-text'  // 虛擬文字（不直接顯示）
  | 'ink-link'          // 連結
  | 'ink-progress'      // 進度條
  | 'ink-raw-ansi'      // 原始 ANSI 跳脫碼

// 每個 DOM 節點長這樣
export type DOMElement = {
  nodeName: ElementNames      // 節點名稱
  attributes: Record<string, DOMNodeAttribute>  // 屬性
  childNodes: DOMNode[]       // 子節點
  dirty: boolean              // 是否需要重新繪製
  scrollTop?: number          // 捲動位置
  // ...
}
```

就像網頁有 `<div>`、`<span>`、`<a>`，終端機 UI 有 `ink-box`、`ink-text`、`ink-link`。

---

## 調和器（Reconciler）：找出差異的偵探

React 最厲害的地方就是「調和器」——它比較新舊兩棵虛擬 DOM 樹，找出哪些地方變了，只更新那些地方。

```typescript
// src/ink/reconciler.ts — 調和器的核心

import createReconciler from 'react-reconciler'

// diff 函式：比較前後兩個物件的差異
const diff = (before: AnyObject, after: AnyObject): AnyObject | undefined => {
  if (before === after) {
    return  // 完全一樣，不用更新
  }

  const changed: AnyObject = {}
  let isChanged = false

  for (const key of Object.keys(before)) {
    const isDeleted = after ? !Object.hasOwn(after, key) : true
    if (isDeleted) {
      changed[key] = undefined
      isChanged = true
    }
  }
  // ...
}
```

想像你有兩份文件，偵探逐行比對，把不一樣的地方標出來。調和器就是這位偵探——它確保只有真正改變的部分才會重新繪製。

---

## 渲染流程：從元件到螢幕上的文字

```
┌─────────────────────────────────────────────────┐
│           Ink 渲染流程（像工廠的生產線）            │
├─────────────────────────────────────────────────┤
│                                                 │
│  1. React 元件                                  │
│     ├─ <Box>、<Text> 等元件                     │
│     └─ 描述「我想要什麼樣的畫面」                  │
│            │                                    │
│            ▼                                    │
│  2. 虛擬 DOM 樹                                 │
│     ├─ ink-root → ink-box → ink-text            │
│     └─ 記憶體中的藍圖                            │
│            │                                    │
│            ▼                                    │
│  3. Yoga 佈局引擎                                │
│     ├─ 計算每個元素的位置和大小                    │
│     └─ 用 Flexbox 排版（跟 CSS 一樣）            │
│            │                                    │
│            ▼                                    │
│  4. 渲染到 Output                               │
│     ├─ 把佈局結果轉成「字元矩陣」                  │
│     └─ 每個格子放一個字元 + 樣式                   │
│            │                                    │
│            ▼                                    │
│  5. 差異比較 + 寫入終端機                         │
│     ├─ 比較新舊畫面，只更新變化的部分               │
│     └─ 用 ANSI 跳脫碼控制顏色和位置               │
│                                                 │
└─────────────────────────────────────────────────┘
```

### 渲染器的實際運作

```typescript
// src/ink/renderer.ts — 渲染器

export default function createRenderer(
  node: DOMElement,
  stylePool: StylePool,
): Renderer {
  let output: Output | undefined
  return options => {
    const { frontFrame, backFrame, isTTY, terminalWidth, terminalRows } =
      options

    // 檢查 Yoga 佈局引擎是否已計算完畢
    const computedHeight = node.yogaNode?.getComputedHeight()
    const computedWidth = node.yogaNode?.getComputedWidth()

    // 如果尺寸無效（可能還沒算好），回傳空畫面
    if (!node.yogaNode || hasInvalidHeight || hasInvalidWidth) {
      return { screen: createScreen(terminalWidth, 0, ...), ... }
    }
    // ... 把 DOM 樹渲染到螢幕緩衝區
  }
}
```

渲染器使用「雙緩衝」技術——前緩衝區（frontFrame）是目前螢幕上顯示的，後緩衝區（backFrame）是正在準備的新畫面。畫好之後才切換，避免閃爍。

---

## Ink 類別：整個引擎的總控室

`src/ink/ink.tsx` 中的 `Ink` 類別是整個 UI 引擎的心臟：

```typescript
// src/ink/ink.tsx — UI 引擎的心臟

export default class Ink {
  private readonly terminal: Terminal     // 終端機介面
  private scheduleRender: () => void      // 排程下一次渲染
  private isUnmounted = false             // 是否已卸載
  private readonly container: FiberRoot   // React 纖維根節點
  private rootNode: dom.DOMElement        // DOM 根節點
  readonly focusManager: FocusManager     // 焦點管理器
  private renderer: Renderer             // 渲染器
  private frontFrame: Frame              // 前緩衝區（正在顯示的）
  private backFrame: Frame               // 後緩衝區（正在準備的）
  private terminalColumns: number        // 終端機寬度（字元數）
  private terminalRows: number           // 終端機高度（行數）
  // ...
}
```

這個類別管理了所有關鍵元件：終端機的寬高、前後緩衝區、焦點系統、渲染排程。就像報社的總編輯，統籌所有部門的工作。

---

## 為什麼選 React 來做 CLI？

你可能覺得奇怪——React 不是拿來做網頁的嗎？為什麼要在終端機裡用？

### 原因一：可重用的元件

Claude Code 有大量的 UI 元素：權限對話框、程式碼高亮、差異比較、載入動畫......如果每個都從頭寫，程式碼會變得很混亂。React 的元件系統讓這些 UI 區塊可以像樂高一樣組合。

### 原因二：自動狀態管理

當 AI 正在回應、使用者按了按鍵、權限需要確認——這些「狀態變化」會同時發生。React 的狀態管理系統自動處理這些複雜的互動，不需要手動追蹤。

### 原因三：宣告式 UI

你只需要描述「畫面應該長什麼樣」，不需要一步步指揮「先清除這行，再在第 3 列印出這個字」。框架自動幫你處理。

### App 元件：最上層的包裝

```typescript
// src/components/App.tsx — 應用程式的最外層

export function App({
  getFpsMetrics,    // FPS 效能指標
  stats,            // 統計資料
  initialState,     // 初始狀態
  children,         // 子元件（實際的 UI 內容）
}: Props): React.ReactNode {
  return (
    <FpsMetricsProvider getFpsMetrics={getFpsMetrics}>
      <StatsProvider store={stats}>
        <AppStateProvider
          initialState={initialState}
          onChangeAppState={onChangeAppState}
        >
          {children}
        </AppStateProvider>
      </StatsProvider>
    </FpsMetricsProvider>
  )
}
```

App 元件像俄羅斯娃娃一樣，一層包一層：最外層是效能監控，中間是統計資料，最內層是應用程式狀態。所有子元件都能存取這些資訊。

---

## 效能最佳化：讓終端機跑得飛快

Ink 框架內建了許多效能最佳化技術：

| 技術 | 說明 | 類比 |
|------|------|------|
| 雙緩衝 | 在背景準備新畫面，準備好才切換 | 舞台換景時先在幕後準備 |
| 差異渲染 | 只更新改變的部分 | 只重印報紙的錯字，不重印整版 |
| 字元快取 | 重複出現的文字只計算一次樣式 | 常用印章刻好就重複蓋 |
| 節流控制 | 限制每秒渲染次數，避免浪費 | 電子看板每秒只更新固定次數 |

```typescript
// 渲染間隔常數
import { FRAME_INTERVAL_MS } from './constants.js'
// 通常設為 ~50ms（約 20 FPS），對終端機來說足夠流暢
```

---

## 本章重點回顧

1. **Ink 是什麼**：一個讓你用 React 元件來建構終端機 UI 的框架，Claude Code 的整個介面都建立在它之上。

2. **虛擬 DOM**：Ink 在記憶體中維護一棵 DOM 樹（用 `ink-box`、`ink-text` 等節點），就像網頁的 DOM 但用於終端機。

3. **渲染流程**：元件 → 虛擬 DOM → Yoga 佈局計算 → 字元矩陣 → 差異比較 → 寫入終端機。

4. **調和器**：比較新舊虛擬 DOM 樹，只更新變化的部分，這是效能的關鍵。

5. **雙緩衝**：前後兩個畫面緩衝區交替使用，避免畫面閃爍。

6. **為什麼用 React**：可重用元件、自動狀態管理、宣告式 UI——這些優勢在終端機環境中同樣有價值。

7. **效能最佳化**：字元快取、節流控制、差異渲染——多種技術確保即使在文字模式下也能流暢運作。
