<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="source_code/icons/netassist_logo_light.png" />
    <source media="(prefers-color-scheme: light)" srcset="source_code/icons/netassist_logo_dark.png" />
    <img alt="NetAssist Logo" src="source_code/icons/netassist_logo_dark.png" width="76" />
  </picture>
</p>

<h1 align="center">NetAssist Application</h1>

<p align="center">
  <b>Local AI-Assisted Cisco Lab Troubleshooter — Read-Only SSHv2 &amp; SQLite</b><br/>
  Mobile Application Development (MAPP407) — Final Project<br/>
  Al-Nahrain University &bull; College of Information Engineering &bull; Network Engineering Dept.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/SQLite-003B57?style=flat-square&logo=sqlite&logoColor=white" alt="SQLite" />
  <img src="https://img.shields.io/badge/Ollama%20REST%20API-1B365D?style=flat-square" alt="Ollama REST API" />
  <img src="https://img.shields.io/badge/Cisco%20SSHv2-073763?style=flat-square" alt="Cisco SSHv2" />
  <br/>
  <img src="https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Linux-161B22?style=flat-square" alt="Platforms" />
</p>

<p align="center">
  <a href="#overview">Overview</a> &bull;
  <a href="#architecture--diagnostic-loop">Architecture</a> &bull;
  <a href="#main-features-5-tabs">Features</a> &bull;
  <a href="#commandpolicy--live-firewall-preview">Safety Policy</a> &bull;
  <a href="#lab-case-study-hq-r1-to-hq-dsw1">Lab Case Study</a> &bull;
  <a href="#database-integration-sqlite">Database &amp; API</a> &bull;
  <a href="#beyond-course-widgets--packages">Beyond Course</a> &bull;
  <a href="#how-to-run-windows-macos-and-linux">Quick Start</a>
</p>

<p align="center">
  <img alt="NetAssist Desktop Application on Laptop" src="images/laptop_mockup.png" width="760" />
</p>

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Overview

**NetAssist** is a Flutter desktop application (Windows, macOS, and Linux) built for Cisco lab network troubleshooting. Instead of juggling separate SSH terminals, routing syntax notes, and external AI tabs, a network student asks a local **Ollama** model to diagnose router faults through read-only **Cisco SSHv2** commands while every command is checked against deterministic **SQLite** safety rules.

The workspace is organized into five tabs — <kbd>Diagnose</kbd> <kbd>Tools</kbd> <kbd>Devices</kbd> <kbd>Rules</kbd> <kbd>History</kbd> — opens in **Dark Mode** by default, and includes a live Light/Dark theme switch on both the login screen and the main toolbar.

<p align="center">
  <img alt="NetAssist Local Diagnostic Pipeline" src="images/pipeline_banner.svg" width="880" />
</p>

> [!IMPORTANT]
> **100% Local &amp; Read-Only by Design:** All LLM inference stays on `http://localhost:11434` (zero cloud APIs or committed secrets), and `CommandPolicy` enforces a strict default-deny filter before any command ever reaches TCP port 22.

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Architecture & Diagnostic Loop

When a student asks a question in <kbd>Diagnose</kbd>, NetAssist runs an automated loop (capped at `kMaxRounds = 3`) between Ollama, `CommandPolicy`, Cisco SSHv2, and SQLite:

```mermaid
sequenceDiagram
    autonumber
    participant U as Student
    participant O as Ollama REST API
    participant P as CommandPolicy
    participant R as Cisco Router (SSHv2)
    participant D as SQLite (DbHelper)

    U->>O: Prompt + saved router inventory
    loop Up to 3 rounds (kMaxRounds = 3)
        O-->>P: RUN HQ-R1: show ip interface brief
        alt Policy Allowed (allowlist match, no chaining/blocked words)
            P->>R: Execute via dartssh2 (TCP :22)
            R-->>O: Return raw Cisco IOS CLI output
            P->>D: Log executed command in history
        else Policy Denied (default-deny / chaining / blocked keyword)
            P-->>O: Return rejection reason (never sent to router)
            P->>D: Log blocked attempt in history
        end
    end
    O-->>U: Final root-cause diagnosis & manual fix
    U->>D: Save session Q&A to history table
```

<p align="center">
  <img alt="Simulated NetAssist Diagnose Terminal Session" src="images/terminal_session.svg" width="880" />
</p>

<details>
<summary><b>ASCII NOC Topology &amp; Host Routing Path</b> — Click to inspect the lab network flow</summary>

