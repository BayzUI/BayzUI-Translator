local ADDON, ns = ...

local TranslationEngine = ns.TranslationEngine or {}
ns.TranslationEngine = TranslationEngine

local L = setmetatable({}, { __index = function(_, k) return ns.L[k] end })

function TranslationEngine.hasSecret(v)
    if not issecretvalue then return false end
    local isCallOk, rowEntry = pcall(issecretvalue, v)
    return not isCallOk or rowEntry
end
ns.IsSecret = TranslationEngine.hasSecret
function TranslationEngine.safeString(v) return type(v) == "string" and not TranslationEngine.hasSecret(v) end

local byte, char, floor, find, sub, gsub, tconcat = string.byte, string.char, math.floor, string.find, string.sub, string.gsub, table.concat
local type, pairs, ipairs, tonumber, rawget, rawset, setmetatable = type, pairs, ipairs, tonumber, rawget, rawset, setmetatable

local function decodeUtf8(s, i)
    local b1 = byte(s, i)
    if not b1 then return nil, i end
    if b1 < 0x80 then return b1, i + 1 end
    local c2Val, c3Val, c4Val = byte(s, i + 1) or 128, byte(s, i + 2) or 128, byte(s, i + 3) or 128
    if b1 < 0xE0 then return (b1 % 32) * 64 + c2Val % 64, i + 2 end
    if b1 < 0xF0 then return (b1 % 16) * 4096 + (c2Val % 64) * 64 + c3Val % 64, i + 3 end
    return (b1 % 8) * 262144 + (c2Val % 64) * 4096 + (c3Val % 64) * 64 + c4Val % 64, i + 4
end
TranslationEngine.decodeUtf8Codepoint = decodeUtf8

local function encodeUtf8(cp)
    if cp < 0x80 then return char(cp) end
    if cp < 0x800 then return char(0xC0 + floor(cp / 64), 0x80 + cp % 64) end
    if cp < 0x10000 then
        return char(0xE0 + floor(cp / 4096), 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64)
    end
    return char(0xF0 + floor(cp / 262144), 0x80 + floor(cp / 4096) % 64, 0x80 + floor(cp / 64) % 64, 0x80 + cp % 64)
end
TranslationEngine.encodeUtf8Codepoint = encodeUtf8

local function normalizeCp(cp)
    if cp < 128 then
        if cp >= 65 and cp <= 90 then return cp + 32 end
        if cp == 96 then return 39 end
        return cp
    end
    if cp >= 0xFF01 and cp <= 0xFF5E then
        cp = cp - 0xFEE0
        if cp >= 65 and cp <= 90 then return cp + 32 end
        if cp == 96 then return 39 end
        return cp
    end
    if cp >= 0xC0 and cp <= 0xDE and cp ~= 0xD7 then return cp + 32 end
    if cp >= 0x0410 and cp <= 0x042F then return cp + 32 end
    if cp == 0x0401 or cp == 0x0451 then return 0x0435 end
    if cp == 0x3001 then return 44 end
    if cp == 0x3002 then return 46 end
    if cp == 0x2019 or cp == 0x2018 or cp == 0x02BC then return 39 end

    if (cp >= 0x3400 and cp <= 0x9FFF) or cp >= 0xF900 then
        local t2s = ns.T2S and ns.T2S[cp]
        if t2s then return t2s end
    end
    return cp
end
TranslationEngine.normalizeFullwidthCodepoint = normalizeCp

local function hasHan(cp)
    return (cp >= 0x3400 and cp <= 0x4DBF) or (cp >= 0x4E00 and cp <= 0x9FFF)
        or (cp >= 0xF900 and cp <= 0xFAFF) or (cp >= 0x20000 and cp <= 0x2FFFF)
end
local function hasKana(cp)
    return (cp >= 0x3040 and cp <= 0x30FF) or (cp >= 0x31F0 and cp <= 0x31FF) or (cp >= 0xFF66 and cp <= 0xFF9F)
end
local function hasHangul(cp)
    return (cp >= 0xAC00 and cp <= 0xD7AF) or (cp >= 0x1100 and cp <= 0x11FF) or (cp >= 0x3130 and cp <= 0x318F)
end
local function hasCyr(cp) return cp >= 0x0400 and cp <= 0x04FF end
local function hasLatin(cp) return (cp >= 97 and cp <= 122) or (cp >= 0xC0 and cp <= 0x24F) end
local function hasDigit(cp) return cp >= 48 and cp <= 57 end
TranslationEngine.hasHan = hasHan
TranslationEngine.hasKana = hasKana
TranslationEngine.hasHangul = hasHangul
TranslationEngine.hasCyr = hasCyr
TranslationEngine.hasLatin = hasLatin
TranslationEngine.hasDigit = hasDigit

local function segmentChatIntoTokens(text)
    local tokens, i, textLen = {}, 1, #text
    local cpsCp, cpsN, cpsS, cpsE = {}, {}, {}, {}
    local nCps = 0
    while i <= textLen do
        local cp, nextI = decodeUtf8(text, i)
        if not cp then break end
        nCps = nCps + 1
        cpsCp[nCps] = cp
        cpsN[nCps] = normalizeCp(cp)
        cpsS[nCps] = i
        cpsE[nCps] = nextI - 1
        i = nextI
    end
    local k, nTokens, hasSlash = 1, 0, false
    while k <= nCps do
        local ncVal = cpsN[k]
        if hasHan(ncVal) or hasKana(ncVal) or hasHangul(ncVal) then
            local sText = sub(text, cpsS[k], cpsE[k])
            local keyText = (ncVal == cpsCp[k]) and sText or encodeUtf8(ncVal)
            nTokens = nTokens + 1
            tokens[nTokens] = { kind = "cjk", text = sText, key = keyText }
            k = k + 1
        elseif hasLatin(ncVal) or hasCyr(ncVal) or hasDigit(ncVal) then
            local kStart, changed = k, false
            while k <= nCps do
                local dnVal = cpsN[k]
                local inWord = hasLatin(dnVal) or hasCyr(dnVal) or hasDigit(dnVal)
                if not inWord and k > kStart then
                    local nxN = cpsN[k + 1]
                    local prevN = cpsN[k - 1]
                    if dnVal == 47 then
                        inWord = true
                    elseif dnVal == 45 or dnVal == 39 then
                        inWord = nxN ~= nil and (hasLatin(nxN) or hasCyr(nxN))
                    elseif dnVal == 46 then
                        inWord = (prevN ~= nil and hasDigit(prevN) and nxN ~= nil and hasDigit(nxN))
                    end
                end
                if not inWord then break end
                if dnVal ~= cpsCp[k] then changed = true end
                k = k + 1
            end
            local rawText = sub(text, cpsS[kStart], cpsE[k - 1])
            local keyText
            if not changed then
                keyText = rawText
            else
                local lookupKey, lk = {}, 0
                for idx = kStart, k - 1 do
                    lk = lk + 1
                    local dn = cpsN[idx]
                    lookupKey[lk] = (dn == cpsCp[idx]) and sub(text, cpsS[idx], cpsE[idx]) or encodeUtf8(dn)
                end
                keyText = tconcat(lookupKey)
            end
            nTokens = nTokens + 1
            tokens[nTokens] = { kind = "word", text = rawText, key = keyText }
        elseif ncVal == 32 or ncVal == 9 or ncVal == 10 or ncVal == 13 or ncVal == 0xA0 or ncVal == 0x3000 then
            if nTokens == 0 or tokens[nTokens].kind ~= "space" then
                nTokens = nTokens + 1
                tokens[nTokens] = { kind = "space", text = " ", key = " " }
            end
            k = k + 1
        else
            local sText, keyText
            if ncVal < 128 then
                sText = char(ncVal)
                keyText = sText
                if ncVal == 47 then hasSlash = true end
            else
                sText = sub(text, cpsS[k], cpsE[k])
                keyText = (ncVal == cpsCp[k]) and sText or encodeUtf8(ncVal)
            end
            nTokens = nTokens + 1
            tokens[nTokens] = { kind = "other", text = sText, key = keyText }
            k = k + 1
        end
    end

    if not hasSlash then return tokens end
    local merged, subIndex, m = {}, 1, 0
    while subIndex <= nTokens do
        local resolvedValue, nxVal = tokens[subIndex], tokens[subIndex + 1]
        if resolvedValue.key == "/" and nxVal and nxVal.kind == "word" and (nxVal.key == "w" or nxVal.key == "whisper") then
            m = m + 1
            merged[m] = { kind = "word", text = resolvedValue.text .. nxVal.text, key = "/" .. nxVal.key }
            subIndex = subIndex + 2
        else
            m = m + 1
            merged[m] = resolvedValue
            subIndex = subIndex + 1
        end
    end
    return merged
end
TranslationEngine.segmentChatIntoTokens = segmentChatIntoTokens

local activeLanguageDict = {}
local resolveMaxLen = {}
local compiledLangs = {}
local normKeyCache, normLenCache, normCacheCount = {}, {}, 0

local scCp, scN, scS, scE, scOut, scWord = {}, {}, {}, {}, {}, {}

