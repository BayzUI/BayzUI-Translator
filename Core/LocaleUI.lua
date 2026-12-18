local ADDON, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local LocaleOptionsText = ns.LocaleOptionsText or {}
ns.LocaleOptionsText = LocaleOptionsText

ns.DEFAULTS.chat.playerTip = true
ns.DEFAULTS.chat.channels = { public = true, say = true, guild = true, group = true, whisper = true }
ns.DEFAULTS.minimap = { show = true, angle = 205 }
ns.DEFAULTS.custom = {}

local resolveOptionsLocaleText = {
    ko = {
        secLangs = "번역할 언어", secChannels = "번역할 채널", secMisc = "기타",
        chPublic = "공개 채널 (거래·파티찾기·공용)", chSay = "일반 대화·외치기", chGuild = "길드·관리자",
        chGroup = "파티·공격대·인스턴스", chWhisper = "귓속말",
        optPlayerTip = "채팅 이름에 캐릭터 정보 툴팁 (Shift+클릭 조회)",
        optMinimap = "미니맵 버튼 표시",
        resetIconPos = "아이콘·창 위치 초기화",
        btnUnknown = "미등록 표현", btnCollected = "수집 문장", btnStatus = "상태 복사", btnHelp = "명령어",
        langsShort = "번역할 언어 (현지 언어는 제외)",
        sameLang = "현지 언어",
        minimapTip = "왼쪽 클릭: 설정 열기/닫기\n오른쪽 클릭: 미등록 표현 보기\n드래그: 아이콘 위치 이동",
        panelDesc = "다국어 채팅을 내장 와우 용어 사전으로 번역합니다.",
        panelBtn = "설정 (/bztr)",
        panelHint = "채팅창에 /bztr 또는 /번역을 입력해도 열립니다.",
        unknownEmpty = "아직 수집된 미등록 표현이 없습니다.",
        unknownCopyTitle = "미등록 표현 전체 복사: Ctrl+C",
        statusCopyTitle = "상태 정보 전체 복사: Ctrl+C",
        outDone = "%s(으)로 바꿨습니다 (풀이 %d%%). 채팅 입력창을 확인하고 Enter를 누르세요.",
        outLeft = "번역 못 한 부분: %s",
        outUsage = "사용법: /bztr en 보낼 문장  (en · de · fr · es · ru · zh · tw · ja · ko)",
        outNone = "사전에 있는 표현이 없어 바꾸지 못했습니다.",
        addDone = "단어 추가: %s → %s", addUsage = "사용법: /bztr add 단어=뜻   (삭제: /bztr del 단어, 목록: /bztr list)",
        delDone = "단어 삭제: %s", delNone = "내가 추가한 단어가 아닙니다: %s",
        listTitle = "내가 추가한 단어 %d개", listEmpty = "추가한 단어가 없습니다.",
        searchUsage = "사용법: /bztr search 검색할 단어",
        searchNone = "사전에서 일치하는 표현을 찾지 못했습니다: %s",
        searchTitle = "사전 검색 결과 (%s): %d개",
        toggleOn = "채팅 번역: 켜짐",
        toggleOff = "채팅 번역: 꺼짐",
        collectedTitle = "툴팁에서 모은 미번역 문장 %d개 (Ctrl+C로 복사)", collectedEmpty = "아직 모은 문장이 없습니다.",
        help = "/bztr (/번역) - 설정창\n/bztr on|off - 채팅 번역 켜기/끄기\n/bztr lang <코드|auto> - 번역 대상 언어 변경\n/bztr en 문장 - 내 메시지를 외국어로 (en·de·fr·es·ru·zh·tw·ja·ko)\n/bztr search 단어 - 내장 사전 검색\n/bztr add 단어=뜻 - 나만의 단어 추가\n/bztr del 단어 - 삭제\n/bztr list - 추가한 단어 목록\n/bztr unknown - 채팅 미등록 표현\n/bztr collect - 툴팁 미번역 문장\n/bztr status - 상태 정보\n/bztr test 문장 - 풀이 시험",
        helpTitle = "명령어 목록",
    },
    en = {
        secLangs = "Languages to translate", secChannels = "Channels to translate", secMisc = "Other",
        chPublic = "Public channels (Trade, LFG, General)", chSay = "Say and yell", chGuild = "Guild and officer",
        chGroup = "Party, raid and instance", chWhisper = "Whispers",
        optPlayerTip = "Character info on chat names (Shift-click)",
        optCover = "Min. coverage to append: %d%%",
        optMinimap = "Show minimap button",
        resetIconPos = "Reset Icon & Window Pos",
        btnUnknown = "Unknown words", btnCollected = "Collected", btnStatus = "Copy status", btnHelp = "Commands",
        langsShort = "Languages to translate (local language excluded)",
        sameLang = "local language",
        minimapTip = "Left-click: Open/close settings\nRight-click: Unknown expressions\nDrag: Move icon",
        panelDesc = "Translates foreign chat using a built-in WoW dictionary.",
        panelBtn = "Settings (/bztr)",
        panelHint = "Type /bztr in chat to open settings.",
        unknownEmpty = "No unknown expressions collected yet.",
        unknownCopyTitle = "Copy unknown expressions: Ctrl+C",
        statusCopyTitle = "Copy all status information: Ctrl+C",
        outDone = "Converted to %s (%d%% recognized). Check the chat box and press Enter.",
        outLeft = "Not translated: %s",
        outUsage = "Usage: /bztr en your message  (en, de, fr, es, ru, zh, tw, ja, ko)",
        outNone = "No dictionary expressions found; nothing was converted.",
        addDone = "Word added: %s → %s", addUsage = "Usage: /bztr add word=meaning   (remove: /bztr del word, list: /bztr list)",
        delDone = "Word removed: %s", delNone = "Not one of your words: %s",
        listTitle = "Your words: %d", listEmpty = "You have not added any words.",
        searchUsage = "Usage: /bztr search <word>",
        searchNone = "No matching dictionary entries found: %s",
        searchTitle = "Dictionary search (%s): %d matches",
        toggleOn = "Chat translation: ON",
        toggleOff = "Chat translation: OFF",
        collectedTitle = "Untranslated tooltip sentences: %d (Ctrl+C to copy)", collectedEmpty = "No sentences collected yet.",
        help = "/bztr - settings\n/bztr on|off - toggle chat translation\n/bztr lang <code|auto> - switch target language\n/bztr en text - convert your message (en, de, fr, es, ru, zh, tw, ja, ko)\n/bztr search word - search dictionary\n/bztr add word=meaning - add your own word\n/bztr del word - remove it\n/bztr list - your words\n/bztr unknown - unknown chat expressions\n/bztr collect - untranslated tooltip sentences\n/bztr status - status\n/bztr test text - test a message",
        helpTitle = "Commands",
    },
    zhCN = {
        secLangs = "要翻译的语言", secChannels = "要翻译的频道", secMisc = "其他",
        chPublic = "公共频道（交易、寻求组队、综合）", chSay = "说话和大喊", chGuild = "公会和官员",
        chGroup = "小队、团队和副本", chWhisper = "密语",
        optPlayerTip = "聊天角色名显示角色信息提示（Shift点击查询）",
        optMinimap = "显示小地图按钮",
        btnUnknown = "未登记词语", btnCollected = "收集的句子", btnStatus = "复制状态", btnHelp = "命令",
        langsShort = "要翻译的语言（排除本地语言）",
        sameLang = "本地语言",
        minimapTip = "左键：打开/关闭设置\n右键：查看未登记词语\n拖动：移动按钮",
        panelDesc = "使用内置魔兽世界词典翻译外语聊天。",
        panelBtn = "设置 (/bztr)",
        panelHint = "在聊天框输入 /bztr 也可打开设置。",
        unknownEmpty = "尚未收集到未登记表达。",
        unknownCopyTitle = "复制全部未登记表达：Ctrl+C",
        statusCopyTitle = "复制全部状态信息：Ctrl+C",
        outDone = "已转换为%s（识别%d%%）。请检查聊天输入框后按回车。",
        outLeft = "未翻译部分：%s",
        outUsage = "用法：/bztr en 要发送的句子（en、de、fr、es、ru、zh、tw、ja、ko）",
        outNone = "没有找到词典中的表达，未转换。",
        addDone = "已添加词语：%s → %s", addUsage = "用法：/bztr add 词语=意思（删除：/bztr del 词语，列表：/bztr list）",
        delDone = "已删除词语：%s", delNone = "不是你添加的词语：%s",
        listTitle = "你添加的词语：%d个", listEmpty = "还没有添加词语。",
        searchUsage = "用法：/bztr search 要搜索的词语",
        searchNone = "词典中未找到匹配项：%s",
        searchTitle = "词典搜索结果（%s）：%d条",
        toggleOn = "聊天翻译：已开启",
        toggleOff = "聊天翻译：已关闭",
        collectedTitle = "收集的未翻译提示句子：%d个（Ctrl+C复制）", collectedEmpty = "还没有收集到句子。",
        help = "/bztr - 设置\n/bztr on|off - 开启/关闭聊天翻译\n/bztr lang <代码|auto> - 切换目标语言\n/bztr en 句子 - 把你的消息转换为外语（en、de、fr、es、ru、zh、tw、ja、ko）\n/bztr search 词语 - 搜索内置词典\n/bztr add 词语=意思 - 添加自定义词语\n/bztr del 词语 - 删除\n/bztr list - 自定义词语列表\n/bztr unknown - 未登记的聊天表达\n/bztr collect - 未翻译的提示句子\n/bztr status - 状态\n/bztr test 句子 - 测试",
        helpTitle = "命令列表",
    },
    ja = {
        secLangs = "翻訳する言語", secChannels = "翻訳するチャンネル", secMisc = "その他",
        chPublic = "公開チャンネル（取引・LFG・全般）", chSay = "発言・叫び", chGuild = "ギルド・オフィサー",
        chGroup = "パーティ・レイド・インスタンス", chWhisper = "ささやき",
        optPlayerTip = "名前にキャラ情報を表示（Shift+クリック）",
        optMinimap = "ミニマップボタンを表示",
        btnUnknown = "未登録の表現", btnCollected = "収集した文", btnStatus = "状態をコピー", btnHelp = "コマンド",
        langsShort = "翻訳する言語（翻訳先の言語は除外）",
        sameLang = "翻訳先の言語",
        minimapTip = "左クリック：設定を開く/閉じる\n右クリック：未登録の表現を表示\nドラッグ：ボタンを移動",
        panelDesc = "内蔵のWoW用語辞書で外国語チャットを翻訳します。",
        panelBtn = "設定 (/bztr)",
        panelHint = "チャット欄に /bztr と入力しても開けます。",
        unknownEmpty = "まだ収集された未登録の表現はありません。",
        unknownCopyTitle = "未登録の表現をすべてコピー：Ctrl+C",
        statusCopyTitle = "状態情報をすべてコピー：Ctrl+C",
        outDone = "%sに変換しました（認識 %d%%）。入力欄を確認して Enter を押してください。",
        outLeft = "翻訳できなかった部分：%s",
        outUsage = "使い方：/bztr en 送る文（en・de・fr・es・ru・zh・tw・ja・ko）",
        outNone = "辞書にある表現がないため変換できませんでした。",
        addDone = "単語を追加：%s → %s", addUsage = "使い方：/bztr add 単語=意味（削除：/bztr del 単語、一覧：/bztr list）",
        delDone = "単語を削除：%s", delNone = "追加した単語ではありません：%s",
        listTitle = "追加した単語：%d個", listEmpty = "追加した単語はありません。",
        searchUsage = "使い方：/bztr search 検索する単語",
        searchNone = "辞書に一致する表現が見つかりませんでした：%s",
        searchTitle = "辞書検索結果（%s）：%d件",
        toggleOn = "チャット翻訳：オン",
        toggleOff = "チャット翻訳：オフ",
        collectedTitle = "収集した未翻訳の文：%d個（Ctrl+Cでコピー）", collectedEmpty = "まだ収集した文はありません。",
        help = "/bztr - 設定\n/bztr on|off - チャット翻訳のオン/オフ\n/bztr lang <コード|auto> - 翻訳先の言語を変更\n/bztr en 文 - 自分のメッセージを外国語に（en・de・fr・es・ru・zh・tw・ja・ko）\n/bztr search 単語 - 辞書を検索\n/bztr add 単語=意味 - 単語を追加\n/bztr del 単語 - 削除\n/bztr list - 追加した単語\n/bztr unknown - 未登録のチャット表現\n/bztr collect - 未翻訳のツールチップ文\n/bztr status - 状態\n/bztr test 文 - テスト",
        helpTitle = "コマンド一覧",
    },
    ru = {
        secLangs = "Переводить с языков", secChannels = "Переводить каналы", secMisc = "Прочее",
        chPublic = "Общие каналы (торговля, поиск группы)", chSay = "Сказать и крик", chGuild = "Гильдия и офицеры",
        chGroup = "Группа, рейд, подземелье", chWhisper = "Шёпот",
        optPlayerTip = "Инфо о персонаже (Shift+щелчок)",
        optMinimap = "Кнопка у миникарты",
        btnUnknown = "Новые слова", btnCollected = "Собранное", btnStatus = "Статус", btnHelp = "Команды",
        langsShort = "Переводить с языков (кроме родного)",
        sameLang = "родной язык",
        minimapTip = "ЛКМ: открыть/закрыть настройки\nПКМ: неизвестные выражения\nПеретаскивание: переместить",
        panelDesc = "Переводит иноязычный чат с помощью встроенного словаря WoW.",
        panelBtn = "Настройки (/bztr)",
        panelHint = "Введите /bztr в чате, чтобы открыть настройки.",
        unknownEmpty = "Неизвестные выражения ещё не собраны.",
        unknownCopyTitle = "Скопировать неизвестные выражения: Ctrl+C",
        statusCopyTitle = "Скопировать всю информацию о статусе: Ctrl+C",
        outDone = "Переведено на %s (распознано %d%%). Проверьте строку чата и нажмите Enter.",
        outLeft = "Не переведено: %s",
        outUsage = "Использование: /bztr en сообщение  (en, de, fr, es, ru, zh, tw, ja, ko)",
        outNone = "В словаре нет подходящих выражений, перевод не выполнен.",
        addDone = "Слово добавлено: %s → %s", addUsage = "Использование: /bztr add слово=значение   (удалить: /bztr del слово, список: /bztr list)",
        delDone = "Слово удалено: %s", delNone = "Это не ваше слово: %s",
        listTitle = "Ваши слова: %d", listEmpty = "Вы ещё не добавили слов.",
        searchUsage = "Использование: /bztr search <слово>",
        searchNone = "Совпадений в словаре не найдено: %s",
        searchTitle = "Поиск по словарю (%s): %d",
        toggleOn = "Перевод чата: ВКЛ",
        toggleOff = "Перевод чата: ВЫКЛ",
        collectedTitle = "Непереведённые фразы подсказок: %d (Ctrl+C — копировать)", collectedEmpty = "Фраз пока нет.",
        help = "/bztr - настройки\n/bztr on|off - вкл/выкл перевод чата\n/bztr lang <код|auto> - сменить язык\n/bztr en текст - перевести своё сообщение (en, de, fr, es, ru, zh, tw, ja, ko)\n/bztr search слово - поиск по словарю\n/bztr add слово=значение - добавить слово\n/bztr del слово - удалить\n/bztr list - ваши слова\n/bztr unknown - неизвестные выражения чата\n/bztr collect - непереведённые фразы подсказок\n/bztr status - статус\n/bztr test текст - проверка",
        helpTitle = "Команды",

        optHover = "Подсказка при наведении на сообщение",
    },
    es = {
        secLangs = "Idiomas que traducir", secChannels = "Canales que traducir", secMisc = "Otros",
        chPublic = "Canales públicos (Comercio, Buscar grupo)", chSay = "Decir y gritar", chGuild = "Hermandad y oficiales",
        chGroup = "Grupo, banda e instancia", chWhisper = "Susurros",
        optPlayerTip = "Info del personaje en nombres (Mayús+clic)",
        optMinimap = "Mostrar botón del minimapa",
        btnUnknown = "Desconocidas", btnCollected = "Recopiladas", btnStatus = "Copiar estado", btnHelp = "Comandos",
        langsShort = "Idiomas que traducir (sin el idioma local)",
        sameLang = "idioma local",
        minimapTip = "Clic izquierdo: abrir/cerrar ajustes\nClic derecho: expresiones desconocidas\nArrastrar: mover el botón",
        panelDesc = "Traduce el chat en otros idiomas mediante un diccionario integrado de WoW.",
        panelBtn = "Ajustes (/bztr)",
        panelHint = "Escribe /bztr en el chat para abrir los ajustes.",
        unknownEmpty = "Aún no se han recopilado expresiones desconocidas.",
        unknownCopyTitle = "Copiar expresiones desconocidas: Ctrl+C",
        statusCopyTitle = "Copiar toda la información de estado: Ctrl+C",
        outDone = "Convertido a %s (%d%% reconocido). Revisa el chat y pulsa Intro.",
        outLeft = "Sin traducir: %s",
        outUsage = "Uso: /bztr en tu mensaje  (en, de, fr, es, ru, zh, tw, ja, ko)",
        outNone = "No hay expresiones del diccionario; no se convirtió nada.",
        addDone = "Palabra añadida: %s → %s", addUsage = "Uso: /bztr add palabra=significado   (borrar: /bztr del palabra, lista: /bztr list)",
        delDone = "Palabra borrada: %s", delNone = "No es una de tus palabras: %s",
        listTitle = "Tus palabras: %d", listEmpty = "No has añadido palabras.",
        searchUsage = "Uso: /bztr search <palabra>",
        searchNone = "No se encontraron coincidencias en el diccionario: %s",
        searchTitle = "Búsqueda en el diccionario (%s): %d",
        toggleOn = "Traducción de chat: ACTIVADA",
        toggleOff = "Traducción de chat: DESACTIVADA",
        collectedTitle = "Frases de descripciones sin traducir: %d (Ctrl+C para copiar)", collectedEmpty = "Todavía no hay frases.",
        help = "/bztr - ajustes\n/bztr on|off - activar/desactivar traducción\n/bztr lang <código|auto> - cambiar idioma\n/bztr en texto - convertir tu mensaje (en, de, fr, es, ru, zh, tw, ja, ko)\n/bztr search palabra - buscar en el diccionario\n/bztr add palabra=significado - añadir palabra\n/bztr del palabra - borrar\n/bztr list - tus palabras\n/bztr unknown - expresiones desconocidas\n/bztr collect - frases sin traducir\n/bztr status - estado\n/bztr test texto - probar",
        helpTitle = "Comandos",
    },
    de = {
        secLangs = "Zu übersetzende Sprachen", secChannels = "Zu übersetzende Kanäle", secMisc = "Sonstiges",
        chPublic = "Öffentliche Kanäle (Handel, SNG, Allgemein)", chSay = "Sagen und Schreien", chGuild = "Gilde und Offizier",
        chGroup = "Gruppe, Schlachtzug und Instanz", chWhisper = "Flüstern",
        optPlayerTip = "Charakter-Info bei Namen (Umschalt+Klick)",
        optMinimap = "Minikarten-Button anzeigen",
        btnUnknown = "Unbekannte", btnCollected = "Gesammelte", btnStatus = "Status kopieren", btnHelp = "Befehle",
        langsShort = "Zu übersetzende Sprachen (ohne Zielsprache)",
        sameLang = "Zielsprache",
        minimapTip = "Linksklick: Einstellungen öffnen/schließen\nRechtsklick: Unbekannte Ausdrücke\nZiehen: Button verschieben",
        panelDesc = "Übersetzt fremdsprachigen Chat mit einem integrierten WoW-Wörterbuch.",
        panelBtn = "Einstellungen (/bztr)",
        panelHint = "Gib /bztr im Chat ein, um die Einstellungen zu öffnen.",
        unknownEmpty = "Noch keine unbekannten Ausdrücke gesammelt.",
        unknownCopyTitle = "Unbekannte Ausdrücke kopieren: Strg+C",
        statusCopyTitle = "Alle Statusinformationen kopieren: Strg+C",
        outDone = "In %s umgewandelt (%d%% erkannt). Prüfe das Chatfeld und drücke Enter.",
        outLeft = "Nicht übersetzt: %s",
        outUsage = "Verwendung: /bztr en deine Nachricht  (en, de, fr, es, ru, zh, tw, ja, ko)",
        outNone = "Keine Wörterbuch-Ausdrücke gefunden; nichts umgewandelt.",
        addDone = "Wort hinzugefügt: %s → %s", addUsage = "Verwendung: /bztr add Wort=Bedeutung   (löschen: /bztr del Wort, Liste: /bztr list)",
        delDone = "Wort gelöscht: %s", delNone = "Keines deiner Wörter: %s",
        listTitle = "Deine Wörter: %d", listEmpty = "Du hast noch keine Wörter hinzugefügt.",
        searchUsage = "Verwendung: /bztr search <Wort>",
        searchNone = "Keine passenden Wörterbucheinträge gefunden: %s",
        searchTitle = "Wörterbuchsuche (%s): %d Treffer",
        toggleOn = "Chat-Übersetzung: EIN",
        toggleOff = "Chat-Übersetzung: AUS",
        collectedTitle = "Nicht übersetzte Tooltip-Sätze: %d (Strg+C zum Kopieren)", collectedEmpty = "Noch keine Sätze gesammelt.",
        help = "/bztr - Einstellungen\n/bztr on|off - Chat-Übersetzung ein/aus\n/bztr lang <Code|auto> - Sprache wechseln\n/bztr en Text - eigene Nachricht übersetzen (en, de, fr, es, ru, zh, tw, ja, ko)\n/bztr search Wort - Wörterbuch durchsuchen\n/bztr add Wort=Bedeutung - eigenes Wort hinzufügen\n/bztr del Wort - löschen\n/bztr list - eigene Wörter\n/bztr unknown - unbekannte Chat-Ausdrücke\n/bztr collect - nicht übersetzte Tooltip-Sätze\n/bztr status - Status\n/bztr test Text - Nachricht testen",
        helpTitle = "Befehle",
    },
    fr = {
        secLangs = "Langues à traduire", secChannels = "Canaux à traduire", secMisc = "Autres",
        chPublic = "Canaux publics (Commerce, RdG, Général)", chSay = "Dire et crier", chGuild = "Guilde et officier",
        chGroup = "Groupe, raid et instance", chWhisper = "Chuchotements",
        optPlayerTip = "Infos personnage sur les noms (Maj+clic)",
        optMinimap = "Afficher le bouton de la minicarte",
        btnUnknown = "Inconnus", btnCollected = "Collectées", btnStatus = "Copier statut", btnHelp = "Commandes",
        langsShort = "Langues à traduire (sauf langue cible)",
        sameLang = "langue cible",
        minimapTip = "Clic gauche : ouvrir/fermer les options\nClic droit : expressions inconnues\nGlisser : déplacer le bouton",
        panelDesc = "Traduit le chat multilingue grâce à un dictionnaire WoW intégré.",
        panelBtn = "Options (/bztr)",
        panelHint = "Tapez /bztr dans le chat pour ouvrir les options.",
        unknownEmpty = "Aucune expression inconnue collectée pour le moment.",
        unknownCopyTitle = "Copier les expressions inconnues : Ctrl+C",
        statusCopyTitle = "Copier toutes les informations de statut : Ctrl+C",
        outDone = "Converti en %s (%d%% reconnu). Vérifiez la saisie du chat et appuyez sur Entrée.",
        outLeft = "Non traduit : %s",
        outUsage = "Utilisation : /bztr en votre message  (en, de, fr, es, ru, zh, tw, ja, ko)",
        outNone = "Aucune expression du dictionnaire trouvée ; rien n'a été converti.",
        addDone = "Mot ajouté : %s → %s", addUsage = "Utilisation : /bztr add mot=sens   (suppr. : /bztr del mot, liste : /bztr list)",
        delDone = "Mot supprimé : %s", delNone = "Ce n'est pas l'un de vos mots : %s",
        listTitle = "Vos mots : %d", listEmpty = "Vous n'avez ajouté aucun mot.",
        searchUsage = "Utilisation : /bztr search <mot>",
        searchNone = "Aucune entrée correspondante dans le dictionnaire : %s",
        searchTitle = "Recherche dans le dictionnaire (%s) : %d résultats",
        toggleOn = "Traduction du chat : ACTIVÉE",
        toggleOff = "Traduction du chat : DÉSACTIVÉE",
        collectedTitle = "Phrases d'infobulles non traduites : %d (Ctrl+C pour copier)", collectedEmpty = "Aucune phrase collectée pour le moment.",
        help = "/bztr - options\n/bztr on|off - activer/désactiver la traduction\n/bztr lang <code|auto> - changer de langue\n/bztr en texte - convertir votre message (en, de, fr, es, ru, zh, tw, ja, ko)\n/bztr search mot - chercher dans le dictionnaire\n/bztr add mot=sens - ajouter votre mot\n/bztr del mot - supprimer\n/bztr list - vos mots\n/bztr unknown - expressions inconnues\n/bztr collect - phrases d'infobulles non traduites\n/bztr status - statut\n/bztr test texte - tester un message",
        helpTitle = "Commandes",
    },
}
resolveOptionsLocaleText.zhTW = {}
for entryKey, entryValue in pairs(resolveOptionsLocaleText.zhCN) do resolveOptionsLocaleText.zhTW[entryKey] = entryValue end

