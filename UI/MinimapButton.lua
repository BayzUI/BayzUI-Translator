local ADDON, ns = ...
local type, pairs, ipairs, tonumber, tostring, select, pcall = type, pairs, ipairs, tonumber, tostring, select, pcall

local MinimapLauncherButton = ns.MinimapLauncherButton or {}
ns.MinimapLauncherButton = MinimapLauncherButton
local L = setmetatable({}, { __index = function(_, k) return ns.L[k] end })
local iconTex = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon"

local button
local RADIUS = 80

local function GetMinimapRadius()
    local r = ((Minimap and Minimap:GetWidth()) or 140) / 2 + 10
    if r < 60 or r > 140 then r = RADIUS end
    return r
end

local function tryDockMinimap(physX, physY)
    if not (Minimap and ns.db and ns.db.minimap) then return false end
    local mScale = Minimap:GetEffectiveScale() or 1
    if mScale <= 0 then return false end
    local mxVal, myVal = Minimap:GetCenter()
    if not (mxVal and myVal) then return false end
    local dx = (physX / mScale) - mxVal
    local dy = (physY / mScale) - myVal
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist <= GetMinimapRadius() + 24 then
        ns.db.minimap.freeX = nil
        ns.db.minimap.freeY = nil
        ns.db.minimap.docked = true
        ns.db.minimap.angle = math.deg(math.atan2(dy, dx)) % 360
        MinimapLauncherButton.updateWidgetAnchorPosition()
        return true
    end
    return false
end

function MinimapLauncherButton.updateWidgetAnchorPosition()
    if not button or not Minimap then return end
    local gp = _G.BayzUI_GamePad or ns.GamePad
    local mm = ns.db and ns.db.minimap
    local isFree = mm and mm.freeX and mm.freeY
    local isDocked = mm and mm.docked == true
    if not isFree and not isDocked and gp and gp.PlaceLauncherDefault then
        gp.PlaceLauncherDefault(button, ns.db and ns.db.firstLayout)
        return
    end
    if gp and gp.MarkLauncherCustom then gp.MarkLauncherCustom(button) end
    local targetParent = isFree and UIParent or Minimap
    if button:GetParent() ~= targetParent then
        button:SetParent(targetParent)
    end
    button:SetScale(1)
    button:ClearAllPoints()
    if isFree then
        button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", mm.freeX, mm.freeY)
        return
    end
    local angle = math.rad((mm and mm.angle) or 205)
    local rowEntry = GetMinimapRadius()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * rowEntry, math.sin(angle) * rowEntry)
end

local grabDX, grabDY = 0, 0

function MinimapLauncherButton.onDragUpdate(self)
    local btn = self or button
    if not btn or not Minimap then return end
    local uScale = (UIParent and UIParent:GetEffectiveScale()) or (btn:GetEffectiveScale()) or 1
    local mScale = Minimap:GetEffectiveScale() or uScale
    local rawX, rawY = GetCursorPosition()
    local curX, curY = rawX / uScale + (grabDX or 0), rawY / uScale + (grabDY or 0)

    local mxVal, myVal = Minimap:GetCenter()
    if mxVal and myVal then
        local curMX = (curX * uScale) / mScale
        local curMY = (curY * uScale) / mScale
        local dx, dy = curMX - mxVal, curMY - myVal
        local dist = math.sqrt(dx * dx + dy * dy)
        local ringRadius = GetMinimapRadius()
        if dist <= ringRadius + 24 then
            ns.db.minimap.freeX = nil
            ns.db.minimap.freeY = nil
            ns.db.minimap.angle = math.deg(math.atan2(dy, dx)) % 360
            MinimapLauncherButton.updateWidgetAnchorPosition()
            return
        end
    end

    local uiW = (UIParent and UIParent:GetWidth()) or 1920
    local uiH = (UIParent and UIParent:GetHeight()) or 1080
    if curX < 18 then curX = 18 elseif curX > uiW - 18 then curX = uiW - 18 end
    if curY < 18 then curY = 18 elseif curY > uiH - 18 then curY = uiH - 18 end
    ns.db.minimap.freeX = curX
    ns.db.minimap.freeY = curY
    MinimapLauncherButton.updateWidgetAnchorPosition()
