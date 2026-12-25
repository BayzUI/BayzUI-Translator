local ADDON_NAME, ns = ...
local type, pairs, pcall, tostring = type, pairs, pcall, tostring

local CoreBootstrap = ns.CoreBootstrap or {}
ns.CoreBootstrap = CoreBootstrap

function CoreBootstrap.MergeDefaults(targetTbl, defaultTbl)
    for k, v in pairs(defaultTbl) do
        if type(v) == "table" then
            if type(targetTbl[k]) ~= "table" then
                targetTbl[k] = {}
            end
            CoreBootstrap.MergeDefaults(targetTbl[k], v)
        elseif targetTbl[k] == nil then
            targetTbl[k] = v
        end
    end
    return targetTbl
end

local bootFrame = CreateFrame("Frame")
ns.UIKit:BindEvents(bootFrame, {
    ADDON_LOADED = function(selfFrame, loadedName)
        if loadedName ~= ADDON_NAME and loadedName ~= "BayzUI-Translator" then
            return
        end
        if type(BayzUI_TranslatorDB) ~= "table" then
            BayzUI_TranslatorDB = { firstLayout = 1 }
        end
        local rawDB = BayzUI_TranslatorDB
        if rawDB.dbVersion == 1 then
            if type(rawDB.personal) == "table" and type(rawDB.custom) ~= "table" then
                rawDB.custom = {}
                for lang, words in pairs(rawDB.personal) do
                    if type(words) == "table" then
                        rawDB.custom[lang] = {}
                        for k, rec in pairs(words) do
                            if type(rec) == "table" then rawDB.custom[lang][k] = { rec[1], rec[2] } end
                        end
                    end
                end
            end
            if type(rawDB.chat) == "table" and type(rawDB.chat.modes) == "table" then
                local modes = rawDB.chat.modes
                if type(rawDB.chat.channels) ~= "table" then
                    rawDB.chat.channels = {
                        public  = modes.general ~= "off",
                        say     = modes.say ~= "off",
                        guild   = modes.guild ~= "off",
                        group   = modes.group ~= "off",
                        whisper = modes.whisper ~= "off",
                    }
                end
                if rawDB.chat.inline == nil then
                    rawDB.chat.inline = (modes.general ~= "hover" and modes.say ~= "hover")
                end
            end
            rawDB.dbVersion = nil
        end
        ns.db = CoreBootstrap.MergeDefaults(BayzUI_TranslatorDB, ns.DEFAULTS or {})
        if ns.SynchronizeTargetLanguage then
            ns.SynchronizeTargetLanguage()
        end
        selfFrame:UnregisterEvent("ADDON_LOADED")
    end,
    PLAYER_LOGIN = function()
        if type(ns.OnLogin) == "function" then
            local ok, err = pcall(ns.OnLogin)
            if not ok and ns.status then
                ns.status.lastError = tostring(err)
            end
        end
    end,
})