resolveOptionsLocaleText.zhTW.secLangs, resolveOptionsLocaleText.zhTW.secChannels, resolveOptionsLocaleText.zhTW.secMisc = "要翻譯的語言", "要翻譯的頻道", "其他"
resolveOptionsLocaleText.zhTW.chPublic, resolveOptionsLocaleText.zhTW.chSay, resolveOptionsLocaleText.zhTW.chGuild = "公共頻道（交易、尋求組隊、綜合）", "說話和大喊", "公會和幹部"
resolveOptionsLocaleText.zhTW.chGroup, resolveOptionsLocaleText.zhTW.chWhisper = "隊伍、團隊和副本", "密語"
resolveOptionsLocaleText.zhTW.optPlayerTip, resolveOptionsLocaleText.zhTW.optMinimap = "聊天角色名顯示角色資訊提示（Shift點擊查詢）", "顯示小地圖按鈕"
resolveOptionsLocaleText.zhTW.btnUnknown, resolveOptionsLocaleText.zhTW.btnCollected, resolveOptionsLocaleText.zhTW.btnStatus, resolveOptionsLocaleText.zhTW.btnHelp = "未登記詞語", "收集的句子", "複製狀態", "指令"
resolveOptionsLocaleText.zhTW.langsShort, resolveOptionsLocaleText.zhTW.sameLang = "要翻譯的語言（排除本地語言）", "本地語言"
resolveOptionsLocaleText.zhTW.minimapTip = "左鍵：開啟/關閉設定\n右鍵：查看未登記詞語\n拖曳：移動按鈕"
resolveOptionsLocaleText.zhTW.panelDesc = "使用內建魔獸世界詞典翻譯外語聊天。"
resolveOptionsLocaleText.zhTW.panelBtn = "設定 (/bztr)"
resolveOptionsLocaleText.zhTW.panelHint = "在聊天框輸入 /bztr 也可開啟設定。"
resolveOptionsLocaleText.zhTW.unknownEmpty = "尚未收集到未登記表達。"
resolveOptionsLocaleText.zhTW.unknownCopyTitle = "複製全部未登記表達：Ctrl+C"
resolveOptionsLocaleText.zhTW.statusCopyTitle = "複製全部狀態資訊：Ctrl+C"
resolveOptionsLocaleText.zhTW.outDone = "已轉換為%s（辨識%d%%）。請檢查聊天輸入框後按Enter。"
resolveOptionsLocaleText.zhTW.outLeft = "未翻譯部分：%s"
resolveOptionsLocaleText.zhTW.outUsage = "用法：/bztr en 要傳送的句子（en、de、fr、es、ru、zh、tw、ja、ko）"
resolveOptionsLocaleText.zhTW.outNone = "沒有找到詞典中的表達，未轉換。"
resolveOptionsLocaleText.zhTW.addDone = "已新增詞語：%s → %s"
resolveOptionsLocaleText.zhTW.addUsage = "用法：/bztr add 詞語=意思（刪除：/bztr del 詞語，列表：/bztr list）"
resolveOptionsLocaleText.zhTW.delDone, resolveOptionsLocaleText.zhTW.delNone = "已刪除詞語：%s", "不是你新增的詞語：%s"
resolveOptionsLocaleText.zhTW.listTitle, resolveOptionsLocaleText.zhTW.listEmpty = "你新增的詞語：%d個", "還沒有新增詞語。"
resolveOptionsLocaleText.zhTW.searchUsage = "用法：/bztr search 要搜尋的詞語"
resolveOptionsLocaleText.zhTW.searchNone = "詞典中未找到符合項目：%s"
resolveOptionsLocaleText.zhTW.searchTitle = "詞典搜尋結果（%s）：%d筆"
resolveOptionsLocaleText.zhTW.toggleOn = "聊天翻譯：已開啟"
resolveOptionsLocaleText.zhTW.toggleOff = "聊天翻譯：已關閉"
resolveOptionsLocaleText.zhTW.collectedTitle, resolveOptionsLocaleText.zhTW.collectedEmpty = "收集的未翻譯提示句子：%d個（Ctrl+C複製）", "還沒有收集到句子。"
resolveOptionsLocaleText.zhTW.help = "/bztr - 設定\n/bztr on|off - 開啟/關閉聊天翻譯\n/bztr lang <代碼|auto> - 切換目標語言\n/bztr en 句子 - 把你的訊息轉換為外語（en、de、fr、es、ru、zh、tw、ja、ko）\n/bztr search 詞語 - 搜尋內建詞典\n/bztr add 詞語=意思 - 新增自訂詞語\n/bztr del 詞語 - 刪除\n/bztr list - 自訂詞語列表\n/bztr unknown - 未登記的聊天表達\n/bztr collect - 未翻譯的提示句子\n/bztr status - 狀態\n/bztr test 句子 - 測試"
resolveOptionsLocaleText.zhTW.helpTitle = "指令列表"

