# BayzUI - Translator (`BayzUI-Translator`)

## CurseForge

- **Project ID / 프로젝트 ID:** `1733319`
- **Project page / 프로젝트 페이지:** [BayzUI-Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator)

**[한국어](#한국어) · [English](#english)**

WoW Forever (`Interface: 16001`) · `/bztr`

---

## 한국어

### 개요

외국어 채팅 앞뒤에 **언어 태그와 대략적인 뜻**을 바로 붙여 주는 실시간 사전 번역 애드온입니다. 인터넷 번역을 쓰지 않고, 애드온에 들어 있는 **30,521개 와우 용어·은어·약어 사전**(던전, 직업, 아이템, 모집·거래 표현 등)으로 단어 단위로 풀어 줍니다. 내 문장을 외국어로 바꿔 보내거나 채팅 이름에서 캐릭터 정보를 확인할 수 있습니다.

- 결과 언어: 한국어, English, Deutsch, Français, Español, Русский, 简体中文, 繁體中文, 日本語 (+ 자동)
- 원문 언어: 한국어, 영어, 중국어, 일본어, 러시아어, 스페인어, 독일어, 프랑스어
- 사전 번역이라 문장 전체를 매끄럽게 번역하지는 않습니다. **“무슨 뜻인지 감을 잡는” 용도**로 쓰세요.

![BayzUI - Translator 화면 안내](docs/images/ui_ko.png)

![BayzUI - Translator 설정창](docs/images/settings_ko.png)

### 설치

1. `BayzUI-Translator` 폴더를 `Interface/AddOns/` 폴더에 넣습니다.
2. 캐릭터 선택 화면의 **애드온** 목록에서 켭니다.
3. 접속하면 바로 동작합니다. 설정은 `/bztr`, 미니맵 버튼 왼쪽 클릭, 또는 게임 설정의 **애드온 → BayzUI - Translator**에서 엽니다.

### 기능 상세

| 번호 | 기능 | 설명 |
|---|---|---|
| ① | 메시지 뒤 풀이 | 외국어 채팅 앞에 언어 태그(`[EN]` `[中]` `[RU]` `[日]` `[ES]` …)를 붙이고, 뒤에 **초록색 괄호**로 대략적인 뜻을 붙입니다. 결과 언어가 한국어일 때 중국어·일본어 채팅의 뜻은 한자가 섞이지 않도록 **아래 줄(`↳`)에 따로** 보여 줍니다. 사전에서 찾은 비율이 **최소 풀이 비율**(기본 40%)보다 낮으면 뜻을 붙이지 않고 태그만 붙입니다. |
| ② | 마우스오버 단어장 | 태그(또는 메시지 전체)에 마우스를 올리면 원문, 대략적인 뜻, **찾은 표현** 목록이 툴팁으로 나옵니다. 한국어로 볼 때는 현재 인식률과 기준, 뜻이 붙었는지 여부도 함께 보여 줍니다. |
| ③ | 미니맵 버튼 | 왼쪽 클릭: 설정창 / 오른쪽 클릭: 미등록 표현 목록 / 드래그: 위치 이동 |
| ④ | 외국어로 보내기 | `/bztr en 개당 30골드 팝니다`처럼 쓰면 사전으로 바꾼 문장이 **채팅 입력창**에 들어갑니다. 내용을 확인한 뒤 Enter로 보냅니다. 바꾸지 못한 부분은 채팅창에 따로 알려 줍니다. |
| ⑥ | 캐릭터 정보 | 채팅창의 캐릭터 이름을 **Shift + 왼쪽 클릭**하면 게임 기본 /who 조회가 실행되고, 그 결과의 레벨·종족·직업·길드·지역을 이름 툴팁에 보여 줍니다(최대 2초 대기). 파티·공격대원, 대상, 길드원은 조회 없이 바로 보여 줍니다. |

#### 그 밖의 기능

- **숫자·모집 표현 해석**: `30g`, `1.5k`, `lvl40`, `lf2m`, `8pm`, `4=1`(4명 있음, 1명 구함), 한/영 자판 실수, `invvvvv` 같은 늘어진 철자도 알아듣습니다.
- **미등록 표현 수집**: 사전에 없는 외국어 채팅 예문(`/bztr 미등록`)을 모아 복사창으로 보여 줍니다. 한글이 들어간 글, 괄호 안 이름(길드·아이템), 자판 두드리기는 빼고 모읍니다.
- **미번역 툴팁 문장 수집**: 아이템·주문 등의 미번역 문장을 모아 설정창의 **수집 문장**에서 볼 수 있습니다.
- **사전 키우기에 참여**: 표현이 20개 넘게 모이면 채팅창에 한 번 안내가 나옵니다. **[목록 복사]**를 눌러 Ctrl+C로 복사한 뒤 **[애드온 댓글 페이지]**(주소 복사)에 붙여 주시면 다음 업데이트 사전에 넣습니다. 다른 지역 서버의 채팅은 개발자에게 닿지 않아 이렇게 받습니다.
- **나만의 단어장**: `/bztr add 단어=뜻`으로 길드 약어 등을 직접 등록하면 번역에 함께 쓰입니다.

### 설정창 (`/bztr`)

| 번호 | 영역 | 항목 | 기본값 |
|---|---|---|---|
| ① | 현지 언어 (번역 결과 언어) | 상자를 누르면 목록이 열립니다. 자동(게임 언어) 또는 9개 언어 중 하나를 고릅니다. 애드온 화면 문구도 이 언어로 바뀝니다. | 자동 |
| ② | 채팅 번역 | 채팅 번역 사용 | 켬 |
| ② | | 메시지 뒤에 대략적인 뜻 바로 붙이기 | 켬 |
| ② | | 뜻을 붙일 최소 풀이 비율 (`-`/`+`, 0~100%, 10% 단위) | 40% |
| ② | | 메시지 앞에 언어 표시 붙이기 | 켬 |
| ② | | 메시지 전체에 마우스를 올려도 풀이 보기 | 켬 |
| ② | | 내가 보낸 메시지는 제외 | 켬 |
| ② | | 채팅 이름에 캐릭터 정보 툴팁 (Shift+클릭 조회) | 켬 |
| ③ | 번역할 언어 | 한국어·중국어·일본어·러시아어·영어·스페인어·독일어·프랑스어 원문을 각각 켜고 끕니다. **현지 언어와 같은 언어는 자동으로 꺼지고 회색**이 됩니다. | 모두 켬 |
| ④ | 번역할 채널 | 공개 채널(거래·파티찾기·공용), 일반 대화·외치기, 길드·관리자, 파티·공격대·인스턴스, 귓속말 | 모두 켬 |
| ⑤ | 기타 | 미번역 문장 수집 · 미니맵 버튼 표시 | 켬 |
| ⑥ | 도구 버튼 | 미등록 표현 · 수집 문장 · 상태 복사 · 명령어 창 열기 | - |
| | 하단 | 후원하기 / 아이콘·창 위치 초기화 / 닫기 | - |

### 명령어 (`/bztr`, `/번역`, `/외국어`)

| 명령어 | 설명 |
|---|---|
| `/bztr` | 설정창 열기/닫기 |
| `/bztr on` · `/bztr off` (`켜기` · `끄기`) | 채팅 번역 빠르게 켜기/끄기 |
| `/bztr lang <auto\|ko\|en\|de\|fr\|es\|ru\|zhCN\|zhTW\|ja>` (`언어`) | 현지(결과) 언어 변경 |
| `/bztr <en\|de\|fr\|es\|ru\|zh\|tw\|ja\|ko> 문장` | 문장을 그 언어로 바꿔 채팅 입력창에 넣기 |
| `/bztr search 단어` (`검색`) | 내장 사전 + 내 단어장 검색 |
| `/bztr add 단어=뜻` · `/bztr del 단어` · `/bztr list` (`추가` · `삭제` · `목록`) | 내 단어 추가 · 삭제 · 목록 |
| `/bztr unknown` (`미등록`) | 미등록 표현을 한 번에 80개까지 복사합니다. 다음 목록은 `/bztr 미등록 2`로 엽니다. |
| `/bztr collect` (`수집`) · `/bztr collect clear` | 수집한 툴팁 문장 개수 확인 · 수집 기록 지우기 |
| `/bztr test 문장` (`테스트`) | 문장을 넣어 풀이 결과 시험 |
| `/bztr status` (`상태`) | 상태 정보 출력 |
| `/bztr help` (`명령어`) | 명령어 목록 창 |

### 저장 데이터

- `BayzUI_TranslatorDB` (계정 공통): 설정, 내 단어장, 미등록 채팅 표현, 미니맵 버튼 위치.

### 알아두면 좋은 점

- 같은 언어로 쓴 채팅(예: 한국어 클라이언트의 한국어 채팅)은 건드리지 않습니다.
- 설정 변경은 **새로 들어오는 메시지부터** 적용됩니다.
- 따로 떨어진 뜻 줄(`↳`)은 원래 메시지가 실제로 표시된 채팅창에만 나옵니다.
- 배틀넷 귓속말은 게임이 보낸 사람 정보를 애드온에 공개하지 않아 번역하지 않습니다.
- 독일어·프랑스어로 쓴 채팅도 알아듣습니다(각 3,500여 개 표현). 독일어·프랑스어 결과 번역표도 다른 언어와 같은 크기(각 3,900여 개)이고, 표에 없는 말은 영어로 나옵니다.

<!-- bayzui-pad-share -->
### 게임패드
- 게임패드 UI를 켜면 BayzUI 창을 패드로 다룰 수 있습니다. 방향키로 이동, A(✕)로 누르기, X(□)로 오른쪽 클릭, LB/RB로 스크롤, B(○)로 닫기입니다. 창 아래에 연결된 패드 모양으로 키 안내가 나옵니다.
- 블리자드 창이 열려 있지 않을 때 **보기(Back) / Create 버튼**을 누르면 화면의 BayzUI 프레임(유틸리티 바, 퀘스트 목록 등)으로 이동합니다. 다시 누르거나 B를 누르면 돌아갑니다.
- 다른 버튼을 쓰려면 설정 > 단축키 > 애드온 > BayzUI > "게임패드: BayzUI 창으로 이동/돌아가기"에 지정합니다(BayzUI-MapFinder가 설치돼 있을 때).

### 기록 공유
- 모든 BayzUI 애드온이 함께 쓰는 기록 공유가 **기본으로 켜져 있습니다**. 직접 확인한 퀘스트 NPC, 희귀 몬스터 목격, 아이템 드롭, 채집 위치를 다른 BayzUI 사용자와 나눕니다.
- `/bzshare` 또는 `/공유`: `on` / `off` 켜기·끄기, `channel on` / `channel off` 서버 채널 사용, `status` 현재 상태와 기록 수.
- 같은 기록을 되풀이해 보내지 않고, 상대에게 없는 기록만 주고받습니다. `/bzshare` 창의 사람 탭에서 상대가 쓰는 공유 버전과 BayzUI 애드온 버전을 볼 수 있습니다.

---

## English

### Overview

Chat Translator adds a **language tag and a rough meaning** to foreign-language chat in real time. It does not use an online translation service: it breaks messages down with a built-in **dictionary of 30,521 WoW terms, slang and abbreviations** (dungeons, classes, items, LFG/trade phrases…). It also converts your own message into another language and shows character info on chat names.

- Result languages: 한국어, English, Deutsch, Français, Español, Русский, 简体中文, 繁體中文, 日本語 (+ Auto)
- Source languages: Korean, English, Chinese, Japanese, Russian, Spanish, German, French
- It is a dictionary translator, not a fluent sentence translator. Use it to **get the gist**.

![BayzUI - Translator overview](docs/images/ui_en.png)

![BayzUI - Translator settings](docs/images/settings_en.png)

### Installation

1. Copy the `BayzUI-Translator` folder into `Interface/AddOns/`.
2. Enable it in the **AddOns** list on the character select screen.
3. It works right after login. Open settings with `/bztr`, by left-clicking the minimap button, or from the game's **Options → AddOns → BayzUI - Translator**.

### Features

| No. | Feature | Description |
|---|---|---|
| ① | Inline meaning | Adds a language tag (`[EN]` `[ZH]` `[RU]` `[JA]` `[ES]` …) before foreign chat and the rough meaning in **green brackets** after it. When the result language is Korean, the meaning of Chinese and Japanese chat goes on **its own line (`↳`)** below. If the share of recognised words is below the **minimum coverage** (40% by default), only the tag is added. |
| ② | Hover glossary | Hover the tag (or the whole message) for the original text, rough meaning and the list of **known terms**. |
| ③ | Minimap button | Left-click: settings / right-click: unknown expressions / drag: move |
| ④ | Send in another language | `/bztr ko WTS 30g each` converts the text with the dictionary and puts it into the **chat input box**. Check it and press Enter. Parts it could not convert are listed in the chat frame. |
| ⑥ | Character info | **Shift + left-click** a name in chat to run the game's own /who lookup; its level, race, class, guild and zone appear in the name tooltip (2 s timeout). Party/raid members, your target and guild members are shown right away without a lookup. |

#### More features

- **Numbers and LFG patterns**: understands `30g`, `1.5k`, `lvl40`, `lf2m`, `8pm`, `4=1` (have 4, need 1), Korean/English keyboard-layout mistakes and stretched spellings like `invvvvv`.
- **Collecting unknown text**: Open `/bztr unknown` to see and copy foreign chat expressions missing from the dictionary. Lines in your own language, names in brackets (guilds, items) and keyboard mashing are left out.
- **Collecting untranslated tooltip text**: Open **Collected** in the settings to view unfamiliar item and spell descriptions.
- **Help grow the dictionary**: once more than 20 expressions are collected, one chat line asks you to send them. Click **[Copy list]**, press Ctrl+C and paste it on the addon's comment page (**[the addon's comment page]** shows the address to copy). Chat on other regions' realms never reaches the developer, so this is how it gets in.
- **Your own words**: `/bztr add word=meaning` registers guild slang etc. and uses it in translations.

