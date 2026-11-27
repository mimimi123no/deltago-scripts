-- Fly Script + Touch UP/DN HUD for Blockman GO + DeltaGO
-- Safe for g1049 (keeps flying = true so MoveCheat skips flight checks)

if _G.NCL_Fly then
    pcall(function()
        if _G.NCL_Fly.timer and LuaTimer and LuaTimer.cancel then LuaTimer:cancel(_G.NCL_Fly.timer) end
        if _G.NCL_Fly.win then GUIManager:destroyGUIWindow(_G.NCL_Fly.win) end
    end)
end

pcall(function()
    if _G.DeltaGO and _G.DeltaGO.isOpen and type(_G.DeltaGO.close) == 'function' then
        _G.DeltaGO.close()
    end
end)

local F = { on = true, timer = nil, upHeld = false, dnHeld = false, speedY = 0.55, win = nil, btn = nil }
_G.NCL_Fly = F

local function applyFly(enable)
    local me = PlayerManager and PlayerManager:getClientPlayer()
    local p = me and me.Player
    if not p then return false end
    if enable then
        local was = false
        pcall(function() was = p:getIsFlying() == true end)
        if not was then
            pcall(function() p:moveEntity(VectorUtil.newVector3(0, 0.6, 0)) end)
        end
        pcall(function()
            local c = p:getCapabilities()
            if c then c.allowFlying = true; c.isFlying = true end
        end)
        pcall(function() p:setAllowFlying(true) end)
        pcall(function() p:setFlying(true) end)
        return true
    else
        pcall(function()
            local c = p:getCapabilities()
            if c then c.isFlying = false; c.allowFlying = false end
        end)
        pcall(function() p:setFlying(false) end)
        pcall(function() p:setAllowFlying(false) end)
        return true
    end
end

local function refreshUI()
    if F.btn then
        pcall(function()
            F.btn:SetText(F.on and 'FLY: ON' or 'FLY: OFF')
            F.btn:SetBackgroundColor(F.on and { 0.13, 0.63, 1.0, 0.96 } or { 0.22, 0.24, 0.30, 0.94 })
        end)
    end
end

function _G.SetFly(on)
    F.on = on and true or false
    applyFly(F.on)
    refreshUI()
    pcall(function()
        if UIHelper and UIHelper.showToast then
            UIHelper.showToast(F.on and 'Fly ON' or 'Fly OFF', 1500)
        end
    end)
    return F.on
end

function _G.ToggleFly()
    return _G.SetFly(not F.on)
end

local function buildFlyUI()
    local root = nil
    pcall(function() root = GUISystem.Instance():GetRootWindow() end)
    if not root then return end
    local old = GUIManager:getWindowByName('NCL_FlyHud')
    if old then pcall(function() GUIManager:destroyGUIWindow(old) end) end
    local sw = 960
    pcall(function()
        local sz = root:GetPixelSize()
        if sz and sz.x and sz.x > 0 then sw = sz.x end
    end)

    local box = GUIManager:createGUIWindow('StaticText', 'NCL_FlyHud')
    if not box then return end
    box:SetArea({ 0, math.max(10, sw - 230) }, { 0, 74 }, { 0, 210 }, { 0, 42 })
    box:SetBackgroundColor({ 0.08, 0.10, 0.15, 0.88 })
    box:SetTouchable(true)
    box:SetLevel(1)
    box:SetAlwaysOnTop(true)
    root:AddChildWindow(box)
    F.win = box

    local bTog = GUIManager:createGUIWindow('StaticText', 'NCL_FlyTog')
    bTog:SetArea({ 0, 4 }, { 0, 4 }, { 0, 96 }, { 0, 34 })
    bTog:SetTextColor({ 1, 1, 1, 1 })
    bTog:SetTextHorzAlign(1)
    bTog:SetTextVertAlign(1)
    bTog:SetTouchable(true)
    box:AddChildWindow(bTog)
    F.btn = bTog
    bTog:registerEvent('WindowClick', function() _G.ToggleFly() end)

    local bUp = GUIManager:createGUIWindow('StaticText', 'NCL_FlyUp')
    bUp:SetArea({ 0, 104 }, { 0, 4 }, { 0, 48 }, { 0, 34 })
    bUp:SetText('UP')
    bUp:SetBackgroundColor({ 0.18, 0.55, 0.30, 0.95 })
    bUp:SetTextColor({ 1, 1, 1, 1 })
    bUp:SetTextHorzAlign(1)
    bUp:SetTextVertAlign(1)
    bUp:SetTouchable(true)
    box:AddChildWindow(bUp)
    bUp:registerEvent('WindowTouchDown', function() F.upHeld = true end)
    bUp:registerEvent('WindowTouchUp', function() F.upHeld = false end)
    bUp:registerEvent('WindowDragEnd', function() F.upHeld = false end)

    local bDn = GUIManager:createGUIWindow('StaticText', 'NCL_FlyDn')
    bDn:SetArea({ 0, 156 }, { 0, 4 }, { 0, 48 }, { 0, 34 })
    bDn:SetText('DN')
    bDn:SetBackgroundColor({ 0.65, 0.25, 0.22, 0.95 })
    bDn:SetTextColor({ 1, 1, 1, 1 })
    bDn:SetTextHorzAlign(1)
    bDn:SetTextVertAlign(1)
    bDn:SetTouchable(true)
    box:AddChildWindow(bDn)
    bDn:registerEvent('WindowTouchDown', function() F.dnHeld = true end)
    bDn:registerEvent('WindowTouchUp', function() F.dnHeld = false end)
    bDn:registerEvent('WindowDragEnd', function() F.dnHeld = false end)

    refreshUI()
end

local function startFly()
    buildFlyUI()
    _G.SetFly(true)
    F.timer = LuaTimer:scheduleTimer(function()
        if not F.on then return end
        local me = PlayerManager and PlayerManager:getClientPlayer()
        local p = me and me.Player
        if not p then return end
        pcall(function() p:setAllowFlying(true); p:setFlying(true) end)
        if F.upHeld then
            pcall(function() p:moveEntity(VectorUtil.newVector3(0, F.speedY, 0)) end)
        elseif F.dnHeld then
            pcall(function() p:moveEntity(VectorUtil.newVector3(0, -F.speedY, 0)) end)
        end
    end, 40, -1)
    print('[DeltaGO] Fly Script loaded!')
end

local _, isMain = coroutine.running()
if isMain == false and LuaTimer and LuaTimer.scheduleTimer then
    LuaTimer:scheduleTimer(startFly, 180, 1)
else
    startFly()
end