local function computeNormKey(term)
    local tLen = #term
    if tLen == 0 then return "", 0 end
    local b1 = byte(term, 1)
    if b1 < 128 then
        if b1 ~= 32 and byte(term, tLen) ~= 32 and not find(term, "  ", 1, true) then
            if not find(term, "[^a-z0-9 ]") then
                if not find(term, " ", 1, true) then
                    return term, 1
                end
                local _, spaces = gsub(term, " ", " ")
                return term, spaces * 2 + 1
            elseif not find(term, "[^a-zA-Z0-9 ]") then
                local low = term:lower()
                if not find(low, " ", 1, true) then
                    return low, 1
                end
                local _, spaces = gsub(low, " ", " ")
                return low, spaces * 2 + 1
            end
        end
    elseif b1 >= 234 and b1 <= 237 then
        local pos, tokCount, prevSpace, ok = 1, 0, false, true
        while pos <= tLen do
            local c1 = byte(term, pos)
            if c1 == 32 then
                if pos == 1 or pos == tLen or prevSpace then ok = false; break end
                prevSpace = true
                tokCount = tokCount + 1
                pos = pos + 1
            elseif c1 >= 234 and c1 <= 237 and pos + 2 <= tLen then
                local c2, c3 = byte(term, pos + 1), byte(term, pos + 2)
                if c2 >= 128 and c2 <= 191 and c3 >= 128 and c3 <= 191
                    and (c1 > 234 or c2 >= 176)
                    and (c1 < 237 or c2 < 158 or (c2 == 158 and c3 <= 175)) then
                    prevSpace = false
                    tokCount = tokCount + 1
                    pos = pos + 3
                else
                    ok = false; break
                end
            else
                ok = false; break
            end
        end
        if ok then return term, tokCount end
    elseif b1 == 208 or b1 == 209 then
        local pos, spaces, prevSpace, ok = 1, 0, false, true
        while pos <= tLen do
            local c1 = byte(term, pos)
            if c1 == 32 then
                if pos == 1 or pos == tLen or prevSpace then ok = false; break end
                prevSpace = true
                spaces = spaces + 1
                pos = pos + 1
            elseif pos + 1 <= tLen then
                local c2 = byte(term, pos + 1)
                if (c1 == 208 and c2 >= 176 and c2 <= 191) or (c1 == 209 and c2 >= 128 and c2 <= 143) then
                    prevSpace = false
                    pos = pos + 2
                else
                    ok = false; break
                end
            else
                ok = false; break
            end
        end
        if ok then return term, spaces * 2 + 1 end
    end
    local i, nCps = 1, 0
    while i <= tLen do
        local cp, nextI = decodeUtf8(term, i)
        if not cp then break end
        nCps = nCps + 1
        scCp[nCps] = cp
        scN[nCps] = normalizeCp(cp)
        scS[nCps] = i
        scE[nCps] = nextI - 1
        i = nextI
    end
    local k, np = 1, 0
    while k <= nCps do
        local ncVal = scN[k]
        if hasHan(ncVal) or hasKana(ncVal) or hasHangul(ncVal) then
            np = np + 1
            scOut[np] = (ncVal == scCp[k]) and sub(term, scS[k], scE[k]) or encodeUtf8(ncVal)
            k = k + 1
        elseif hasLatin(ncVal) or hasCyr(ncVal) or hasDigit(ncVal) then
            local kStart, changed = k, false
            while k <= nCps do
                local dnVal = scN[k]
                local inWord = hasLatin(dnVal) or hasCyr(dnVal) or hasDigit(dnVal)
                if not inWord and k > kStart then
                    local nxN = (k < nCps) and scN[k + 1] or nil
                    local prevN = scN[k - 1]
                    if dnVal == 47 then
                        inWord = true
                    elseif dnVal == 45 or dnVal == 39 then
                        inWord = nxN ~= nil and (hasLatin(nxN) or hasCyr(nxN))
                    elseif dnVal == 46 then
                        inWord = (prevN ~= nil and hasDigit(prevN) and nxN ~= nil and hasDigit(nxN))
                    end
                end
                if not inWord then break end
                if dnVal ~= scCp[k] then changed = true end
                k = k + 1
            end
            local keyText
            if not changed then
                keyText = sub(term, scS[kStart], scE[k - 1])
            else
                local lk = 0
                for idx = kStart, k - 1 do
                    lk = lk + 1
                    local dn = scN[idx]
                    scWord[lk] = (dn == scCp[idx]) and sub(term, scS[idx], scE[idx]) or encodeUtf8(dn)
                end
                keyText = tconcat(scWord, "", 1, lk)
            end
            if np > 0 and scOut[np] == "/" and (keyText == "w" or keyText == "whisper") then
                scOut[np] = "/" .. keyText
            else
                np = np + 1
                scOut[np] = keyText
            end
        elseif ncVal == 32 or ncVal == 9 or ncVal == 10 or ncVal == 13 or ncVal == 0xA0 or ncVal == 0x3000 then
            if np > 0 and scOut[np] ~= " " then
                np = np + 1
                scOut[np] = " "
            end
            k = k + 1
        else
            np = np + 1
            if ncVal < 128 then
                scOut[np] = char(ncVal)
            else
                scOut[np] = (ncVal == scCp[k]) and sub(term, scS[k], scE[k]) or encodeUtf8(ncVal)
            end
            k = k + 1
        end
    end
    while np > 0 and scOut[np] == " " do np = np - 1 end
    if np == 0 then return "", 0 end
    if np == 1 then return scOut[1], 1 end
    return tconcat(scOut, "", 1, np), np
end

function TranslationEngine.resolveNormKey(term)
    local cachedKey = normKeyCache[term]
    if cachedKey ~= nil then
        return cachedKey, normLenCache[term]
    end
    local resKey, resLen = computeNormKey(term)
    if #term <= 160 then
        if normCacheCount > 4096 then
            wipe(normKeyCache)
            wipe(normLenCache)
            normCacheCount = 0
        end
        normKeyCache[term] = resKey
        normLenCache[term] = resLen
        normCacheCount = normCacheCount + 1
    end
    return resKey, resLen
end

local function trimFast(s)
    local n = #s
    if n == 0 then return s end
    local b1, b2 = byte(s, 1), byte(s, n)
    if b1 <= 32 or b2 <= 32 then
        return (gsub(gsub(s, "^%s+", ""), "%s+$", ""))
    end
    return s
end

local function ensureLanguageDict(langCode)
    if compiledLangs[langCode] then
        return rawget(activeLanguageDict, langCode)
    end
    local rawMap = ns.RawGlossary
    local raw = rawMap and rawMap[langCode]
    if not raw then
        return rawget(activeLanguageDict, langCode)
    end
    compiledLangs[langCode] = true
    rawMap[langCode] = nil
    local dataEntry, maxLen = {}, 1
    local pos, rawLen = 1, #raw
    while pos <= rawLen do
        local lineEnd = find(raw, "\n", pos, true)
        local nextPos
        if lineEnd then
            nextPos = lineEnd + 1
            if lineEnd > pos and byte(raw, lineEnd - 1) == 13 then
                lineEnd = lineEnd - 1
            end
        else
            lineEnd = rawLen + 1
            nextPos = rawLen + 1
        end
        if lineEnd > pos then
            local eq1 = find(raw, "=", pos, true)
            if eq1 and eq1 > pos and eq1 < lineEnd then
                local eq2 = find(raw, "=", eq1 + 1, true)
                if eq2 and eq2 < lineEnd then
                    local needsTrim = (byte(raw, pos) <= 32) or (byte(raw, eq1 - 1) <= 32)
                        or (eq2 > eq1 + 1 and (byte(raw, eq1 + 1) <= 32 or byte(raw, eq2 - 1) <= 32))
                        or (lineEnd - 1 > eq2 and (byte(raw, eq2 + 1) <= 32 or byte(raw, lineEnd - 1) <= 32))
                    if not needsTrim then
                        local term = sub(raw, pos, eq1 - 1)
                        local lookupKey, strLength = computeNormKey(term)
                        dataEntry[lookupKey] = sub(raw, pos, lineEnd - 1)
                        if strLength > maxLen then maxLen = strLength end
                    else
                        local term = trimFast(sub(raw, pos, eq1 - 1))
                        if term ~= "" then
                            local koVal = trimFast(sub(raw, eq1 + 1, eq2 - 1))
                            local enVal = trimFast(sub(raw, eq2 + 1, lineEnd - 1))
                            local lookupKey, strLength = computeNormKey(term)
                            dataEntry[lookupKey] = term .. "=" .. koVal .. "=" .. enVal
                            if strLength > maxLen then maxLen = strLength end
                        end
                    end
                end
            end
        end
        pos = nextPos
    end
    rawset(activeLanguageDict, langCode, dataEntry)
    rawset(resolveMaxLen, langCode, maxLen)
    return dataEntry
end
TranslationEngine.ensureLanguageDict = ensureLanguageDict

setmetatable(activeLanguageDict, {
    __index = function(_, langCode)
        return ensureLanguageDict(langCode)
    end,
})
setmetatable(resolveMaxLen, {
    __index = function(_, langCode)
        ensureLanguageDict(langCode)
        return rawget(resolveMaxLen, langCode)
    end,
})