### Settings window (`/bztr`)

| No. | Section | Option | Default |
|---|---|---|---|
| ① | Local language (translate into) | Click the box to open the list: Auto (game language) or one of 9 languages. The addon UI switches too. | Auto |
| ② | Chat translation | Enable chat translation | On |
| ② | | Append the rough meaning after the message | On |
| ② | | Minimum coverage to append (`-`/`+`, 0–100%, steps of 10) | 40% |
| ② | | Add a language tag before messages | On |
| ② | | Show glossary when hovering the whole message | On |
| ② | | Skip my own messages | On |
| ② | | Character info on chat names (Shift-click) | On |
| ③ | Languages to translate | Korean, Chinese, Japanese, Russian, English, Spanish, German, French sources individually. **The language equal to your local language is turned off and greyed out.** | All on |
| ④ | Channels to translate | Public (Trade, LFG, General), say/yell, guild/officer, party/raid/instance, whispers | All on |
| ⑤ | Other | Collect untranslated sentences · Show minimap button | On |
| ⑥ | Tool buttons | Unknown words · Collected · Copy status · Commands | - |
| | Bottom | Donate / Reset Icon & Window Pos / Close | - |

### Slash commands (`/bztr`, `/번역`, `/외국어`)

| Command | Description |
|---|---|
| `/bztr` | Open/close settings |
| `/bztr on` · `/bztr off` | Quickly toggle chat translation |
| `/bztr lang <auto\|ko\|en\|de\|fr\|es\|ru\|zhCN\|zhTW\|ja>` | Change the local (result) language |
| `/bztr <en\|de\|fr\|es\|ru\|zh\|tw\|ja\|ko> text` | Convert text into that language and put it into the chat box |
| `/bztr search word` | Search the built-in dictionary and your words |
| `/bztr add word=meaning` · `/bztr del word` · `/bztr list` | Add · remove · list your words |
| `/bztr unknown` | Copy up to 80 unknown expressions per page. Use `/bztr unknown 2` for the next page. |
| `/bztr collect` · `/bztr collect clear` | Show the number of collected tooltip sentences · clear the collection |
| `/bztr test text` | Test how a message is translated |
| `/bztr status` | Print status information |
| `/bztr help` | Open the command list |