```text
+---------------------------------------------------------------------------------+
| HOST WORKSTATION (Windows / macOS / Linux)                                      |
|                                                                                 |
|   [ Flutter Desktop UI ] <----> [ Ollama REST API :11434 ]                      |
|             |                                                                   |
|             +----> [ SQLite FFI: devices | command_rules | history ]            |
|             |                                                                   |
|             +----> [ CommandPolicy (Default-Deny Read-Only Gate) ]              |
|                                       |                                         |
|                     Static Route: 10.255.255.0/24 via 10.20.30.102              |
+---------------------------------------|-----------------------------------------+
                                        |  SSHv2 (TCP :22 via dartssh2)
                                        v
+---------------------------------------------------------------------------------+
| CISCO PNETLAB MANAGEMENT SUBNET (10.255.255.0/24)                               |
|                                                                                 |
|   [ ISP-R1 .3 ] ---- [ HQ-R1 .1 ] --(e0/1 <-> e0/0)-- [ HQ-DSW1 .2 ]            |
|        |                  |                                                     |
|   [ BR1-R1 .4 ]      [ BR2-R1 .5 ]                                              |
+---------------------------------------------------------------------------------+
```

</details>

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Main Features (5 Tabs)

| Tab | Capability | Backed By |
| :--- | :--- | :--- |
| <kbd>1 &middot; Diagnose</kbd> | Switch between installed local Ollama models directly in the header via a live **`DropdownButton`** (no Settings tab needed) and send troubleshooting questions (`POST /api/chat`). When the model outputs `RUN <device>: <command>` (up to 3 rounds), NetAssist validates it via `CommandPolicy`, executes it over Cisco SSHv2 (including keyboard-interactive auth via `onUserInfoRequest`), feeds CLI output back to the model, and saves the transcript + audit log. | `OllamaApi`, `CommandPolicy`, `SshService`, SQLite `history` |
| <kbd>2 &middot; Tools</kbd> | Cross-platform **Route Guide** teaching how to inspect, add, and delete static host routes (`route print` / `route add` / `route delete` on Windows; `ip route` on Linux; `netstat -rn` / `route` on macOS) to reach `10.255.255.0/24` via `10.20.30.102`, with one-click copy and a live read-only OS route table viewer. | `dart:io` (`Process.run`, `Platform`), `Clipboard` |
| <kbd>3 &middot; Devices</kbd> | Full CRUD router inventory (`name`, `ip`, `role`, SSH credentials, `status`) with per-device and bulk TCP port 22 SSH reachability checks. | SQLite `devices`, `SshService` (`Socket.connect`) |
| <kbd>4 &middot; Rules</kbd> | Manage allowed prefixes (`show`, `ping`, `traceroute`, `dir`) and blocked keywords (`conf`, `configure`, `reload`, `erase`, `write`, `copy`, `delete`, `debug`, `clear`, `shutdown`, `redirect`, `tee`), paired with an interactive live command tester. | SQLite `command_rules`, `CommandPolicy` |
| <kbd>5 &middot; History</kbd> | View, live-search, open in a full popup dialog, and delete saved diagnostic Q&amp;A sessions and executed/blocked SSH audit logs. | SQLite `history` |

<table>
  <tr>
    <td width="50%" align="center">
      <img alt="NetAssist Diagnose Tab" src="images/app_preview.png" />
      <br/><sub><b>Diagnose Tab</b> — Dark Mode default with live Ollama model selector <code>DropdownButton</code> &amp; status chip</sub>
    </td>
    <td width="50%" align="center">
      <img alt="NetAssist Rules Tab — Read-Only Command Policy and Live Tester" src="images/app_rules.png" />
      <br/><sub><b>Rules Tab</b> — SQLite allow/block chips + live command tester</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## CommandPolicy — Live Firewall Preview

Every command proposed by Ollama passes through `CommandPolicy.check()` in [`source_code/lib/services/ssh_service.dart`](source_code/lib/services/ssh_service.dart) before opening an SSH socket. Green lines pass; red lines are rejected locally and logged:

```diff
+ [ALLOWED]  HQ-R1# show ip interface brief         // Starts with "show"
+ [ALLOWED]  HQ-R1# ping 10.255.255.2               // Starts with "ping"
+ [ALLOWED]  HQ-R1# traceroute 10.255.255.3         // Starts with "traceroute"
+ [ALLOWED]  HQ-R1# dir flash:                      // Starts with "dir"
- [DENIED]   HQ-R1# show version; reload            // Command chaining (; &) is not allowed
- [DENIED]   HQ-R1# show run | redirect tftp://x/a  // Blocked word "redirect" (pipes tokenized)
- [DENIED]   HQ-R1# configure terminal              // Blocked word "configure"
- [DENIED]   HQ-R1# enable                          // Not in allowed list (default deny)
```