function TranslationEngine.compileLanguageDictionaries()
    if not ns.RawGlossary then return end
    local pending = {}
    for langCode in pairs(ns.RawGlossary) do
        pending[#pending + 1] = langCode
    end
    for idx = 1, #pending do
        ensureLanguageDict(pending[idx])
    end
end
ns.Dict = activeLanguageDict
ns.DictMaxLen = resolveMaxLen
ns.NormalizeGlossaryLookupKey = TranslationEngine.resolveNormKey

function TranslationEngine.resolveTermMeaning(e, target)
    local koVal, enVal
    if type(e) == "string" then
        local e1 = find(e, "=", 1, true)
        local e2 = e1 and find(e, "=", e1 + 1, true)
        if not e2 then return "" end
        koVal = sub(e, e1 + 1, e2 - 1)
        enVal = sub(e, e2 + 1)
    else
        if e.custom then return e.custom end
        koVal, enVal = e[1], e[2]
    end
    if enVal == "" and koVal == "" then return "" end
    if target == "ko" then return koVal ~= "" and koVal or enVal end
    if target == "en" or enVal == "" then return enVal ~= "" and enVal or koVal end
    local translationMap = ns.TR and ns.TR[target]
    local lower = enVal:lower()
    local v = translationMap and translationMap[lower]
    if not v and target == "zhTW" and ns.TR and ns.TR.zhCN then v = ns.TR.zhCN[lower] end
    return v or enVal
end
ns.LookupGlossaryTranslation = TranslationEngine.resolveTermMeaning

local SPANISH_STRONG_WORDS = {buscas=true,busques=true,prepararte=true,lanzamiento=true,recluta=true,latinos=true,unite=true,preparate=true,busco=true,buscamos=true,vendo=true,compro=true,necesito=true,necesitamos=true,puedes=true,tienes=true,tenemos=true,quiero=true,queremos=true,invitarme=true,["invítame"]=true,sanador=true,sanadores=true,tanque=true,mazmorra=true,hermandad=true,gracias=true,hola=true}
local SPANISH_MARKER_WORDS = {para=true,quiero=true,con=true,por=true,favor=true,grupo=true,["misión"]=true,misiones=true,["maná"]=true,["raíz"]=true,terrenal=true,alguien=true,puedo=true}
local DE_FR_LANGS = { "de", "fr" }
local ZH_CLASS_ABBR = { fm=true, t=true, n=true, dps=true, dz=true, fs=true, lr=true, ms=true, qs=true, sm=true, ss=true, xd=true, zs=true }

local GERMAN_STRONG_WORDS = {ich=true,nicht=true,und=true,auch=true,noch=true,schon=true,jetzt=true,bitte=true,danke=true,
    suche=true,suchen=true,brauche=true,brauchen=true,jemand=true,gruppe=true,heiler=true,kein=true,keine=true,wir=true,
    ihr=true,bist=true,habe=true,hab=true,gerne=true,genau=true,nochmal=true,mich=true,dich=true,sind=true,kann=true,
    ["könnt"]=true,["möchte"]=true,["für"]=true,["über"]=true,gleich=true,muss=true,komme=true,kommt=true,ist=true,
    oder=true,aber=true,dann=true,nein=true,leute=true,gilde=true,schlachtzug=true,hallo=true,guten=true,sucht=true,
    kurz=true,wieder=true,vielleicht=true,warum=true,weil=true,bisschen=true,einen=true,einem=true,einer=true,nur=true}
local GERMAN_MARKER_WORDS = {der=true,das=true,ein=true,eine=true,mit=true,zu=true,auf=true,bin=true,gut=true,mal=true,
    wie=true,wer=true,ja=true,dem=true,wo=true,heute=true}
local FRENCH_STRONG_WORDS = {je=true,pas=true,avec=true,merci=true,cherche=true,cherchons=true,groupe=true,["ça"]=true,
    ["très"]=true,vous=true,nous=true,oui=true,salut=true,viens=true,veux=true,peux=true,veut=true,peut=true,suis=true,
    mais=true,bonjour=true,bonsoir=true,aussi=true,donc=true,quoi=true,besoin=true,soigneur=true,donjon=true,guilde=true,
    dans=true,une=true,["déjà"]=true,["être"]=true,faut=true,["j'ai"]=true,["c'est"]=true,["qu'un"]=true,["quelqu'un"]=true,
    cette=true,beaucoup=true,toujours=true,rien=true,votre=true,notre=true,leur=true,sommes=true,["êtes"]=true,avez=true,avons=true}
local FRENCH_MARKER_WORDS = {les=true,des=true,de=true,qui=true,bon=true,va=true,du=true,
    ma=true,il=true,pour=true,tout=true,fait=true,ce=true}
local GERMAN_LETTERS = "\195[\164\182\188\159\132\150\156]"
local FRENCH_LETTERS = "\195[\168\170\160\167\185\162\174\180\187\171\175]"

local function latinNeighbourLang(text, tokens)
    local de, fr = 0, 0
    local seen = {}
    for _, token in ipairs(tokens) do
        local key = token.key
        if key and not seen[key] then
            seen[key] = true
            if GERMAN_STRONG_WORDS[key] then de = de + 2 elseif GERMAN_MARKER_WORDS[key] then de = de + 1 end
            if FRENCH_STRONG_WORDS[key] then fr = fr + 2 elseif FRENCH_MARKER_WORDS[key] then fr = fr + 1 end
        end
    end
    local lower = text:lower()
    if lower:find(GERMAN_LETTERS) then de = de + 2 end
    if lower:find(FRENCH_LETTERS) then fr = fr + 2 end
    if de >= 2 and de > fr then return "de", de, fr end
    if fr >= 2 and fr > de then return "fr", de, fr end
    return nil, de, fr
end

function TranslationEngine.detectDominantScriptLang(text)
    local han, kana, hangul, cyr, lat = 0, 0, 0, 0, 0
    local i, nodeEntry = 1, #text
    while i <= nodeEntry do
        local cp, subIndex = decodeUtf8(text, i)
        if not cp then break end
        cp = normalizeCp(cp)
        if hasHangul(cp) then hangul = hangul + 1
        elseif hasKana(cp) then kana = kana + 1
        elseif hasHan(cp) then han = han + 1
        elseif hasCyr(cp) then cyr = cyr + 1
        elseif hasLatin(cp) then lat = lat + 1 end
        i = subIndex
    end
    if hangul > 0 and hangul >= han + kana + cyr then return "ko" end
    if kana > 0 then return "ja" end
    if han > 0 then
        local lookupKey = TranslationEngine.resolveNormKey(text)
        if not (activeLanguageDict.zh and activeLanguageDict.zh[lookupKey])
            and (#lookupKey <= 24 or rawget(activeLanguageDict, "ja"))
            and activeLanguageDict.ja and activeLanguageDict.ja[lookupKey] then
            return "ja"
        end
        return "zh"
    end
    if cyr > 0 then return "ru" end
    if lat >= 2 and hangul == 0 then
        local lookupKey = TranslationEngine.resolveNormKey(text)
        local english = activeLanguageDict.en or {}
        local inEnglish = english[lookupKey] ~= nil

        if not inEnglish and activeLanguageDict.es and activeLanguageDict.es[lookupKey] then return "es" end

        local lower = text:lower()
        local tokens = segmentChatIntoTokens(text)
        local _, deScore, frScore = latinNeighbourLang(text, tokens)
        local notEnglish = false
        for _, token in ipairs(tokens) do
            if token.kind == "word" and token.key ~= "" and not english[token.key] then
                notEnglish = true
                break
            end
        end
        local several = find(lookupKey, "%s") ~= nil
        local onlyIn
        if not inEnglish then
            for _, code in ipairs(DE_FR_LANGS) do
                if (not several or lower:find(code == "de" and GERMAN_LETTERS or FRENCH_LETTERS)
                    or notEnglish or (code == "de" and deScore or frScore) >= 1)
                    and activeLanguageDict[code] and activeLanguageDict[code][lookupKey] then
                    onlyIn = onlyIn == nil and code or false
                end
            end
        end
        if onlyIn then return onlyIn end
        local score = 0
        for _, token in ipairs(tokens) do
            if SPANISH_STRONG_WORDS[token.key] then return "es" end
            if SPANISH_MARKER_WORDS[token.key] then score = score + 1 end
        end
        local neighbour = latinNeighbourLang(text, tokens)
        if neighbour then return neighbour end
        if score >= 2 then return "es" end
        return "en"
    end
    return nil
end
ns.DetectDominantScriptLanguage = TranslationEngine.detectDominantScriptLang

local PATTERN_LOCALES = {
    ["%1 gold"] = { ja = "%1ゴールド", es = "%1 oro", de = "%1 Gold", fr = "%1 or" },
    ["%1 silver"] = { ja = "%1シルバー", es = "%1 plata", de = "%1 Silber", fr = "%1 argent" },
    ["%1 copper"] = { ja = "%1カッパー", es = "%1 cobre", de = "%1 Kupfer", fr = "%1 cuivre" },
    ["%1k"] = { ja = "%1k", es = "%1k", de = "%1k", fr = "%1k" },
    ["%1k gold"] = { ja = "%1kゴールド", es = "%1k oro", de = "%1k Gold", fr = "%1k or" },
    ["%1 x10k"] = { ja = "%1万", es = "%1 x10k", de = "%1 x10k", fr = "%1 x10k" },
    ["x%1"] = { ja = "%1個", es = "x%1", de = "%1x", fr = "x%1" },
    ["level %1"] = { ja = "Lv%1", es = "nivel %1", de = "Stufe %1", fr = "niveau %1" },
    ["need %1 more"] = { ja = "あと%1人募集", es = "faltan %1", de = "suche noch %1", fr = "cherche encore %1" },
    ["need %1"] = { ja = "%1人必要", es = "necesito %1", de = "brauche %1", fr = "besoin de %1" },
    ["%1-man"] = { ja = "%1人用", es = "de %1", de = "%1er", fr = "%1 joueurs" },
    ["%1 min"] = { ja = "%1分", es = "%1 min", de = "%1 Min.", fr = "%1 min" },
    ["%1 sec"] = { ja = "%1秒", es = "%1 seg", de = "%1 Sek.", fr = "%1 s" },
    ["around %1"] = { ja = "%1前後", es = "unos %1", de = "ca. %1", fr = "environ %1" },
    ["%1 PM"] = { ja = "午後%1時", es = "%1 PM", de = "%1 Uhr (nachm.)", fr = "%1h (après-midi)" },
    ["%1 AM"] = { ja = "午前%1時", es = "%1 AM", de = "%1 Uhr (vorm.)", fr = "%1h (matin)" },
    ["%1st"] = { ja = "第%1", es = "%1.º", de = "%1.", fr = "%1er" },
    ["%1nd"] = { ja = "第%1", es = "%1.º", de = "%1.", fr = "%1e" },
    ["%1rd"] = { ja = "第%1", es = "%1.º", de = "%1.", fr = "%1e" },
    ["%1th"] = { ja = "第%1", es = "%1.º", de = "%1.", fr = "%1e" },
    ["rank %1"] = { ja = "ランク%1", es = "rango %1", de = "Rang %1", fr = "rang %1" },
}
function TranslationEngine.platformHelper(pat, koVal, enVal, zhCN, zhTW, ru, src)
    local extra = (ns.PatternLocales and ns.PatternLocales[enVal]) or PATTERN_LOCALES[enVal] or {}
    return { pat, { ko = koVal, en = enVal, zhCN = zhCN, zhTW = zhTW, ru = ru, ja = extra.ja, es = extra.es, de = extra.de, fr = extra.fr }, src }
end
local PATTERNS = {
    TranslationEngine.platformHelper("^(%d[%d%.]*)g$", "%1골드", "%1 gold", "%1金", "%1金", "%1 золотых"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)gold$", "%1골드", "%1 gold", "%1金", "%1金", "%1 золотых"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)s$", "%1실버", "%1 silver", "%1银", "%1銀", "%1 серебра"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)c$", "%1코퍼", "%1 copper", "%1铜", "%1銅", "%1 меди"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)k$", "%1천", "%1k", "%1千", "%1千", "%1 тыс."),
    TranslationEngine.platformHelper("^(%d[%d%.]*)kg$", "%1천 골드", "%1k gold", "%1千金", "%1千金", "%1 тыс. золотых"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)w$", "%1만", "%1 x10k", "%1万", "%1萬", "%1 x10 тыс.", "zh"),
    TranslationEngine.platformHelper("^x(%d+)$", "%1개", "x%1", "%1个", "%1個", "%1 шт."),
    TranslationEngine.platformHelper("^(%d+)x$", "%1개", "x%1", "%1个", "%1個", "%1 шт."),
    TranslationEngine.platformHelper("^lvl(%d+)$", "레벨 %1", "level %1", "%1级", "%1級", "%1 ур."),
    TranslationEngine.platformHelper("^lv(%d+)$", "레벨 %1", "level %1", "%1级", "%1級", "%1 ур."),
    TranslationEngine.platformHelper("^level(%d+)$", "레벨 %1", "level %1", "%1级", "%1級", "%1 ур."),
    TranslationEngine.platformHelper("^lf(%d+)m$", "%1명 구함", "need %1 more", "缺%1人", "缺%1人", "нужно ещё %1"),
    TranslationEngine.platformHelper("^need(%d+)$", "%1명 필요", "need %1", "需要%1人", "需要%1人", "нужно %1"),
    TranslationEngine.platformHelper("^(%d+)m$", "%1명", "%1-man", "%1人", "%1人", "%1 чел."),
    TranslationEngine.platformHelper("^(%d+)man$", "%1인", "%1-man", "%1人", "%1人", "на %1"),
    TranslationEngine.platformHelper("^(%d+)min$", "%1분", "%1 min", "%1分钟", "%1分鐘", "%1 мин"),
    TranslationEngine.platformHelper("^(%d+)mins$", "%1분", "%1 min", "%1分钟", "%1分鐘", "%1 мин"),
    TranslationEngine.platformHelper("^(%d+)sec$", "%1초", "%1 sec", "%1秒", "%1秒", "%1 сек"),
    TranslationEngine.platformHelper("^(%d+)ish$", "%1쯤", "around %1", "%1左右", "%1左右", "около %1"),
    TranslationEngine.platformHelper("^(%d+)pm$", "오후 %1시", "%1 PM", "下午%1点", "下午%1點", "%1 вечера"),
    TranslationEngine.platformHelper("^(%d+)am$", "오전 %1시", "%1 AM", "上午%1点", "上午%1點", "%1 утра"),
    TranslationEngine.platformHelper("^(%d+)st$", "%1번째", "%1st", "第%1", "第%1", "%1-й"),
    TranslationEngine.platformHelper("^(%d+)nd$", "%1번째", "%1nd", "第%1", "第%1", "%1-й"),
    TranslationEngine.platformHelper("^(%d+)rd$", "%1번째", "%1rd", "第%1", "第%1", "%1-й"),
    TranslationEngine.platformHelper("^(%d+)th$", "%1번째", "%1th", "第%1", "第%1", "%1-й"),
    TranslationEngine.platformHelper("^r(%d+)$", "%1계급", "rank %1", "%1级军衔", "%1級軍銜", "ранг %1"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)г$", "%1골드", "%1 gold", "%1金", "%1金", "%1 золотых", "ru"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)з$", "%1골드", "%1 gold", "%1金", "%1金", "%1 золотых", "ru"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)с$", "%1실버", "%1 silver", "%1银", "%1銀", "%1 серебра", "ru"),
    TranslationEngine.platformHelper("^(%d[%d%.]*)к$", "%1천", "%1k", "%1千", "%1千", "%1 тыс.", "ru"),
    TranslationEngine.platformHelper("^(%d+)лвл$", "레벨 %1", "level %1", "%1级", "%1級", "%1 ур.", "ru"),
    TranslationEngine.platformHelper("^(%d+)ур$", "레벨 %1", "level %1", "%1级", "%1級", "%1 ур.", "ru"),
}

