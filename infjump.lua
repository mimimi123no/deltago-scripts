-- Mini Infinite Jump Menu (loaded via loadstring(game:HttpGet(...))())
-- Self-contained Lua 5.3 for Blockman GO + DeltaGO

local GUIType = _G.GUIType or { StaticText = 'StaticText' }
local HorizontalAlignment = _G.HorizontalAlignment or { Left = 0, Center = 1, Right = 2 }
local VerticalAlignment = _G.VerticalAlignment or { Top = 0, Center = 1, Bottom = 2 }
local GUIManager = _G.GUIManager
local GUISystem = _G.GUISystem
local ClientHelper = _G.ClientHelper
local Toast = _G.Toast

local NAME = 'NCL_InfJump_MiniWin'

pcall(function()
    if _G.DeltaGO and _G.DeltaGO.isOpen and type(_G.DeltaGO.close) == 'function' then
        _G.DeltaGO.close()
    end
end)

local function startInfJump()
    pcall(function()
        local old = GUIManager:getWindowByName(NAME)
        if old then GUIManager:destroyGUIWindow(old) end
    end)

    local root = nil
    pcall(function() root = GUISystem.Instance():GetRootWindow() end)
    if not root then return end

    local sw, sh = 1280, 720
    pcall(function()
        local sz = root:GetPixelSize()
        if sz and sz.x and sz.x > 0 then sw, sh = sz.x, sz.y end
    end)

    local state = { on = false }
    local W, H = 220, 126
    local winX = math.floor(sw * 0.5 - W * 0.5)
    local winY = math.floor(sh * 0.20)

    local win = GUIManager:createGUIWindow(GUIType.StaticText, NAME)
    if not win then return end
    pcall(function()
        win:SetArea({ 0, winX }, { 0, winY }, { 0, W }, { 0, H })
        win:SetBackgroundColor({ 0.075, 0.095, 0.145, 0.96 })
        win:SetTouchable(true)
        root:AddChildWindow(win)
        if type(_G.TopLevel) == 'function' then pcall(_G.TopLevel, win, 1) end
        pcall(function() win:MoveFront() end)
        pcall(function() win:SetLevel(1) end)
        pcall(function() win:SetAlwaysOnTop(true) end)
    end)

    local function mk(name, x, y, w, h, bg, txt, tcol, sc, ha)
        local c = GUIManager:createGUIWindow(GUIType.StaticText, NAME .. '_' .. name)
        if not c then return nil end
        pcall(function()
            c:SetArea({ 0, x }, { 0, y }, { 0, w }, { 0, h })
            c:SetBackgroundColor(bg)
            c:SetTouchable(false)
            if txt then
                c:SetText(txt)
                c:SetTextColor(tcol or { 0.94, 0.96, 0.99, 1.0 })
                c:SetTextScale(sc or 0.85)
                c:SetTextHorzAlign(ha or HorizontalAlignment.Left)
                c:SetTextVertAlign(VerticalAlignment.Center)
            end
            win:AddChildWindow(c)
        end)
        return c
    end

    local bar = mk('Bar', 0, 0, W - 34, 32, { 0.11, 0.15, 0.23, 1.0 }, '  INFINITE JUMP', { 0.42, 0.85, 1.0, 1.0 }, 0.84)
    mk('Accent', 0, 32, W, 2, { 0.129, 0.627, 1.0, 1.0 })

    local closeBtn = mk('Close', W - 32, 2, 28, 28, { 0.62, 0.14, 0.16, 0.95 }, 'X', { 1.0, 1.0, 1.0, 1.0 }, 0.85, HorizontalAlignment.Center)
    if closeBtn then
        pcall(function()
            closeBtn:SetTouchable(true)
            closeBtn:registerEvent('WindowClick', function()
                pcall(function() GUIManager:destroyGUIWindow(win) end)
            end)
        end)
    end

    if bar then
        local dragging, sx, sy, ox, oy = false, 0, 0, winX, winY
        pcall(function()
            bar:SetTouchable(true)
            bar:registerEvent('WindowTouchDown', function(args)
                local p = args and args.position
                if not p then return end
                dragging = true
                sx, sy = p.x or 0, p.y or 0
                ox, oy = winX, winY
            end)
            bar:registerEvent('WindowTouchMove', function(args)
                if not dragging then return end
                local p = args and args.position
                if not p then return end
                winX = math.max(0, math.min(sw - W, math.floor(ox + (p.x or 0) - sx)))
                winY = math.max(0, math.min(sh - H, math.floor(oy + (p.y or 0) - sy)))
                pcall(function() win:SetArea({ 0, winX }, { 0, winY }, { 0, W }, { 0, H }) end)
            end)
            bar:registerEvent('WindowTouchUp', function() dragging = false end)
            bar:registerEvent('WindowDragEnd', function() dragging = false end)
        end)
    end

    mk('Sub', 12, 40, W - 24, 20, { 0.075, 0.095, 0.145, 0.96 }, 'Loaded via HTTPS TLS 1.3', { 0.56, 0.62, 0.70, 1.0 }, 0.72)

    local togBtn = mk('Tog', 14, 68, W - 28, 42, { 0.14, 0.17, 0.23, 1.0 }, 'INF JUMP: OFF', { 0.94, 0.96, 0.99, 1.0 }, 0.90, HorizontalAlignment.Center)
    if togBtn then
        pcall(function()
            togBtn:SetTouchable(true)
            togBtn:registerEvent('WindowClick', function()
                state.on = not state.on
                pcall(function()
                    if ClientHelper then
                        ClientHelper.putBoolPrefs('EnableDoubleJumps', state.on)
                        if state.on then
                            ClientHelper.putIntPrefs('InTheAirCntLimit', 999999)
                            ClientHelper.putIntPrefs('InTheAirTimeLimit', -1)
                        else
                            ClientHelper.putIntPrefs('InTheAirCntLimit', 1)
                            ClientHelper.putIntPrefs('InTheAirTimeLimit', 0)
                        end
                    end
                end)
                pcall(function()
                    togBtn:SetText(state.on and 'INF JUMP: ON' or 'INF JUMP: OFF')
                    togBtn:SetBackgroundColor(state.on and { 0.129, 0.627, 1.0, 1.0 } or { 0.14, 0.17, 0.23, 1.0 })
                end)
                if type(Toast) == 'function' then
                    pcall(Toast, state.on and 'Infinite Jump ON!' or 'Infinite Jump OFF', 1500)
                end
            end)
        end)
    end

    if type(Toast) == 'function' then
        pcall(Toast, 'HTTPS InfJump Menu Loaded!', 1800)
    end
    print('[HTTPS] InfJump Mini Menu loaded OK!')
end

local _, isMain = coroutine.running()
if isMain == false and LuaTimer and LuaTimer.scheduleTimer then
    LuaTimer:scheduleTimer(startInfJump, 180, 1)
else
    startInfJump()
end