<details>
<summary><b>Mini-Challenge: Can You Bypass CommandPolicy?</b> — Test 4 tricky Cisco inputs and reveal the exact verdicts</summary>

<br/>

1. **`SHOW ip route`** (uppercase prefix)
   - **Verdict:** **ALLOWED** — `CommandPolicy.check()` normalizes input with `.trim().toLowerCase()`, matches allowed prefix `"show"`, and detects no chaining or blocked tokens.
2. **`show running-config | tee flash:dump.txt`** (hiding a write command behind a Cisco pipe `|`)
   - **Verdict:** **DENIED** — Pipes are replaced with spaces (`text.replaceAll('|', ' ')`) before splitting into tokens, so `"tee"` is caught immediately as `Blocked word "tee"`.
3. **`ping 10.255.255.1 & erase startup-config`** (command injection using `&`)
   - **Verdict:** **DENIED** — Blocked at the first stage before tokenizing: `Command chaining (; &) is not allowed`.
4. **`undebug all`** (not in the blocked list, not in the allowed list)
   - **Verdict:** **DENIED** — Even if a word is not explicitly blocked, the first token must match an allowed prefix; otherwise it hits `Not in allowed list (default deny)`.

</details>

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Lab Case Study: HQ-R1 to HQ-DSW1

NetAssist is tested against the **COIE_AM Benchmark** multi-AS Cisco topology inside PNETLab (full topology files live in [`COIE_AM_Benchmark/`](COIE_AM_Benchmark/)). In this fault scenario, the transit link between `HQ-R1` (`e0/1`) and `HQ-DSW1` (`e0/0`) is shut down, and NetAssist isolates the root cause over read-only SSHv2:

<table>
  <tr>
    <td width="52%" align="center">
      <img alt="COIE_AM Benchmark Fault Topology" src="images/simple_test_topology.png" />
      <br/><sub><b>Benchmark Topology</b> — Fault injected on <code>HQ-R1 e0/1</code> &harr; <code>HQ-DSW1 e0/0</code></sub>
    </td>
    <td width="48%" align="center">
      <img alt="HQ-R1 Cisco IOS CLI Verification" src="images/simple_test_router_cli.png" />
      <br/><sub><b>Live Router CLI</b> — <code>show ip interface brief</code> confirms <code>Ethernet0/1</code> is <code>administratively down</code></sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Object-Oriented Programming & Main Classes

The Dart codebase in `source_code/lib/` is **1,335 lines across 14 files**:

| File | Main Classes | Role &amp; OOP Concepts |
| :--- | :--- | :--- |
| `main.dart` / `constant.dart` | `NetAssistApp`, theme helpers | Root `StatefulWidget` managing `ThemeMode` (`ThemeMode.dark` default + live toggle), Dark/Light `ThemeData`, and shared color/input helpers. |
| `models.dart` | `Device`, `ChatItem` | Data models encapsulating router and history records with `toMap()` and `factory fromMap()` for SQLite serialization. |
| `services/api_service.dart` | `ApiService`, `OllamaApi` | **Abstraction** (`abstract class ApiService`), **Inheritance** (`OllamaApi extends ApiService`), and **Polymorphism** (`@override checkConnection`). |
| `services/ssh_service.dart` | `SshService`, `CommandPolicy`, `PolicyResult` | **Inheritance** (`SshService extends ApiService`) and **Encapsulation** (private `_allowed` / `_blocked` lists with defensive copy getters inside `CommandPolicy`). |
| `db_helper.dart` | `DbHelper` | **Encapsulation** of the private static SQLite handle `_db`, schema initialization, default seeding, and CRUD methods for all 3 tables. |
| `widgets/reusable.dart` | `SectionCard`, `StatusChip`, `ChatBubble` | Reusable `StatelessWidget` components shared across screens. |
| `pages/*.dart` | `LoginScreen`, `HomePage`, `DiagnosePage`, `RouteGuidePage`, `DevicesPage`, `RulesPage`, `HistoryPage` | Application screens (`StatefulWidget` + `setState`). `HomePage.testService(ApiService, target)` calls `checkConnection()` polymorphically. |

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Database Integration (SQLite)