resolveOptionsLocaleText.ko.commentsCopyTitle = "제보 페이지 주소 복사: Ctrl+C"
resolveOptionsLocaleText.ko.unknownSendHint = "Ctrl+C로 복사해 CurseForge 댓글 페이지(https://www.curseforge.com/wow/addons/bayzui-chat-translator/comments)에 제보하거나 사용자 사전에 추가할 수 있습니다."
resolveOptionsLocaleText.ko.unknownNotice = "번역하지 못한 채팅 표현이 %d개 모였습니다. %s 를 눌러 복사 후 제보해 주세요."
resolveOptionsLocaleText.ko.unknownNoticeLink = "[목록 복사]"
resolveOptionsLocaleText.ko.copiedDone = "복사했습니다! 붙여 넣으면 됩니다."
resolveOptionsLocaleText.en.commentsCopyTitle = "Copy report page URL: Ctrl+C"
resolveOptionsLocaleText.en.unknownSendHint = "Copy with Ctrl+C and post on the CurseForge comments page (https://www.curseforge.com/wow/addons/bayzui-chat-translator/comments) to report, or add to your custom dictionary."
resolveOptionsLocaleText.en.unknownNotice = "%d chat expressions could not be translated yet. Click %s to copy the list."
resolveOptionsLocaleText.en.unknownNoticeLink = "[Copy list]"
resolveOptionsLocaleText.en.copiedDone = "Copied! Now paste it."
resolveOptionsLocaleText.zhCN.unknownSendHint = "已收集的未登录聊天表达列表。按 Ctrl+C 可复制并添加到自定义词典。"
resolveOptionsLocaleText.zhCN.unknownNotice = "已收集到%d个未能翻译的聊天表达。点击%s复制列表。"
resolveOptionsLocaleText.zhCN.unknownNoticeLink = "[复制列表]"
resolveOptionsLocaleText.zhCN.copiedDone = "已复制！现在可以粘贴了。"
resolveOptionsLocaleText.zhTW.unknownSendHint = "已收集的未登錄聊天表達清單。按 Ctrl+C 可複製並加入自訂詞典。"
resolveOptionsLocaleText.zhTW.unknownNotice = "已收集到%d個未能翻譯的聊天表達。點擊%s複製清單。"
resolveOptionsLocaleText.zhTW.unknownNoticeLink = "[複製列表]"
resolveOptionsLocaleText.zhTW.copiedDone = "已複製！現在可以貼上了。"
resolveOptionsLocaleText.ja.unknownSendHint = "未登録のチャット表現一覧です。Ctrl+Cでコピーしてユーザー辞書に追加できます。"
resolveOptionsLocaleText.ja.unknownNotice = "翻訳できなかったチャット表現が%d個たまりました。%sを押してコピーできます。"
resolveOptionsLocaleText.ja.unknownNoticeLink = "[リストをコピー]"
resolveOptionsLocaleText.ja.copiedDone = "コピーしました！貼り付けてください。"
resolveOptionsLocaleText.ru.unknownSendHint = "Список непереведённых выражений чата. Скопируйте с помощью Ctrl+C."
resolveOptionsLocaleText.ru.unknownNotice = "Собрано непереведённых выражений чата: %d. Нажмите %s, чтобы скопировать список."
resolveOptionsLocaleText.ru.unknownNoticeLink = "[Копировать список]"
resolveOptionsLocaleText.ru.copiedDone = "Скопировано! Теперь вставьте."
resolveOptionsLocaleText.es.unknownSendHint = "Lista de expresiones del chat sin traducir. Copia con Ctrl+C."
resolveOptionsLocaleText.es.unknownNotice = "Hay %d expresiones del chat sin traducir. Pulsa %s para copiar la lista."
resolveOptionsLocaleText.es.unknownNoticeLink = "[Copiar lista]"
resolveOptionsLocaleText.es.copiedDone = "¡Copiado! Ahora pégalo."
resolveOptionsLocaleText.de.unknownSendHint = "Gesammelte nicht übersetzte Chat-Ausdrücke. Mit Strg+C kopieren."
resolveOptionsLocaleText.de.unknownNotice = "%d Chat-Ausdrücke konnten noch nicht übersetzt werden. Klicke %s, um die Liste zu kopieren."
resolveOptionsLocaleText.de.unknownNoticeLink = "[Liste kopieren]"
resolveOptionsLocaleText.de.copiedDone = "Kopiert! Jetzt einfügen."
resolveOptionsLocaleText.fr.unknownSendHint = "Expressions du chat non traduites. Copiez avec Ctrl+C."
resolveOptionsLocaleText.fr.unknownNotice = "%d expressions du chat n'ont pas encore pu être traduites. Cliquez sur %s pour copier la liste."
resolveOptionsLocaleText.fr.unknownNoticeLink = "[Copier la liste]"
resolveOptionsLocaleText.fr.copiedDone = "Copié ! Il ne reste qu'à coller."