### Saved data

- `BayzUI_TranslatorDB` (account-wide): settings, your words, unknown chat expressions, minimap button position.

### Tips

- Chat already in your local language is left untouched.
- Setting changes apply **to new messages**.
- A separate meaning line (`↳`) only appears in the chat window that actually shows the original message.
- Battle.net whispers are not translated, because the game does not give addons their sender.
- German and French chat is understood too (about 3,500 phrases each). The German and French result tables are as large as the others (about 3,900 entries each); anything not in them shows in English.

### Gamepad
- With the gamepad UI on, BayzUI windows work with a gamepad: D-pad to move, A (✕) to press, X (□) for right-click, LB/RB to scroll, B (○) to close. A key guide in your pad's button style shows under the window.
- With no game window open, press **View (Back) / Create** to move to the BayzUI frames on screen (Utility Bar, quest list and more). Press it again or B to go back.
- To use another button, set Key Bindings > AddOns > BayzUI > "Gamepad: move to / leave the BayzUI frames" (with BayzUI-MapFinder installed).

### Record sharing
- Record sharing, used by all BayzUI addons, is **on by default**. Quest NPCs, rare monster sightings, item drops and gathering spots you have seen yourself are shared with other BayzUI users.
- `/bzshare`: `on` / `off` to turn it on or off, `channel on` / `channel off` for the server channel, `status` for the current state and record counts.
- Records are not sent again and again: players exchange only what the other side does not have yet. The Players tab of the `/bzshare` window shows each player's sharing version and BayzUI addon versions.