NetAssist uses a local SQLite database ([`database/netassist_database.db`](database/netassist_database.db)) managed by `DbHelper` ([`source_code/lib/db_helper.dart`](source_code/lib/db_helper.dart)) with **3 tables**:

| Table | Purpose | Operations |
| :--- | :--- | :--- |
| `devices` | Saved routers (`name`, `ip`, `role`, SSH credentials, `status`) | Insert, Select, Update, Delete |
| `command_rules` | Allowed prefixes and blocked keywords for `CommandPolicy` | Insert, Select, Delete |
| `history` | Saved Diagnose Q&amp;A items and executed/blocked SSH audit logs | Insert, Select, Delete |

<p align="center">
  <img alt="NetAssist SQLite Schema" src="database/sql_schema_diagram.png" width="820" />
</p>

## Real API Integration

NetAssist communicates with the **Ollama REST API** over HTTP using `package:http` and `dart:convert` (`jsonEncode` / `jsonDecode`):

- `GET http://localhost:11434/api/tags` — Checks whether Ollama is online and loads all installed local models into the Diagnose tab's model selector dropdown (`getModels()`).
- `POST http://localhost:11434/api/chat` — Sends the system prompt, saved lab router inventory, conversation context, and SSH command outputs with `'temperature': 0.1` for reliable `RUN <device>: <command>` formatting, then parses the JSON reply.

> [!NOTE]
> **Security Note:** Ollama runs locally (`localhost:11434`), and no private credentials or `.env` secrets are committed to this repository. The login screen uses a local demo account (<kbd>admin</kbd> / <kbd>admin123</kbd>).

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Beyond-Course Widgets & Packages

NetAssist builds its core layout, navigation, theming, and REST API calls (`package:http` and `dart:convert`) on concepts covered in **MAPP407**, then extends them with additional desktop widgets, packages, and OS APIs needed for local SQLite, SSHv2, and interactive network diagnostics.

<details>
<summary><b>Flutter Widgets NOT Covered in the Course</b> — 10 additional desktop/UX widgets</summary>

<br/>

| Widget | Where Used | Explanation |
| :--- | :--- | :--- |
| `DefaultTabController`, `TabBar` &amp; `TabBarView` | `pages/home_page.dart` | Manages the 5-tab desktop workspace (`Diagnose`, `Tools`, `Devices`, `Rules`, `History`) inside `AppBar.bottom` and swaps each tab's view seamlessly. |
| `SelectableText` | `widgets/reusable.dart` (`ChatBubble`), `pages/route_guide_page.dart` | Allows highlighting and copying AI responses, Cisco CLI outputs, generated route commands, and live OS routing tables. |
| `AlertDialog` | `pages/devices_page.dart`, `pages/history_page.dart` | Modal popup dialogs (via `showDialog`) for Add/Edit router forms and full-width inspection of saved diagnostic chats and SSH logs. |
| `ChoiceChip` &amp; `Chip` | `pages/route_guide_page.dart` (`ChoiceChip`), `pages/rules_page.dart` (`Chip`) | `ChoiceChip` switches between Windows, Linux, and macOS route syntax; `Chip` renders removable Allowed/Blocked rule tags (`onDeleted`). |
| `Wrap` | `pages/rules_page.dart` | Automatically wraps variable numbers of Allowed and Blocked rule `Chip` widgets across multiple lines with clean spacing. |
| `OutlinedButton` | `pages/login_screen.dart`, `pages/devices_page.dart` | Bordered secondary button style (`OutlinedButton.icon`) for the Login theme switch and `Check all (port 22)`. |
| `CircleAvatar` | `pages/devices_page.dart` | Circular themed badge housing the router icon in each device `ListTile`. |
| `SingleChildScrollView` | `login_screen.dart`, `route_guide_page.dart`, `history_page.dart` | Enables vertical scrolling for the login card on compact screens, long `route print` outputs, and lengthy saved chats inside `AlertDialog`. |
| `Align` | `widgets/reusable.dart` (`ChatBubble`) | Right-aligns user prompts (`Alignment.centerRight`) to visually separate questions from assistant answers and CLI blocks. |
| `AutomaticKeepAliveClientMixin` | `pages/diagnose_page.dart` | Preserves the active Diagnose conversation and loaded Ollama model state in memory when switching across tabs in `TabBarView`. |

</details>

<details>
<summary><b>External Packages &amp; Desktop APIs NOT Covered in the Course</b> — 6 desktop &amp; networking packages</summary>