for langCode, strings in pairs(resolveOptionsLocaleText) do
    local resolvedValue = ns.STR[langCode]
    if resolvedValue then
        for entryKey, entryValue in pairs(strings) do resolvedValue[entryKey] = entryValue end
    end
end
ns.SynchronizeTargetLanguage()

ns.STR.ko.outPad = "게임패드 화면에서는 채팅 입력창에 넣지 않습니다. 바꾼 문장: %s"
ns.STR.en.outPad = "With the gamepad UI on, the text is not put in the chat box. Converted: %s"
ns.STR.zhCN.outPad = "手柄界面下不会放入聊天输入框。转换结果：%s"
ns.STR.zhTW.outPad = "手把介面下不會放入聊天輸入框。轉換結果：%s"
if ns.STR.ja then ns.STR.ja.outPad = "ゲームパッドUIではチャット入力欄に入れません。変換結果：%s" end
ns.STR.ru.outPad = "В интерфейсе геймпада текст не вставляется в поле чата. Результат: %s"
ns.STR.es.outPad = "Con la interfaz de mando el texto no se pone en el cuadro de chat. Convertido: %s"
ns.STR.de.outPad = "Mit der Gamepad-Oberfläche wird der Text nicht ins Chatfeld gesetzt. Umgewandelt: %s"
ns.STR.fr.outPad = "Avec l'interface manette, le texte n'est pas mis dans la zone de discussion. Converti : %s"
ns.STR.de["resetIconPos"] = "Symbol- und Fensterposition zurücksetzen"
ns.STR.fr["resetIconPos"] = "Réinitialiser la position de l'icône et de la fenêtre"
ns.STR.es["resetIconPos"] = "Restablecer posición del icono y la ventana"
ns.STR.ru["resetIconPos"] = "Сбросить положение значка и окна"
ns.STR.zhCN["resetIconPos"] = "重置图标和窗口位置"
ns.STR.zhTW["resetIconPos"] = "重置圖示與視窗位置"
ns.STR.ja.resetIconPos = "アイコンとウィンドウの位置をリセット"