function TranslationEngine.matchChatPhrasePattern(lookupKey, langCode, target)
    target = target or ns.ResolveTargetLanguageCode()

    if langCode == "en" then
        local base = lookupKey:match("^invv+$") and "inv" or lookupKey:match("^anyyy+$") and "any"
        local entry = base and activeLanguageDict.en and activeLanguageDict.en[base]
        if entry then return TranslationEngine.resolveTermMeaning(entry, target) end
    end
    for _, anchorTarget in ipairs(PATTERNS) do
        if not anchorTarget[3] or anchorTarget[3] == langCode then
            local outputList, nodeEntry = lookupKey:gsub(anchorTarget[1], anchorTarget[2][target] or anchorTarget[2].en)
            if nodeEntry > 0 then return outputList end
        end
    end
end
ns.MatchChatPhrasePattern = TranslationEngine.matchChatPhrasePattern

function TranslationEngine.lookup(dicts, lookupKey)
    for _, dataEntry in ipairs(dicts) do
        local e = dataEntry and dataEntry[lookupKey]
        if e then return e end
    end
end

function TranslationEngine.resolveSlashMeaning(lookupKey, langCode, target)

    if lookupKey:sub(-1) == "/" and lookupKey:sub(-2) ~= "//" then lookupKey = lookupKey:sub(1, -2) end
    if not lookupKey:find("/", 1, true) or lookupKey:find(":", 1, true)
        or lookupKey:sub(1,1) == "/" or lookupKey:sub(-1) == "/" or lookupKey:find("//",1,true) then return end
    local meanings = {}
    local d1 = activeLanguageDict[langCode]
    local d2 = (langCode ~= "en") and activeLanguageDict.en or nil
    for part in lookupKey:gmatch("[^/]+") do
        local entry = (d1 and d1[part]) or (d2 and d2[part])
        local value = entry and TranslationEngine.resolveTermMeaning(entry, target) or TranslationEngine.matchChatPhrasePattern(part, langCode, target)
        if not value or value == "" then return end
        meanings[#meanings+1] = value
        if #meanings > 5 then return end
    end
    if #meanings >= 2 then return table.concat(meanings, "/") end
end
ns.LookupSlashCompoundTranslation = TranslationEngine.resolveSlashMeaning

local REPEAT_JAMO = { "ㅋ", "ㅎ", "ㅠ", "ㅜ", "ㄷ", "ㅡ" }
function TranslationEngine.collapseKo(text)
    for _, subIndex in ipairs(REPEAT_JAMO) do
        local three = subIndex .. subIndex .. subIndex
        while text:find(three, 1, true) do
            text = text:gsub(three, subIndex .. subIndex)
        end
    end
    return text
end

local KEY_JAMO = {
    q="ㅂ", w="ㅈ", e="ㄷ", r="ㄱ", t="ㅅ", y="ㅛ", u="ㅕ", i="ㅑ", o="ㅐ", p="ㅔ",
    a="ㅁ", s="ㄴ", d="ㅇ", f="ㄹ", g="ㅎ", h="ㅗ", j="ㅓ", k="ㅏ", l="ㅣ",
    z="ㅋ", x="ㅌ", c="ㅊ", v="ㅍ", b="ㅠ", n="ㅜ", m="ㅡ",
    Q="ㅃ", W="ㅉ", E="ㄸ", R="ㄲ", T="ㅆ", O="ㅒ", P="ㅖ",
}
function TranslationEngine.findSequenceMatchIndex(list)
    local resolvedValue = {}
    for i, v in ipairs(list) do resolvedValue[v] = i - 1 end
    return resolvedValue
end
local CHO = TranslationEngine.findSequenceMatchIndex({ "ㄱ","ㄲ","ㄴ","ㄷ","ㄸ","ㄹ","ㅁ","ㅂ","ㅃ","ㅅ","ㅆ","ㅇ","ㅈ","ㅉ","ㅊ","ㅋ","ㅌ","ㅍ","ㅎ" })
local JUNG = TranslationEngine.findSequenceMatchIndex({ "ㅏ","ㅐ","ㅑ","ㅒ","ㅓ","ㅔ","ㅕ","ㅖ","ㅗ","ㅘ","ㅙ","ㅚ","ㅛ","ㅜ","ㅝ","ㅞ","ㅟ","ㅠ","ㅡ","ㅢ","ㅣ" })
local JONG = TranslationEngine.findSequenceMatchIndex({ "", "ㄱ","ㄲ","ㄳ","ㄴ","ㄵ","ㄶ","ㄷ","ㄹ","ㄺ","ㄻ","ㄼ","ㄽ","ㄾ","ㄿ","ㅀ","ㅁ","ㅂ","ㅄ","ㅅ","ㅆ","ㅇ","ㅈ","ㅊ","ㅋ","ㅌ","ㅍ","ㅎ" })
local VOWEL_PAIR = { ["ㅗㅏ"]="ㅘ", ["ㅗㅐ"]="ㅙ", ["ㅗㅣ"]="ㅚ", ["ㅜㅓ"]="ㅝ", ["ㅜㅔ"]="ㅞ", ["ㅜㅣ"]="ㅟ", ["ㅡㅣ"]="ㅢ" }
local FINAL_PAIR = { ["ㄱㅅ"]="ㄳ", ["ㄴㅈ"]="ㄵ", ["ㄴㅎ"]="ㄶ", ["ㄹㄱ"]="ㄺ", ["ㄹㅁ"]="ㄻ", ["ㄹㅂ"]="ㄼ",
    ["ㄹㅅ"]="ㄽ", ["ㄹㅌ"]="ㄾ", ["ㄹㅍ"]="ㄿ", ["ㄹㅎ"]="ㅀ", ["ㅂㅅ"]="ㅄ" }

function TranslationEngine.assembleHangulFromQwerty(word)
    local jamo = {}
    for chVal in word:gmatch(".") do
        local subIndex = KEY_JAMO[chVal] or KEY_JAMO[chVal:lower()]
        if not subIndex then return nil end
        jamo[#jamo + 1] = subIndex
    end
    local outputList, i, nodeEntry = {}, 1, #jamo
    local function hasV(x) return x and JUNG[x] ~= nil end
    while i <= nodeEntry do
        local themeColor, v = jamo[i], jamo[i + 1]
        if not CHO[themeColor] or not hasV(v) then return nil end
        i = i + 2
        if hasV(jamo[i]) and VOWEL_PAIR[v .. jamo[i]] then v = VOWEL_PAIR[v .. jamo[i]]; i = i + 1 end
        local windowFrame = ""
        local alphaVal, buttonWidget = jamo[i], jamo[i + 1]
        if alphaVal and not hasV(alphaVal) and not hasV(buttonWidget) and JONG[alphaVal] then
            windowFrame = alphaVal; i = i + 1
            local c2Val = jamo[i]
            if c2Val and not hasV(c2Val) and not hasV(jamo[i + 1]) and FINAL_PAIR[windowFrame .. c2Val] then windowFrame = FINAL_PAIR[windowFrame .. c2Val]; i = i + 1 end
        end
        outputList[#outputList + 1] = TranslationEngine.encodeUtf8Codepoint(0xAC00 + (CHO[themeColor] * 21 + JUNG[v]) * 28 + JONG[windowFrame])
    end
    if #outputList < 2 then return nil end
    return table.concat(outputList)
end
ns.AssembleHangulFromQwerty = TranslationEngine.assembleHangulFromQwerty

local PARTY_COUNT = {
    ko = "%d명 있음, %d명 구함", en = "have %d, need %d", zhCN = "已有%d人，缺%d人", zhTW = "已有%d人，缺%d人",
    ja = "%d人いる・あと%d人", ru = "есть %d, нужно ещё %d", es = "somos %d, faltan %d",
    de = "%d vorhanden, %d gesucht", fr = "%d présents, cherche %d",
}

local recruitmentMarkers = {
    ["nábor"]=true, ["hledáme"]=true, ["přidej"]=true, ["nabírá"]=true, nabira=true,
    dungeony=true, raidy=true, ["članove"]=true, clanove=true, balkanski=true,
    ["traži"]=true, trazi=true, formiranje=true, levelovanja=true, jij=true, naar=true,
}

local function recruitmentDictionary(tokens)
    if not ns.RecruitmentWords then return end
    for _, token in ipairs(tokens) do
        if recruitmentMarkers[token.key] then return ns.RecruitmentWords end
    end
end

local function koreanRaidTerm(key, text)
    if key == "수도" and (text == key or text:find("수도 탱", 1, true) or text:find("수도 힐", 1, true)
        or text:find("수도 딜", 1, true) or text:find("죽기", 1, true) or text:find("악사", 1, true)) then
        return activeLanguageDict.ko["수도사"]
    end
    if key == "전부" and (text:match("^전부[%?!%s]*$") or text:find("전부 쿨", 1, true)
        or text:find("전부 남", 1, true) or text:find("전부 써", 1, true) or text:find("전부 있", 1, true)) then
        return activeLanguageDict.ko["전투 부활"]
    end
end

function TranslationEngine.translateTokenSequence(text, langCode, target, options)
    target = target or ns.ResolveTargetLanguageCode()
    if langCode == "ko" then text = TranslationEngine.collapseKo(text) end
    local tokens = TranslationEngine.segmentChatIntoTokens(text)

    if langCode == "ru" then
        local merged, i = {}, 1
        while i <= #tokens do
            local keys, raw, subIndex = {}, {}, i
            while tokens[subIndex] and tokens[subIndex].kind == "word" do
                local cp, nextByte = TranslationEngine.decodeUtf8Codepoint(tokens[subIndex].key, 1)
                if not cp or not TranslationEngine.hasCyr(cp) or nextByte <= #tokens[subIndex].key then break end
                keys[#keys + 1] = tokens[subIndex].key; raw[#raw + 1] = tokens[subIndex].text
                if not tokens[subIndex + 1] or tokens[subIndex + 1].kind ~= "space" then subIndex = subIndex + 1; break end
                raw[#raw + 1] = " "; subIndex = subIndex + 2
            end
            local lookupKey = table.concat(keys)
            if #keys >= 3 and activeLanguageDict.ru and activeLanguageDict.ru[lookupKey] then
                merged[#merged + 1] = { kind = "word", key = lookupKey, text = table.concat(raw):gsub(" $", "") }

                if raw[#raw] == " " then merged[#merged + 1] = {kind="space",text=" ",key=" "} end
                i = subIndex
            else merged[#merged + 1] = tokens[i]; i = i + 1 end
        end
        tokens = merged
    end

    local recruitment = recruitmentDictionary(tokens)
    local tokenLanguages = {}
    local function classifyCodepointScript(resolvedValue)
        local cp = resolvedValue and TranslationEngine.decodeUtf8Codepoint(resolvedValue.key, 1)
        if not cp then return end
        if TranslationEngine.hasHangul(cp) then return "ko" end
        if TranslationEngine.hasCyr(cp) then return "ru" end
        if TranslationEngine.hasKana(cp) then return "ja" end
        if TranslationEngine.hasHan(cp) then return "han" end
        if TranslationEngine.hasLatin(cp) then return "latin" end
    end
    local start = 1
    while start <= #tokens do
        local script = classifyCodepointScript(tokens[start])
        if not script then start = start + 1
        else
            local finish, text, japanese = start, {}, script == "ja"
            while finish <= #tokens do
                local current = classifyCodepointScript(tokens[finish])
                local compatible = current == script or
                    ((script == "han" or script == "ja") and (current == "han" or current == "ja"))
                if not compatible and tokens[finish].kind ~= "space" then break end
                if current == "ja" then japanese = true end
                text[#text+1] = tokens[finish].text
                finish = finish + 1
            end
            local sourceVal = script
            if sourceVal == "latin" then
                sourceVal = TranslationEngine.detectDominantScriptLang(table.concat(text)) or "en"

                local key = tokens[start].key
                if sourceVal == "en" and start == 1 and #tokens == 1 and not activeLanguageDict.en[key] then
                    if (langCode == "de" or langCode == "fr") and activeLanguageDict[langCode][key] then
                        sourceVal = langCode
                    elseif key == "à" and activeLanguageDict.fr[key] then
                        sourceVal = "fr"
                    end
                end
            end
            if sourceVal == "han" or sourceVal == "ja" then sourceVal = japanese and "ja" or "zh" end
            for slotIndex2 = start, finish - 1 do tokenLanguages[slotIndex2] = sourceVal end
            start = finish
        end
    end
    local foreignFound = 0
    local foreignChars = 0
    local usedLanguages = {}
    local unknownByLanguage = {}
    local currentLanguage = langCode
    local cjkOut = (target == "zhCN" or target == "zhTW")

    local pieces, terms, visitedMap, found = {}, {}, {}, 0
    local coverHit, coverMiss = 0, 0
    local unknown = {}
    local unknownRun = ""
    local unknownLanguage = langCode
    local function flushUnknown()
        if unknownRun ~= "" then
            unknown[#unknown + 1] = unknownRun
            unknownByLanguage[unknownLanguage] = unknownByLanguage[unknownLanguage] or {}
            table.insert(unknownByLanguage[unknownLanguage], unknownRun)
            unknownRun = ""
        end
    end
    local function hasNumber(tok) return tok.kind == "word" and tok.key:find("^[%d%p]+$") ~= nil end
    local function emit(kind, s)
        if kind ~= "miss" then flushUnknown() end
        pieces[#pieces + 1] = { kind = kind, s = s }
    end
    local function addTerm(term, meaning, strLength)
        found = found + 1
        if meaning ~= "" and not visitedMap[term] and #terms < 14 and strLength > 0 and meaning:lower() ~= term:lower() then
            visitedMap[term] = true
            terms[#terms + 1] = { term, meaning }
        end
    end

    local i, nodeEntry = 1, #tokens
    while i <= nodeEntry do
        local resolvedValue = tokens[i]
        local matched = false
        currentLanguage = tokenLanguages[i] or langCode
        local sourceVal = currentLanguage

        if langCode == "zh" and resolvedValue.kind == "word" and ZH_CLASS_ABBR[resolvedValue.key] then
            sourceVal = "zh"
            currentLanguage = sourceVal
        end
        local cjkMode = sourceVal == "zh" or sourceVal == "ja" or sourceVal == "ko"
        local localSource = ns.SAME_SOURCE and ns.SAME_SOURCE[target] == sourceVal
        local disabled = not (options and options.outgoing) and ns.db and ns.db.chat and ns.db.chat.langs and ns.db.chat.langs[sourceVal] == false
        local mainDict1, mainDict2, wordFallbackDict
        local maxLen = 1
        if not disabled then
            mainDict1 = activeLanguageDict[sourceVal]
            maxLen = resolveMaxLen[sourceVal] or 1
            if sourceVal == "ja" then
                mainDict2 = activeLanguageDict.zh
                local zhMax = resolveMaxLen.zh or 1
                if zhMax > maxLen then maxLen = zhMax end
            end
            if sourceVal ~= "en" then
                wordFallbackDict = activeLanguageDict.en
            end
        end

        local t2Val, t3Val = tokens[i + 1], tokens[i + 2]
        if (sourceVal == "zh" or sourceVal == "ja") and not localSource and not disabled and resolvedValue.kind == "word" and resolvedValue.key:find("^%d%d?$")
            and t2Val and t2Val.key == "=" and t3Val and t3Val.kind == "word" and t3Val.key:find("^%d%d?$") then
            local have, need = tonumber(resolvedValue.key), tonumber(t3Val.key)
            if have >= 1 and need >= 1 and have + need <= 40 then
                local fmt = PARTY_COUNT[target] or PARTY_COUNT.en
                emit("hit", fmt:format(have, need))
                foreignFound = foreignFound + 1
                foreignChars = foreignChars + 3
                usedLanguages[sourceVal] = true
                found = found + 1
                coverHit = coverHit + 1
                i = i + 3
                matched = true
            end
        end
        if matched then

        elseif resolvedValue.kind == "cjk" or resolvedValue.kind == "word" then

            local keys, last = {}, nil
            local subIndex, used = i, 0
            local best, bestJ = nil, nil
            while subIndex <= nodeEntry and used < maxLen do
                local tjVal = tokens[subIndex]

                if tjVal.kind ~= "space" and tokenLanguages[subIndex] and tokenLanguages[subIndex] ~= sourceVal
                    and not ((sourceVal == "zh" or sourceVal == "ja") and tjVal.kind == "word" and subIndex > i
                        and (tokens[subIndex - 1].kind == "cjk" or (sourceVal == "zh" and langCode == "zh")))
                    and not (sourceVal == "zh" and langCode == "zh" and subIndex == i) then break end
                if tjVal.kind == "space" then

                    local nxVal = tokens[subIndex + 1]
                    if not nxVal or (nxVal.kind ~= "word" and nxVal.key ~= "(" and not (cjkMode and nxVal.kind == "cjk")) then break end
                    keys[#keys + 1] = " "
                elseif tjVal.kind == "cjk" or tjVal.kind == "word" then
                    if cjkMode and tjVal.kind == "word" and last == "word" then break end
                    keys[#keys + 1] = tjVal.key
                    used = used + 1
                    last = tjVal.kind
                    local lookupKey = tconcat(keys)
                    local e = (mainDict1 and mainDict1[lookupKey]) or (mainDict2 and mainDict2[lookupKey])
                    if e and sourceVal == "ko" and (lookupKey == "전부" or lookupKey == "수도") then
                        e = koreanRaidTerm(lookupKey, text) or e
                    end
                    if not e and used == 1 and tjVal.kind == "word" and not disabled then
                        if wordFallbackDict then
                            e = wordFallbackDict[lookupKey]
                        elseif sourceVal == "en" then
                            local esDict = activeLanguageDict.es
                            e = esDict and esDict[lookupKey]
                        end
                        if not e and recruitment then
                            e = recruitment[lookupKey]
                        end
                    end
                    if e then best, bestJ = e, subIndex end
                elseif tjVal.kind == "other" and (tjVal.key:match("^[%p]$")) then

                    keys[#keys + 1] = tjVal.key
                    used = used + 1
                    local lookupKey = tconcat(keys)
                    local e = (mainDict1 and mainDict1[lookupKey]) or (mainDict2 and mainDict2[lookupKey])
                    if e then best, bestJ = e, subIndex end
                else
                    break
                end
                if not cjkMode and tjVal.kind == "cjk" then break end
                subIndex = subIndex + 1
            end

            if not disabled and ns.CustomEntries then
                local parts = {}
                for x = i, math.min(nodeEntry, i + (ns.CustomMaxLen or 0) - 1) do
                    local txVal = tokens[x]
                    if txVal.kind ~= "space" and txVal.kind ~= "word" and txVal.kind ~= "cjk"
                        and not (txVal.kind == "other" and txVal.key:match("^[%p]$")) then break end
                    local xlVal = tokenLanguages[x]
                    if not (options and options.outgoing) and xlVal and ns.db and ns.db.chat
                        and ns.db.chat.langs and ns.db.chat.langs[xlVal] == false then break end
                    parts[#parts + 1] = txVal.key
                    local lookupKey = tconcat(parts)
                    if not ns.CustomPrefixes[lookupKey] then break end
                    if ns.CustomEntries[lookupKey] then best, bestJ = ns.CustomEntries[lookupKey], x end
                end
            end
            if best then
                local isCustom = type(best) == "table" and best.custom ~= nil
                local orig = {}
                for x = i, bestJ do orig[#orig + 1] = tokens[x].text end
                local term = tconcat(orig)
                for x = i, bestJ do
                    if tokens[x].kind ~= "space" and not hasNumber(tokens[x])
                        and (not localSource or isCustom) then coverHit = coverHit + 1 end
                end
                local meaning = (localSource and not isCustom) and term or TranslationEngine.resolveTermMeaning(best, target)
                usedLanguages[sourceVal] = true
                if not localSource or isCustom then foreignFound = foreignFound + 1; foreignChars = foreignChars + #term end
                if meaning ~= "" then emit("hit", meaning) end

                local short = (resolvedValue.kind == "word" and i == bestJ and #resolvedValue.key <= 2 and not cjkMode)
                addTerm(term, meaning, short and 0 or 1)
                i = bestJ + 1
                matched = true
            end
        end
        if not matched and not disabled and not localSource and resolvedValue.kind == "word" then
            local anchorTarget = TranslationEngine.resolveSlashMeaning(resolvedValue.key, sourceVal, target) or TranslationEngine.matchChatPhrasePattern(resolvedValue.key, sourceVal, target)
            if anchorTarget then
                emit("hit", anchorTarget)
                foreignFound = foreignFound + 1
                foreignChars = foreignChars + #resolvedValue.key
                usedLanguages[sourceVal] = true
                found = found + 1
                coverHit = coverHit + 1
                i = i + 1
                matched = true
            end
        end

        if not matched and sourceVal == "en" and resolvedValue.text == resolvedValue.text:lower() and resolvedValue.kind == "word" and #resolvedValue.text >= 4
            and resolvedValue.text:find("^%a+$") and not disabled then
            local headerBar = TranslationEngine.assembleHangulFromQwerty(resolvedValue.text)
            if headerBar then
                local e = activeLanguageDict.ko and activeLanguageDict.ko[TranslationEngine.resolveNormKey(headerBar)]
                local meaning = (target == "ko") and headerBar or (e and TranslationEngine.resolveTermMeaning(e, target))
                if meaning and meaning ~= "" then
                    emit("hit", meaning)
                    foreignFound = foreignFound + 1
                    foreignChars = foreignChars + #resolvedValue.text
                    usedLanguages.ko = true
                    found = found + 1
                    coverHit = coverHit + 1
                    i = i + 1
                    matched = true
                end
            end
        end
        if not matched then
            if resolvedValue.kind == "space" then emit("space", " ")
            elseif resolvedValue.kind == "other" then emit("other", resolvedValue.text)
            else
                emit("miss", resolvedValue.text)
                if not hasNumber(resolvedValue) and not localSource and not disabled then
                    coverMiss = coverMiss + 1
                    if resolvedValue.kind == "cjk" then
                        if unknownLanguage ~= sourceVal then flushUnknown() end
                        unknownLanguage = sourceVal; unknownRun = unknownRun .. resolvedValue.key
                    else
                        flushUnknown(); unknown[#unknown + 1] = resolvedValue.key
                        unknownByLanguage[sourceVal] = unknownByLanguage[sourceVal] or {}
                        table.insert(unknownByLanguage[sourceVal], resolvedValue.key)
                    end
                end
            end
            i = i + 1
        end
    end

    flushUnknown()

    local outputList, plain, prev, prevS = {}, {}, nil, nil
    for _, anchorTarget in ipairs(pieces) do
        if anchorTarget.kind == "space" then
            if prev and prev ~= "space" then outputList[#outputList + 1] = " "; plain[#plain + 1] = " " end
        else
            if prev and prev ~= "space" and prev ~= "other" and anchorTarget.kind ~= "other"
                and (anchorTarget.kind == "hit" or prev == "hit")
                and not (cjkOut and anchorTarget.kind == "hit" and prev == "hit") then
                outputList[#outputList + 1] = " "; plain[#plain + 1] = " "
            elseif prev == "other" and anchorTarget.kind ~= "other" and prevS and prevS:find("^[,%.!%?:;]$") then
                outputList[#outputList + 1] = " "; plain[#plain + 1] = " "
            end
            plain[#plain + 1] = anchorTarget.s
            if anchorTarget.kind == "hit" then
                outputList[#outputList + 1] = "|cff99ff99" .. anchorTarget.s .. "|r"
            else
                outputList[#outputList + 1] = anchorTarget.s
            end
        end
        prev, prevS = anchorTarget.kind, anchorTarget.s
    end

    local alt, prevAlt = {}, nil
    for _, anchorTarget in ipairs(pieces) do
        local s2Val, k = anchorTarget.s, anchorTarget.kind
        if k == "miss" and s2Val:find("[\227-\233]") then s2Val, k = "…", "hit" end
        if k == "space" then
            if prevAlt and prevAlt ~= "space" then alt[#alt + 1] = " " end
        elseif not (s2Val == "…" and alt[#alt] == "…") and not (s2Val == "…" and alt[#alt] == " " and alt[#alt - 1] == "…") then
            if prevAlt and prevAlt ~= "space" and prevAlt ~= "other" and k ~= "other" and not (cjkOut and k == "hit" and prevAlt == "hit") then
                alt[#alt + 1] = " "
            end
            alt[#alt + 1] = s2Val
        end
        prevAlt = k
    end
    local grandTotal = coverHit + coverMiss
    return {
        plainNoCJK = table.concat(alt),
        rough = table.concat(outputList),
        plain = table.concat(plain),
        terms = terms,
        unknown = unknown,
        unknownByLanguage = unknownByLanguage,
        foreignFound = foreignFound,
        foreignChars = foreignChars,
        languages = usedLanguages,
        found = found,
        coverageTotal = grandTotal,
        cover = grandTotal > 0 and floor(coverHit * 100 / grandTotal) or 0,
    }
end
ns.TranslateChatMessageLine = TranslationEngine.translateTokenSequence

ns.IsSecret = TranslationEngine.hasSecret
ns.SafeString = TranslationEngine.safeString

TranslationEngine.DetectDominantScriptLanguage = ns.DetectDominantScriptLanguage
TranslationEngine.TranslateChatMessageLine = ns.TranslateChatMessageLine
TranslationEngine.AssembleHangulFromQwerty = ns.AssembleHangulFromQwerty
TranslationEngine.MatchChatPhrasePattern = ns.MatchChatPhrasePattern
TranslationEngine.LookupGlossaryTranslation = ns.LookupGlossaryTranslation
TranslationEngine.NormalizeGlossaryLookupKey = ns.NormalizeGlossaryLookupKey
TranslationEngine.LookupSlashCompoundTranslation = ns.LookupSlashCompoundTranslation

local API_SRC_MAP = {
    ko = "ko", kr = "ko", kokr = "ko",
    en = "en", enus = "en", engb = "en",
    zh = "zh", cn = "zh", tw = "zh", zhcn = "zh", zhtw = "zh",
    ja = "ja", jp = "ja", jajp = "ja",
    ru = "ru", ruru = "ru",
    de = "de", dede = "de",
    fr = "fr", frfr = "fr",
    es = "es", eses = "es", esmx = "es",
}

local API_DST_MAP = {
    ko = "ko", kr = "ko", kokr = "ko",
    en = "en", enus = "en", engb = "en",
    zh = "zhCN", cn = "zhCN", zhcn = "zhCN",
    tw = "zhTW", zhtw = "zhTW",
    ja = "ja", jp = "ja", jajp = "ja",
    ru = "ru", ruru = "ru",
    de = "de", dede = "de",
    fr = "fr", frfr = "fr",
    es = "es", eses = "es", esmx = "es",
}

local function normalizeApiSrc(code)
    if not TranslationEngine.safeString(code) or code == "" then return nil end
    return API_SRC_MAP[code:lower()]
end

local function normalizeApiDst(code)
    if not TranslationEngine.safeString(code) or code == "" then return nil end
    return API_DST_MAP[code:lower()]
end

local function sameLanguagePair(src, dst)
    if not src or not dst then return false end
    local dstBase = (dst == "zhCN" or dst == "zhTW") and "zh" or dst
    return src == dstBase
end

local function stripChatCodesForApi(msg, stripLinkText)
    msg = gsub(msg, "|cn[%w_]+:", "")
    msg = gsub(msg, "|c%x%x%x%x%x%x%x%x", "")
    msg = gsub(msg, "|r", "")
    msg = gsub(msg, "|T.-|t", "")
    msg = gsub(msg, "|A.-|a", "")
    msg = gsub(msg, "|K.-|k", " ")
    msg = gsub(msg, "|n", " ")
    if stripLinkText then
        msg = gsub(msg, "|H.-|h.-|h", " ")
    else
        msg = gsub(msg, "|H.-|h(.-)|h", "%1")
    end
    msg = gsub(msg, "||", "|")
    return trimFast(msg)
end

local function normalizeApiOutput(s, dst)
    s = gsub(s, "%s+", " ")
    if dst == "zhCN" or dst == "zhTW" or dst == "ja" then
        local prev
        repeat
            prev = s
            s = gsub(s, "([\227-\233][\128-\191][\128-\191]) ([\227-\233][\128-\191][\128-\191])", "%1%2")
        until s == prev
    end
    return trimFast(s)
end

local function squashComparable(s)
    s = gsub(tostring(s or ""), "|c%x%x%x%x%x%x%x%x", "")
    s = gsub(s, "|r", "")
    s = gsub(s, "[%s%p]", "")
    return s:lower()
end

local LRU_CAPACITY = 256
local LRU_NIL = {}
local lruMap, lruHead, lruTail, lruCount = {}, nil, nil, 0

local function lruDetach(node)
    local p, n = node.prev, node.next
    if p then p.next = n else lruHead = n end
    if n then n.prev = p else lruTail = p end
    node.prev, node.next = nil, nil
end

local function lruPushHead(node)
    node.prev = nil
    node.next = lruHead
    if lruHead then lruHead.prev = node else lruTail = node end
    lruHead = node
end

local function lruGet(key)
    local node = lruMap[key]
    if not node then return false, nil end
    if node ~= lruHead then
        lruDetach(node)
        lruPushHead(node)
    end
    return true, node.val
end

local function lruPut(key, val)
    local node = lruMap[key]
    if node then
        node.val = val
        if node ~= lruHead then
            lruDetach(node)
            lruPushHead(node)
        end
        return
    end
    node = { key = key, val = val }
    lruMap[key] = node
    lruPushHead(node)
    lruCount = lruCount + 1
    if lruCount > LRU_CAPACITY and lruTail then
        local evict = lruTail
        lruDetach(evict)
        lruMap[evict.key] = nil
        lruCount = lruCount - 1
    end
end

local CLASS_NAMES = {
    WARRIOR = { en = "Warrior", ko = "전사", zhCN = "战士", zhTW = "戰士", ja = "戦士", ru = "Воин", de = "Krieger", fr = "Guerrier", es = "Guerrero" },
    PALADIN = { en = "Paladin", ko = "성기사", zhCN = "圣骑士", zhTW = "聖騎士", ja = "パラディン", ru = "Паладин", de = "Paladin", fr = "Paladin", es = "Paladín" },
    HUNTER  = { en = "Hunter", ko = "사냥꾼", zhCN = "猎人", zhTW = "獵人", ja = "ハンター", ru = "Охотник", de = "Jäger", fr = "Chasseur", es = "Cazador" },
    ROGUE   = { en = "Rogue", ko = "도적", zhCN = "盗贼", zhTW = "盜賊", ja = "ローグ", ru = "Разбойник", de = "Schurke", fr = "Voleur", es = "Pícaro" },
    PRIEST  = { en = "Priest", ko = "사제", zhCN = "牧师", zhTW = "牧師", ja = "プリースト", ru = "Жрец", de = "Priester", fr = "Prêtre", es = "Sacerdote" },
    SHAMAN  = { en = "Shaman", ko = "주술사", zhCN = "萨满", zhTW = "薩滿", ja = "シャーマン", ru = "Шаман", de = "Schamane", fr = "Chaman", es = "Chamán" },
    MAGE    = { en = "Mage", ko = "마법사", zhCN = "法师", zhTW = "法師", ja = "メイジ", ru = "Маг", de = "Magier", fr = "Mage", es = "Mago" },
    WARLOCK = { en = "Warlock", ko = "흑마법사", zhCN = "术士", zhTW = "術士", ja = "ウォーロック", ru = "Чернокнижник", de = "Hexenmeister", fr = "Démoniste", es = "Brujo" },
    DRUID   = { en = "Druid", ko = "드루이드", zhCN = "德鲁伊", zhTW = "德魯伊", ja = "ドルイド", ru = "Друид", de = "Druide", fr = "Druide", es = "Druida" },
}

local CLASS_ALIAS_TO_FILE = {}
for classFile, names in pairs(CLASS_NAMES) do
    CLASS_ALIAS_TO_FILE[classFile] = classFile
    CLASS_ALIAS_TO_FILE[classFile:lower()] = classFile
    for _, locName in pairs(names) do
        CLASS_ALIAS_TO_FILE[locName] = classFile
        CLASS_ALIAS_TO_FILE[locName:lower()] = classFile
    end
end

local ROLE_NAMES = {
    tank   = { en = "Tank", ko = "탱커", zhCN = "坦克", zhTW = "坦克", ja = "タンク", ru = "Танк", de = "Tank", fr = "Tank", es = "Tanque" },
    healer = { en = "Healer", ko = "힐러", zhCN = "治疗", zhTW = "治療", ja = "ヒーラー", ru = "Хил", de = "Heiler", fr = "Soigneur", es = "Sanador" },
    dps    = { en = "DPS", ko = "딜러", zhCN = "输出", zhTW = "輸出", ja = "DPS", ru = "ДД", de = "DD", fr = "DPS", es = "DPS" },
}

local ROLE_ALIAS = {
    tank = "tank", t = "tank", ["탱"] = "tank", ["탱커"] = "tank",
    healer = "healer", heal = "healer", h = "healer", ["힐"] = "healer", ["힐러"] = "healer",
    dps = "dps", dd = "dps", damager = "dps", damage = "dps", ["딜"] = "dps", ["딜러"] = "dps",
}

local JOIN_WHISPER_FMT = {
    en   = "Lv%d %s LFG, inv please!",
    ko   = "%d레벨 %s 지원합니다, 초대 부탁드립니다!",
    zhCN = "%d级 %s申请入队，求组！",
    zhTW = "%d級 %s申請入隊，求組！",
    ja   = "Lv%d %s希望です、招待お願いします！",
    ru   = "%d ур. %s, готов в группу, инвайт пожалуйста!",
    de   = "Stufe %d %s sucht Gruppe, bitte einladen!",
    fr   = "Niv.%d %s dispo pour le groupe, invitation svp !",
    es   = "Nv.%d %s disponible para el grupo, ¡invita por favor!",
}

local PublicAPI = _G.BayzUI_TranslatorAPI or {}
_G.BayzUI_TranslatorAPI = PublicAPI
ns.PublicAPI = PublicAPI

function PublicAPI.DetectLanguage(text)
    if not TranslationEngine.safeString(text) then return nil end
    local probe = stripChatCodesForApi(text, true)
    if probe == "" then
        probe = stripChatCodesForApi(text, false)
    end
    if probe == "" then return nil end
    return TranslationEngine.detectDominantScriptLang(probe)
end

function PublicAPI.TranslateLine(text, srcLang, dstLang)
    if not TranslationEngine.safeString(text) then return nil end
    local trimmed = trimFast(text)
    if trimmed == "" then return nil end
    local dst = normalizeApiDst(dstLang)
        or (ns.ResolveTargetLanguageCode and ns.ResolveTargetLanguageCode())
        or "ko"
    local src = normalizeApiSrc(srcLang)
    if src and sameLanguagePair(src, dst) then return nil end

    local cacheKey = (src or "*") .. "\1" .. dst .. "\1" .. tostring(ns.customVersion or 0) .. "\1" .. trimmed
    local hit, cachedVal = lruGet(cacheKey)
    if hit then
        if cachedVal == LRU_NIL then return nil end
        return cachedVal
    end

    local clean = stripChatCodesForApi(trimmed, false)
    if clean == "" then
        lruPut(cacheKey, LRU_NIL)
        return nil
    end
    if not src then
        src = PublicAPI.DetectLanguage(trimmed)
    end
    if not src or sameLanguagePair(src, dst) then
        lruPut(cacheKey, LRU_NIL)
        return nil
    end

    local res = TranslationEngine.translateTokenSequence(clean, src, dst, { outgoing = true })
    if not res or (res.found or 0) <= 0 then
        lruPut(cacheKey, LRU_NIL)
        return nil
    end
    local out = normalizeApiOutput(res.plain or "", dst)
    if out == "" or squashComparable(out) == squashComparable(clean) then
        lruPut(cacheKey, LRU_NIL)
        return nil
    end
    lruPut(cacheKey, out)
    return out
end

function PublicAPI.FormatJoinWhisper(targetLang, level, classNameOrFile, roleKey, extraText)
    local dst = normalizeApiDst(targetLang) or "en"
    local lvl = (not TranslationEngine.hasSecret(level)) and tonumber(level) or nil
    lvl = floor(lvl or 1)
    if lvl < 1 then lvl = 1 elseif lvl > 999 then lvl = 999 end

    local classStr = ""
    if TranslationEngine.safeString(classNameOrFile) then
        local trimmedClass = trimFast(classNameOrFile)
        local canonical = CLASS_ALIAS_TO_FILE[trimmedClass] or CLASS_ALIAS_TO_FILE[trimmedClass:lower()]
        if canonical and CLASS_NAMES[canonical] then
            classStr = CLASS_NAMES[canonical][dst] or CLASS_NAMES[canonical].en or trimmedClass
        else
            classStr = trimmedClass
        end
    end

    local roleStr = ""
    if TranslationEngine.safeString(roleKey) then
        local rk = ROLE_ALIAS[trimFast(roleKey):lower()]
        if rk and ROLE_NAMES[rk] then
            roleStr = ROLE_NAMES[rk][dst] or ROLE_NAMES[rk].en or ""
        end
    end

    local desc
    if classStr ~= "" and roleStr ~= "" then
        desc = classStr .. " " .. roleStr
    elseif classStr ~= "" then
        desc = classStr
    elseif roleStr ~= "" then
        desc = roleStr
    else
        desc = ROLE_NAMES.dps[dst] or "DPS"
    end

    local fmt = JOIN_WHISPER_FMT[dst] or JOIN_WHISPER_FMT.en
    local msg = fmt:format(lvl, desc)
    if TranslationEngine.safeString(extraText) then
        local extra = trimFast(extraText)
        if extra ~= "" then
            msg = msg .. " (" .. extra .. ")"
        end
    end
    return msg
end

function PublicAPI.ClearCache()
    lruMap, lruHead, lruTail, lruCount = {}, nil, nil, 0
end

function PublicAPI.GetCacheStats()
    return lruCount, LRU_CAPACITY
end