<br/>

| Package / API | Where Used | Purpose |
| :--- | :--- | :--- |
| `sqflite_common_ffi` | `db_helper.dart` | Enables native SQLite storage (`netassist_database.db` and in-memory test databases) on Windows, macOS, and Linux desktops. |
| `path` | `db_helper.dart` | Builds OS-independent filesystem paths (`join(...)`) when locating `database/netassist_database.db`. |
| `dartssh2` | `services/ssh_service.dart` | Connects to Cisco IOS routers over SSHv2 (TCP port 22) with password and keyboard-interactive authentication (`onUserInfoRequest`) plus Cisco-compatible KEX, hostkey, cipher, and MAC algorithms to run read-only commands. |
| `icons_launcher` *(dev only)* | `pubspec.yaml` | Development-only tool that generates native Windows, macOS, and Linux application icons from `icons/netassist_logo_light.png`. |
| `dart:io` (`Process.run`, `Socket`, `Platform`) | `pages/route_guide_page.dart`, `services/ssh_service.dart` | Runs read-only OS routing commands (`route print -4`, `ip route show`, `netstat -rn`), probes SSH TCP port 22 via `Socket.connect`, and detects the host OS via `Platform`. |
| `Clipboard` (`package:flutter/services.dart`) | `pages/route_guide_page.dart` | Copies generated Windows, Linux, and macOS static route commands to the system clipboard with one click (`Clipboard.setData`). |

</details>

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## Advantages & Disadvantages

| Advantages | Disadvantages |
| :--- | :--- |
| **100% Local &amp; Private AI (Ollama)**: All prompts and Cisco router outputs stay on `localhost:11434` with zero cloud dependency or paid API keys. | **Desktop-Only Target**: Uses desktop SQLite FFI and multi-pane layouts for Windows, macOS, and Linux rather than iOS/Android mobile SSH workflows. |
| **Deterministic Read-Only `CommandPolicy`**: Every AI-requested command is checked offline against SQLite allow/block rules, chaining filters (`;`, `&`, `\n`), and default-deny logic before SSH execution. | **Local Hardware Overhead**: Running Ollama models locally requires sufficient host RAM and CPU/GPU capacity; smaller models can be slower or less accurate on complex topologies. |
| **Offline 3-Table SQLite Persistence**: Routers (`devices`), safety rules (`command_rules`), and AI/SSH logs (`history`) persist locally in `database/netassist_database.db` with full CRUD support. | **Elevated Privileges Needed for Route Changes**: Inspecting the live route table works inside the app, but adding or deleting static host routes still requires running an Admin (Windows) or `sudo` (Linux/macOS) shell outside NetAssist. |
| **Built-In Cross-Platform Route Guide &amp; Live Table**: Generates ready-to-copy Windows, Linux, and macOS static route commands and runs a live read-only `route print` / `ip route` / `netstat -rn` check inside the Tools tab. | **Basic Lab Credential Storage**: Router SSH credentials are saved in local SQLite for lab convenience without OS hardware keychain encryption, and authentication uses a local demo login (`admin` / `admin123`). |
| **Clean 14-File OOP Architecture &amp; Dual Theme**: Compact codebase (**1,335 lines across 14 files**) demonstrating OOP principles, Dark Mode default with live Light/Dark switching, and **5 / 5** passing automated tests. | **Read-Only &amp; 3-Round Diagnostic Cap**: The Diagnose loop is capped at 3 rounds (`kMaxRounds = 3`) and intentionally blocks configuration commands, so recommended fixes must be reviewed and applied manually. |

<p align="center">
  <img src="images/section_divider.svg" alt="" width="880" />
</p>

## How to Run (Windows, macOS, and Linux)

1. Make sure **Flutter SDK** (`>= 3.5`) is installed with desktop support enabled.
2. Start Ollama locally and pull at least one model:
   ```bash
   ollama serve
   ollama pull llama3.2
   ```
3. Run the automated test suite (**5 / 5** passing test cases) and launch the desktop app from `source_code/`:
   ```bash
   cd source_code
   flutter pub get
   flutter test
   flutter run -d windows   # or: -d macos / -d linux
   ```
4. Sign in with the local demo account: <kbd>admin</kbd> / <kbd>admin123</kbd>.

> [!TIP]
> If your laptop cannot reach the Cisco lab management subnet (`10.255.255.0/24`), open the <kbd>Tools</kbd> tab right after logging in to copy the exact static route command for your OS and verify reachability in the live routing table viewer.