---

## Support / 후원

If you find this addon useful, you can support its development.

애드온이 도움이 되셨다면 개발 후원으로 응원해 주세요.

[Buy Me a Coffee ☕](https://buymeacoffee.com/qqhrqqhr2)

<a href="https://buymeacoffee.com/qqhrqqhr2"><img src="docs/images/bmc_qr.png" alt="Buy Me a Coffee 후원 QR 코드" width="220" /></a>

---

## License / 라이선스

- **Code:** GNU General Public License v3.0 (`LICENSE`).
- **코드:** GNU General Public License v3.0 (`LICENSE`).
- **Notice:** World of Warcraft content and materials are trademarks and copyrights of Blizzard Entertainment. This addon is not affiliated with Blizzard Entertainment.
- **고지:** World of Warcraft의 콘텐츠와 자료는 Blizzard Entertainment의 상표 및 저작물이며, 이 애드온은 Blizzard Entertainment와 무관합니다.

---

## Part of the BayzUI Suite (19 Modular Addons)

All **BayzUI** addons share a unified look, combat-safe architecture, gamepad navigation, and optional cross-addon integrations:

| Addon | Focus | Slash |
|---|---|---|
| [BayzUI - Bags](https://www.curseforge.com/wow/addons/bayzui-bags) | Categorized bags & empty bag groups, alt bank viewer, AH price history, gold ledger & quick junk bar for WoW Forever. | `/bzbags, /bzb` |
| [BayzUI - Best Gear](https://www.curseforge.com/wow/addons/bayzui-best-gear) | Find BiS & instant gear upgrades for DPS/Tank/Heal with drop sources, crafting, quests, wishlist & 3-color bag arrows. | `/bzgear, /bzbis, /내템` |
| [BayzUI - Buff & Dispel](https://www.curseforge.com/wow/addons/bayzui-buff-dispel) | Compact party & raid grid for one-click class buffs and instant poison/disease/curse/magic dispels, combat-safe. | `/bzbd, /버프해제` |
| [BayzUI - Data](https://www.curseforge.com/wow/addons/bayzui-data) | Shared offline database for the BayzUI suite: items, Forever drops, raids, dungeons, quests, recipes & NPC spots. | `/bzdata` |
| [BayzUI - Druid Forms](https://www.curseforge.com/wow/addons/bayzui-druid-forms) | Smart one-button druid shapeshift automatically choosing aquatic, travel, cat, bear or indoor form with zero taint. | `/bzdf, /드루이드` |
| [BayzUI - Dungeon Guide](https://www.curseforge.com/wow/addons/bayzui-dungeon-guide) | WoW Forever 2D/3D dungeon & raid routes with live in-dungeon position tracking, shortest-path nav, loot & LFG search. | `/bzdg, /bzdrg, /던전` |
| [BayzUI - Error Catcher](https://www.curseforge.com/wow/addons/bayzui-error-catcher) | Lightweight Lua error, taint & blocked-action catcher with clean stack traces and one-click copy for WoW Forever. | `/bzerr, /오류` |
| [BayzUI - Fishing](https://www.curseforge.com/wow/addons/bayzui-fishing) | One-key fishing with automatic lure & rod swap, catch journal, session stats and guild-shared fish pool map markers. | `/bzfish, /낚시` |
| [BayzUI - Flight Map](https://www.curseforge.com/wow/addons/bayzui-flight-map) | Clean dedicated flight master map displaying taxi points, travel times and flight costs without world map icon clutter. | `/bzfl, /bzflight` |
| [BayzUI - Font Changer](https://www.curseforge.com/wow/addons/bayzui-font-changer) | Customize fonts and scaling independently for game UI, chat frames, floating combat numbers and nameplates (CJK ready). | `/bzfont, /글꼴` |
| [BayzUI - Frame Mover](https://www.curseforge.com/wow/addons/bayzui-frame-mover) | Drag, Ctrl+Wheel resize and permanently save positions for default WoW UI frames with combat-safe layout restoration. | `/bzmv, /bzmove, /창이동` |
| [BayzUI - Group Finder](https://www.curseforge.com/wow/addons/bayzui-group-finder) | Auto-sorted LFG dungeon chat board, easy recruitment poster, watch/ignore player notes & 100% silent addon layer swap. | `/bzgf, /파티찾기` |
| [BayzUI - Map Finder](https://www.curseforge.com/wow/addons/bayzui-map-finder) | Offline world map database for NPCs, mobs, quests, hunter pets, herb/ore heatmaps, road routing & 3D waypoint arrow. | `/bzmf, /bzmap` |
| [BayzUI - Professions](https://www.curseforge.com/wow/addons/bayzui-professions) | Browse learned & unlearned profession recipes in one tabbed window, track alt crafters and inspect reagent usage tooltips. | `/bzpr, /전문기술, /제조법` |
| [BayzUI - Quest](https://www.curseforge.com/wow/addons/bayzui-quest) | All-in-one Forever quest tracker, map pins, auto accept/turn-in, Tier 0.5/1 & Undermine tracker, PvP Hub & XP summary. | `/bzq, /bzquest` |
| [BayzUI - Tooltip](https://www.curseforge.com/wow/addons/bayzui-tooltip) | Modern unified tooltips with live auction prices, 7-day trends, gear score, unit inspect, guild info & alt bag counts. | `/bzt, /bztip, /툴팁` |
| [BayzUI - Translator](https://www.curseforge.com/wow/addons/bayzui-chat-translator) **(this addon)** | Real-time 9-language chat translator (EN/KO/ZH/JA/RU/DE/FR/ES) with WoW terms, gamer slang dictionary & spam filter. | `/bztr, /번역` |
| [BayzUI - Unit Frames](https://www.curseforge.com/wow/addons/bayzui-unit-frames) | Sleek player, target, focus, pet, party & raid unit frames with threat glow, castbars, heal prediction & raid readiness. | `/bzuf, /유닛프레임` |
| [BayzUI - Utility Bar](https://www.curseforge.com/wow/addons/bayzui-utility-bar) | Auto-grouped utility action bar for potions, food, hearthstone, class buffs, professions & cooldowns with clean styling. | `/bzub, /bzbar` |