end

function MinimapLauncherButton.createPrimaryWidget()
    if button or not Minimap then return end
    button = CreateFrame("Button", "BayzUITranslatorMinimapButton", UIParent)
    button:SetSize(36, 36)
    button:SetScale(1)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetClampedToScreen(true)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")

    local iconTex2 = button:CreateTexture(nil, "ARTWORK")
    iconTex2:SetTexture(iconTex)
    iconTex2:SetAllPoints()
    button.icon = iconTex2

    local hlTex = button:CreateTexture(nil, "HIGHLIGHT")
    hlTex:SetTexture(iconTex)
    hlTex:SetAllPoints()
    hlTex:SetBlendMode("ADD")
    hlTex:SetAlpha(0.35)
    button.hl = hlTex
    local gpInit = _G.BayzUI_GamePad or ns.GamePad
    if gpInit and gpInit.RegisterLauncher then
        gpInit.RegisterLauncher(button, 1, {
            save = function(x, y)
                if ns.db and ns.db.minimap then
                    ns.db.minimap.docked = false
                    ns.db.minimap.freeX = x
                    ns.db.minimap.freeY = y
                    MinimapLauncherButton.updateWidgetAnchorPosition()
                end
            end,
            reset = function()
                if ns.db and ns.db.minimap then
                    ns.db.minimap.docked = nil
                    ns.db.minimap.freeX = nil
                    ns.db.minimap.freeY = nil
                end
            end,
            dockMinimap = tryDockMinimap,
        })
    end

    button:SetScript("OnClick", function(self, mouse)
        if self.dragging then return end
        if mouse == "RightButton" and ns.ShowUnknownChat then
            ns.ShowUnknownChat()
        else
            ns.ToggleOptions()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        local gp = _G.BayzUI_GamePad or ns.GamePad
        if gp and gp.BeginLauncherDrag then
            gp.BeginLauncherDrag(self)
        end
    end)
    button:SetScript("OnDragStop", function(self)
        local gp = _G.BayzUI_GamePad or ns.GamePad
        if gp and gp.EndLauncherDrag then
            gp.EndLauncherDrag(self)
        end
    end)
    button:HookScript("OnHide", function(self)
        if self.dragging or self.moving then
            local gp = _G.BayzUI_GamePad or ns.GamePad
            if gp and gp.EndLauncherDrag then
                gp.EndLauncherDrag(self)
            end
        end
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    button:SetScript("OnEnter", function(self)
        if self.dragging then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("BayzUI - Translator", 0.478, 0.855, 0.831)
        local tipWidget = L.minimapTip
        if tipWidget then
            local first = true
            for line in tipWidget:gmatch("[^\n]+") do
                if first then
                    GameTooltip:AddLine(line, 0.929, 0.957, 0.969)
                    first = false
                else
                    GameTooltip:AddLine(line, 0.655, 0.725, 0.773)
                end
            end
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    MinimapLauncherButton.updateWidgetAnchorPosition()
end

function ns.ResetMinimapButton()
    if not ns.db then return end
    ns.db.minimap = ns.db.minimap or {}
    ns.db.minimap.show = true
    ns.db.minimap.angle = 205
    ns.db.minimap.docked = nil
    ns.db.minimap.freeX = nil
    ns.db.minimap.freeY = nil
    MinimapLauncherButton.createPrimaryWidget()
    if button then
        button:Show()
        MinimapLauncherButton.updateWidgetAnchorPosition()
    end
end

function ns.UpdateMinimapButton()
    if not ns.db then return end
    ns.db.minimap = ns.db.minimap or { show = true, angle = 205 }
    if ns.db.minimap.show == false then
        if button then button:Hide() end
        return
    end
    MinimapLauncherButton.createPrimaryWidget()
    if button then button:Show(); MinimapLauncherButton.updateWidgetAnchorPosition() end
end

local prevLogin = ns.OnLogin
ns.OnLogin = function()
    if prevLogin then prevLogin() end
    pcall(ns.UpdateMinimapButton)
end

function _G.BayzUI_Translator_OnAddonCompartmentClick(_, mouse)
    if mouse == "RightButton" and ns.ShowUnknownChat then ns.ShowUnknownChat() else ns.ToggleOptions() end
end
