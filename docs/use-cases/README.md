# Use cases

What each actor can do with myDcMcpHub, the steps of each use case, and what happens when something goes wrong. The content is kept in [`use_cases.json`](use_cases.json); the diagram can be edited with [draw.io](https://www.drawio.com/) in [`use_cases.drawio`](use_cases.drawio).

![Use case diagram](use_case_diagram.png)

## Actors

| Actor | Who | What they do |
| --- | --- | --- |
| User | The person who uses the sessions in Discord | Assigns work, manages sessions and answers their questions |
| Session | What all sessions have in common | Asks the user for approval when needed and sends notifications |
| Normal Session | The session of one project | Does the project's work and reports progress regularly |
| Manager | The butler, which is also a session | Does work on the computer and manages the other sessions |

The hollow triangle means that Normal Session and Manager are both kinds of Session and can also do what a Session does. `<<include>>` means that another use case is always used.

## List of use cases

| ID | Use case | Description | Started by |
| --- | --- | --- | --- |
| [UC-MCP-001](#uc-mcp-001) | Request approval | Ask the user to approve an action | Session |
| [UC-MCP-002](#uc-mcp-002) | Send notification | Send a notification to the user | Session |
| [UC-MCP-003](#uc-mcp-003) | Assign project work | Give a project session work to do | User |
| [UC-MCP-004](#uc-mcp-004) | Report progress | Report progress at regular intervals | Normal Session |
| [UC-MCP-005](#uc-mcp-005) | Assign computer work | Give the butler work to do on the computer | User |
| [UC-MCP-006](#uc-mcp-006) | View session status | See the status of every session | User |
| [UC-MCP-007](#uc-mcp-007) | Update session version | Update the version that the sessions use | User |
| [UC-MCP-008](#uc-mcp-008) | Close session | Close a session and keep its conversation | User |
| [UC-MCP-009](#uc-mcp-009) | Restart session | Close a session and open it again | User |
| [UC-MCP-010](#uc-mcp-010) | Open session | Open a session and continue its conversation | User |
| [UC-MCP-011](#uc-mcp-011) | Update skills | Update the skills that all sessions use | User |

### UC-MCP-001

| Field | Content |
| --- | --- |
| Use Case Name | Request approval |
| Primary Actor | Session; notifies User |
| Pre-Conditions |  |
| Post-Conditions | The user has approved and the session has performed the action. |
| Basic Flow | 1. The session wants to perform an action that needs the user's approval.<br>2. The system sends the user a direct message that says which session wants to do what.<br>3. The user chooses to allow it.<br>4. The system passes the answer to the session, and the session performs the action. |
| Alternative Flow | **3.a** The user chooses to deny it.<br>&emsp;3.a1 The system passes the answer to the session, and the session does not perform the action.<br>&emsp;3.a2 The use case ends.<br>**3.b** The person who answers is not on the list of people who may approve.<br>&emsp;3.b1 The system tells them that they are not authorized and keeps waiting.<br>&emsp;3.b2 Return to Basic Flow 3. |
| Include Use Case |  |

### UC-MCP-002

| Field | Content |
| --- | --- |
| Use Case Name | Send notification |
| Primary Actor | Session; notifies User |
| Pre-Conditions |  |
| Post-Conditions | The user has received the notification and attachments in Discord. |
| Basic Flow | 1. The session submits a message and attachments for the user.<br>2. The system adds the time and the project name.<br>3. The system sends the notification to the project's channel.<br>4. The user receives the notification. |
| Alternative Flow | **1.a** An attachment does not exist.<br>&emsp;1.a1 The system skips the attachment.<br>&emsp;1.a2 Return to Basic Flow 2.<br>**3.a** No channel is set for the notification.<br>&emsp;3.a1 The system tells the session that the notification was not sent.<br>&emsp;3.a2 The use case ends. |
| Include Use Case |  |

### UC-MCP-003

| Field | Content |
| --- | --- |
| Use Case Name | Assign project work |
| Primary Actor | User; supported by Normal Session |
| Pre-Conditions |  |
| Post-Conditions | The project work is done and the user sees the result in the same channel. |
| Basic Flow | 1. The user says what to do in the project's channel.<br>2. The system confirms that the user may use the project.<br>3. The system passes the work to the project's session and marks the message as received.<br>4. The session completes the work.<br>5. The system replies with the result in the same channel. |
| Alternative Flow | **1.a** The project's session is closed.<br>&emsp;1.a1 The system does not reply and the work does not start, even if the session is opened later.<br>&emsp;1.a2 The use case ends.<br>**2.a** The user is not on the list of allowed users.<br>&emsp;2.a1 The system ignores the message and does not reply.<br>&emsp;2.a2 The use case ends. |
| Include Use Case |  |

### UC-MCP-004

| Field | Content |
| --- | --- |
| Use Case Name | Report progress |
| Primary Actor | Normal Session; notifies User |
| Pre-Conditions |  |
| Post-Conditions | The user has received the latest progress at regular intervals during the work. |
| Basic Flow | 1. The session starts a long task and writes down the current progress.<br>2. The system sends the latest progress to the user at regular intervals.<br>3. The session completes the work and stops reporting. |
| Alternative Flow | **1.a** A progress report is already running.<br>&emsp;1.a1 The system does not start a second one.<br>&emsp;1.a2 Return to Basic Flow 2. |
| Include Use Case |  |

### UC-MCP-005

| Field | Content |
| --- | --- |
| Use Case Name | Assign computer work |
| Primary Actor | User; supported by Manager |
| Pre-Conditions |  |
| Post-Conditions | The work on the computer is done and the user sees the result in the butler's channel. |
| Basic Flow | 1. The user says what to do in the butler's channel, for example organize files or close unused windows.<br>2. The system passes the work to the butler.<br>3. The butler completes the work.<br>4. The system replies with the result in the same channel. |
| Alternative Flow | **3.a** The work would delete something, send data out, or interrupt something in use.<br>&emsp;3.a1 The butler explains what would be affected and asks the user.<br>&emsp;3.a2 If the user agrees, return to Basic Flow 3; otherwise, the use case ends.<br>**3.b** The work requires reading a password or key.<br>&emsp;3.b1 The butler does not read it and tells the user why.<br>&emsp;3.b2 The use case ends. |
| Include Use Case |  |

### UC-MCP-006

| Field | Content |
| --- | --- |
| Use Case Name | View session status |
| Primary Actor | User; supported by Manager |
| Pre-Conditions |  |
| Post-Conditions | The user knows the status of every session, and nothing has changed. |
| Basic Flow | 1. The user asks for the current status.<br>2. The system lists whether each session is closed, idle or working, and the version it uses. |
| Alternative Flow | **2.a** The session settings are not found.<br>&emsp;2.a1 The system tells the user that there are no settings.<br>&emsp;2.a2 The use case ends. |
| Include Use Case |  |

### UC-MCP-007

| Field | Content |
| --- | --- |
| Use Case Name | Update session version |
| Primary Actor | User; supported by Manager |
| Pre-Conditions |  |
| Post-Conditions | All idle sessions use the new version. |
| Basic Flow | 1. The user asks for an update.<br>2. The system installs the new version.<br>3. The system restarts the sessions that use the old version one by one ([UC-MCP-009](#uc-mcp-009)).<br>4. The system notifies the user of the result. |
| Alternative Flow | **2.a** The update fails.<br>&emsp;2.a1 The system keeps the old version, restarts no session, and reports the reason.<br>&emsp;2.a2 The use case ends.<br>**3.a** A session is still working after the waiting time.<br>&emsp;3.a1 The system does not interrupt it and lets it keep the old version.<br>&emsp;3.a2 Return to Basic Flow 4. |
| Include Use Case | [UC-MCP-009](#uc-mcp-009) Restart session |

### UC-MCP-008

| Field | Content |
| --- | --- |
| Use Case Name | Close session |
| Primary Actor | User; supported by Manager |
| Pre-Conditions |  |
| Post-Conditions | The session is closed, and its conversation is kept and can be continued later. |
| Basic Flow | 1. The user chooses the session to close.<br>2. The system confirms that it is not working.<br>3. The system keeps the conversation and closes the session.<br>4. The system replies that the session is closed. |
| Alternative Flow | **2.a** The session is already closed.<br>&emsp;2.a1 The system tells the user that it is not open.<br>&emsp;2.a2 The use case ends.<br>**2.b** The session is working.<br>&emsp;2.b1 The system does not close it and asks the user whether to force it to close.<br>&emsp;2.b2 If the user agrees, return to Basic Flow 3; otherwise, the use case ends. |
| Include Use Case |  |

### UC-MCP-009

| Field | Content |
| --- | --- |
| Use Case Name | Restart session |
| Primary Actor | User; supported by Manager |
| Pre-Conditions |  |
| Post-Conditions | The session is open again and continues its conversation. |
| Basic Flow | 1. The user chooses the session to restart, or all sessions.<br>2. The system closes the session ([UC-MCP-008](#uc-mcp-008)).<br>3. The system opens the session ([UC-MCP-010](#uc-mcp-010)).<br>4. The system replies with the result. |
| Alternative Flow | **2.a** The session is working.<br>&emsp;2.a1 The system does not restart it, and the work continues.<br>&emsp;2.a2 The use case ends.<br>**3.a** The session does not open successfully.<br>&emsp;3.a1 The system tells the user which session did not open and why.<br>&emsp;3.a2 The use case ends. |
| Include Use Case | [UC-MCP-008](#uc-mcp-008) Close session<br>[UC-MCP-010](#uc-mcp-010) Open session |

### UC-MCP-010

| Field | Content |
| --- | --- |
| Use Case Name | Open session |
| Primary Actor | User; supported by Manager |
| Pre-Conditions |  |
| Post-Conditions | The session is open, continues its conversation and can receive messages. |
| Basic Flow | 1. The user chooses the session to open.<br>2. The system opens the session and continues its conversation.<br>3. The system confirms that it can receive messages.<br>4. The system replies that the session is open. |
| Alternative Flow | **1.a** There is no such session.<br>&emsp;1.a1 The system lists the available sessions.<br>&emsp;1.a2 Return to Basic Flow 1.<br>**2.a** The session is already open.<br>&emsp;2.a1 The system tells the user that it is already open and does not open a second one.<br>&emsp;2.a2 The use case ends.<br>**2.b** The original conversation is not found.<br>&emsp;2.b1 The system does not open the session or switch to a new conversation by itself, and tells the user.<br>&emsp;2.b2 The use case ends.<br>**3.a** The session cannot receive messages.<br>&emsp;3.a1 The system tells the user why, and the session stays open.<br>&emsp;3.a2 The use case ends. |
| Include Use Case |  |

### UC-MCP-011

| Field | Content |
| --- | --- |
| Use Case Name | Update skills |
| Primary Actor | User; supported by Manager |
| Pre-Conditions |  |
| Post-Conditions | All sessions can use the new skills without a restart. |
| Basic Flow | 1. The user asks to update the skills.<br>2. The system gets the new content.<br>3. The system makes the new skills available to all sessions and updates the emojis.<br>4. The system lists the skills in use. |
| Alternative Flow | **2.a** There is no new content.<br>&emsp;2.a1 The system tells the user that there is no update.<br>&emsp;2.a2 The use case ends.<br>**2.b** Local changes conflict with the new content.<br>&emsp;2.b1 The system keeps the original skills and tells the user.<br>&emsp;2.b2 The use case ends. |
| Include Use Case |  |
