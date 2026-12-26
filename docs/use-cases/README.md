# Use cases

每個角色能用 myMCP 做什麼、每件事的步驟，以及出錯時會怎樣。內容寫在 [`use_cases.json`](use_cases.json)；圖可用 [draw.io](https://www.drawio.com/) 編輯 [`use_cases.drawio`](use_cases.drawio)。

![Use case diagram](use_case_diagram.png)

## 角色

| Actor | 是誰 | 做什麼 |
| --- | --- | --- |
| User | 在 Discord 使用 session 的人 | 交代工作、管理 session，並回答 session 的詢問 |
| Session | 所有 session 共同的部分 | 需要時詢問使用者是否同意、發送通知 |
| Normal Session | 一個專案的 session | 做專案的工作，並定時回報進度 |
| Manager | 管家，也是一種 session | 做電腦上的工作，並管理其他 session |

空心三角形表示 Normal Session 和 Manager 都是一種 Session，也會做 Session 的事。`<<include>>` 表示一定會用到另一個 use case。

## Use case

| ID | Use case | 說明 | 開始的角色 |
| --- | --- | --- | --- |
| [UC-MCP-001](#uc-mcp-001) | Request approval | 詢問是否同意 | Session |
| [UC-MCP-002](#uc-mcp-002) | Send notification | 發送通知 | Session |
| [UC-MCP-003](#uc-mcp-003) | Assign project work | 交代專案工作 | User |
| [UC-MCP-004](#uc-mcp-004) | Report progress | 定時回報進度 | Normal Session |
| [UC-MCP-005](#uc-mcp-005) | Assign computer work | 交代電腦上的工作 | User |
| [UC-MCP-006](#uc-mcp-006) | View session status | 查看 session 狀態 | User |
| [UC-MCP-007](#uc-mcp-007) | Update session version | 更新 session 的版本 | User |
| [UC-MCP-008](#uc-mcp-008) | Close session | 關閉 session | User |
| [UC-MCP-009](#uc-mcp-009) | Restart session | 重啟 session | User |
| [UC-MCP-010](#uc-mcp-010) | Open session | 開啟 session | User |
| [UC-MCP-011](#uc-mcp-011) | Update skills | 更新 skill | User |

### UC-MCP-001

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 詢問是否同意（Request approval） |
| Primary Actor | session（Session）；通知使用者（User） |
| Pre-Conditions |  |
| Post-Conditions | 使用者同意，session 執行這個動作。 |
| Basic Flow | 1. session 要做需要使用者同意的動作。<br>2. 系統私訊使用者，說明是哪個 session 要做什麼。<br>3. 使用者選擇同意。<br>4. 系統把答案告訴 session，session 執行這個動作。 |
| Alternative Flow | **3.a** 使用者選擇拒絕。<br>&emsp;3.a1 系統把答案告訴 session，session 不執行這個動作。<br>&emsp;3.a2 結束 use case。<br>**3.b** 回答的人不在可以同意的名單裡。<br>&emsp;3.b1 系統告訴他沒有權限，並繼續等待。<br>&emsp;3.b2 回到 Basic Flow 3。 |
| Include Use Case |  |

### UC-MCP-002

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 發送通知（Send notification） |
| Primary Actor | session（Session）；通知使用者（User） |
| Pre-Conditions |  |
| Post-Conditions | 使用者在 Discord 收到通知和附件。 |
| Basic Flow | 1. session 送出要告訴使用者的訊息和附件。<br>2. 系統加上時間和專案名稱。<br>3. 系統把通知送到這個專案的頻道。<br>4. 使用者收到通知。 |
| Alternative Flow | **1.a** 附件不存在。<br>&emsp;1.a1 系統略過這個附件。<br>&emsp;1.a2 回到 Basic Flow 2。<br>**3.a** 沒有設定要送到哪個頻道。<br>&emsp;3.a1 系統告訴 session 沒有送出。<br>&emsp;3.a2 結束 use case。 |
| Include Use Case |  |

### UC-MCP-003

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 交代專案工作（Assign project work） |
| Primary Actor | 使用者（User）；專案的 session（Normal Session）協助 |
| Pre-Conditions |  |
| Post-Conditions | 專案的工作完成，使用者在同一個頻道看到結果。 |
| Basic Flow | 1. 使用者在專案的頻道說要做什麼。<br>2. 系統確認使用者可以使用這個專案。<br>3. 系統把工作交給這個專案的 session，並標示已經收到。<br>4. session 完成工作。<br>5. 系統在同一個頻道回覆結果。 |
| Alternative Flow | **1.a** 專案的 session 是關閉的。<br>&emsp;1.a1 系統沒有回覆，工作不會開始；之後開啟也不會補做。<br>&emsp;1.a2 結束 use case。<br>**2.a** 使用者不在可以使用的名單裡。<br>&emsp;2.a1 系統忽略訊息，不回覆。<br>&emsp;2.a2 結束 use case。 |
| Include Use Case |  |

### UC-MCP-004

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 定時回報進度（Report progress） |
| Primary Actor | 專案的 session（Normal Session）；通知使用者（User） |
| Pre-Conditions |  |
| Post-Conditions | 工作期間，使用者定時收到最新的進度。 |
| Basic Flow | 1. session 開始一件長時間的工作，並寫下目前的進度。<br>2. 系統每隔一段時間把最新的進度送給使用者。<br>3. session 完成工作，停止回報。 |
| Alternative Flow | **1.a** 已經有一個進度回報在執行。<br>&emsp;1.a1 系統不開始第二個。<br>&emsp;1.a2 回到 Basic Flow 2。 |
| Include Use Case |  |

### UC-MCP-005

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 交代電腦上的工作（Assign computer work） |
| Primary Actor | 使用者（User）；管家（Manager）協助 |
| Pre-Conditions |  |
| Post-Conditions | 電腦上的工作完成，使用者在管家的頻道看到結果。 |
| Basic Flow | 1. 使用者在管家的頻道說要做什麼，例如整理檔案或關閉不用的視窗。<br>2. 系統把工作交給管家。<br>3. 管家完成工作。<br>4. 系統在同一個頻道回覆結果。 |
| Alternative Flow | **3.a** 工作會刪除、送出資料，或中斷正在用的東西。<br>&emsp;3.a1 管家說明會影響什麼，並詢問使用者。<br>&emsp;3.a2 使用者同意，回到 Basic Flow 3；不同意，結束 use case。<br>**3.b** 工作需要讀取密碼或金鑰。<br>&emsp;3.b1 管家不讀取，並告訴使用者原因。<br>&emsp;3.b2 結束 use case。 |
| Include Use Case |  |

### UC-MCP-006

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 查看 session 狀態（View session status） |
| Primary Actor | 使用者（User）；管家（Manager）協助 |
| Pre-Conditions |  |
| Post-Conditions | 使用者知道每個 session 的狀態，沒有東西改變。 |
| Basic Flow | 1. 使用者詢問現在的狀態。<br>2. 系統列出每個 session 是關閉、閒置或正在工作，以及使用的版本。 |
| Alternative Flow | **2.a** 找不到 session 的設定。<br>&emsp;2.a1 系統告訴使用者沒有設定。<br>&emsp;2.a2 結束 use case。 |
| Include Use Case |  |

### UC-MCP-007

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 更新 session 的版本（Update session version） |
| Primary Actor | 使用者（User）；管家（Manager）協助 |
| Pre-Conditions |  |
| Post-Conditions | 閒置的 session 都使用新版。 |
| Basic Flow | 1. 使用者要求更新。<br>2. 系統安裝新版。<br>3. 系統逐一重啟使用舊版的 session（[UC-MCP-009](#uc-mcp-009)）。<br>4. 系統通知使用者更新的結果。 |
| Alternative Flow | **2.a** 更新失敗。<br>&emsp;2.a1 系統保留舊版，不重啟任何 session，並通知原因。<br>&emsp;2.a2 結束 use case。<br>**3.a** session 超過等待時間還在工作。<br>&emsp;3.a1 系統不打斷它，讓它維持舊版。<br>&emsp;3.a2 回到 Basic Flow 4。 |
| Include Use Case | [UC-MCP-009](#uc-mcp-009) Restart session |

### UC-MCP-008

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 關閉 session（Close session） |
| Primary Actor | 使用者（User）；管家（Manager）協助 |
| Pre-Conditions |  |
| Post-Conditions | session 關閉，對話保留，之後可以接續。 |
| Basic Flow | 1. 使用者選擇要關閉的 session。<br>2. 系統確認它沒有在工作。<br>3. 系統保留對話，並關閉 session。<br>4. 系統回覆已經關閉。 |
| Alternative Flow | **2.a** session 本來就是關閉的。<br>&emsp;2.a1 系統告訴使用者它沒有開啟。<br>&emsp;2.a2 結束 use case。<br>**2.b** session 正在工作。<br>&emsp;2.b1 系統不關閉，並詢問使用者要不要強制關閉。<br>&emsp;2.b2 使用者同意，回到 Basic Flow 3；不同意，結束 use case。 |
| Include Use Case |  |

### UC-MCP-009

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 重啟 session（Restart session） |
| Primary Actor | 使用者（User）；管家（Manager）協助 |
| Pre-Conditions |  |
| Post-Conditions | session 重新開啟，接續原本的對話。 |
| Basic Flow | 1. 使用者選擇要重啟的 session，可以選全部。<br>2. 系統關閉 session（[UC-MCP-008](#uc-mcp-008)）。<br>3. 系統開啟 session（[UC-MCP-010](#uc-mcp-010)）。<br>4. 系統回覆結果。 |
| Alternative Flow | **2.a** session 正在工作。<br>&emsp;2.a1 系統不重啟，工作繼續。<br>&emsp;2.a2 結束 use case。<br>**3.a** session 沒有成功開啟。<br>&emsp;3.a1 系統告訴使用者哪一個沒有開啟和原因。<br>&emsp;3.a2 結束 use case。 |
| Include Use Case | [UC-MCP-008](#uc-mcp-008) Close session<br>[UC-MCP-010](#uc-mcp-010) Open session |

### UC-MCP-010

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 開啟 session（Open session） |
| Primary Actor | 使用者（User）；管家（Manager）協助 |
| Pre-Conditions |  |
| Post-Conditions | session 開啟，接續原本的對話，並收得到訊息。 |
| Basic Flow | 1. 使用者選擇要開啟的 session。<br>2. 系統開啟 session，接續原本的對話。<br>3. 系統確認它收得到訊息。<br>4. 系統回覆已經開啟。 |
| Alternative Flow | **1.a** 沒有這個 session。<br>&emsp;1.a1 系統列出可以選的 session。<br>&emsp;1.a2 回到 Basic Flow 1。<br>**2.a** session 已經開啟。<br>&emsp;2.a1 系統告訴使用者已經開啟，不開第二個。<br>&emsp;2.a2 結束 use case。<br>**2.b** 找不到原本的對話。<br>&emsp;2.b1 系統不開啟，也不自動改用新對話，並告訴使用者。<br>&emsp;2.b2 結束 use case。<br>**3.a** session 收不到訊息。<br>&emsp;3.a1 系統告訴使用者原因，session 保持開啟。<br>&emsp;3.a2 結束 use case。 |
| Include Use Case |  |

### UC-MCP-011

| 欄位 | 內容 |
| --- | --- |
| Use Case Name | 更新 skill（Update skills） |
| Primary Actor | 使用者（User）；管家（Manager）協助 |
| Pre-Conditions |  |
| Post-Conditions | 所有 session 都能使用新的 skill，不需要重啟。 |
| Basic Flow | 1. 使用者要求更新 skill。<br>2. 系統取得新的內容。<br>3. 系統讓所有 session 使用新的 skill，並更新表情。<br>4. 系統列出使用中的 skill。 |
| Alternative Flow | **2.a** 沒有新的內容。<br>&emsp;2.a1 系統告訴使用者沒有更新。<br>&emsp;2.a2 結束 use case。<br>**2.b** 本機的修改和新的內容衝突。<br>&emsp;2.b1 系統保留原本的 skill，並告訴使用者。<br>&emsp;2.b2 結束 use case。 |
| Include Use Case |  |
