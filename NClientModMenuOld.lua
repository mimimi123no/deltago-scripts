

local pcall = pcall
local type = type
local tostring = tostring
local tonumber = tonumber
local math = math
local pairs = pairs
local ipairs = ipairs
local load = load
local loadstring = loadstring

-- Dynamic global resolution from _G at call-time (prevents startup nil-capture)

local HorizontalAlignment = HorizontalAlignment or { Left = 0, Center = 1, Right = 2 }
local VerticalAlignment = VerticalAlignment or { Top = 0, Center = 1, Bottom = 2 }

local GUIType = GUIType or {
    Layout = "Layout",
    Window = "DefaultWindow",
    StaticText = "StaticText",
    StaticImage = "StaticImage",
    Button = "Button",
    Edit = "Edit",
}

local GUIEvent = GUIEvent or {
    Click = "WindowClick",
    ButtonClick = "WindowClick",
    TouchDown = "WindowTouchDown",
    TouchUp = "WindowTouchUp",
    TouchMove = "WindowTouchMove",
}

-- ============================================================================
-- GLOBAL STATE
-- ============================================================================
SpeedHackValue = 500
SpeedEnabled = false
SpeedHackTimer = nil

InfJumpEnabled = false

TracerEnabled = false
TracerTimer = nil

ESP_Line_Active = false
ESP_Line_Ticker = nil
NClient_Line_Cache = {}

ESP_Box_Active = false
ESP_Box_Ticker = nil
NPanel_3D_Cache = {}

ESP_2D_Active = false
ESP_2D_Ticker = nil
NPanel_2D_Cache = {}

ESP_Health_Active = false
ESP_Health_Ticker = nil
NPanel_HP_Cache = {}

ESP_Skel_Active = false
ESP_Skel_Ticker = nil
NPanel_Skel_Cache = {}
NSkel_State = {}
local SKEL_LINE_COUNT = 6

local function IsEntityAliveSafe(target)
    if not target then return false end
    local ok, alive = pcall(function()
        return target:isEntityAlive()
    end)
    return ok and alive == true
end

MenuVisible = false
NClient_ToggleBtn = nil
NClient_MenuPanel = nil
NClient_BtnWidgets = {}

-- ============================================================================
-- HELPER: TOAST (PURE ASCII)
-- ============================================================================
function Toast(msg, timeMs)
    pcall(function()
        if UIHelper and UIHelper.showToast then
            UIHelper.showToast(tostring(msg), timeMs or 3000)
            if ToastText then
                local root = nil
                if GUIManager and GUIManager.getMainControl then root = GUIManager:getMainControl() end
                if not root and GUISystem and GUISystem.Instance then root = GUISystem.Instance():GetRootWindow() end
                if root and ToastText:GetParent() ~= root then
                    pcall(function() root:AddChildWindow(ToastText) end)
                end
            end
        end
    end)
    pcall(function()
        if HostApi and HostApi.log then
            HostApi.log('[NCLIENT_TOAST] ' .. tostring(msg), 2)
        end
    end)
end

-- ============================================================================
-- HELPER: DRAW UI LINE
-- ============================================================================
function DrawUILine(ui, p1, p2, color, thickness, sw, sh)
    if not p1 or not p2 or not ui then return end
    local x1, y1 = p1.x * sw, p1.y * sh
    local x2, y2 = p2.x * sw, p2.y * sh
    local dx, dy = x2 - x1, y2 - y1
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist <= 0.01 then
        ui:SetVisible(false)
        return
    end
    ui:SetVisible(true)
    ui:SetBackgroundColor(color)
    pcall(function()
        ui:SetHorizontalAlignment(HorizontalAlignment.Left)
        ui:SetVerticalAlignment(VerticalAlignment.Top)
    end)
    ui:SetWidth({0, dist})
    ui:SetHeight({0, thickness or 2})
    ui:SetXPosition({0, x1 + dx / 2 - dist / 2})
    ui:SetYPosition({0, y1 + dy / 2 - (thickness or 2) / 2})
    pcall(function()
        ui:SetRotate(math.deg(math.atan2(dy, dx)))
    end)
end

-- ============================================================================
-- 1. SPEED & SET SPEED
-- ============================================================================
function Speed()
    SpeedEnabled = not SpeedEnabled
    _G["togSpeed"] = SpeedEnabled
    UpdateButtonState("Speed", SpeedEnabled)

    local meWrapper = PlayerManager:getClientPlayer()
    if not meWrapper or not meWrapper.Player then
        SpeedEnabled = false
        _G["togSpeed"] = false
        UpdateButtonState("Speed", false)
        return
    end
    local player = meWrapper.Player

    if SpeedEnabled then
        Toast("Speed ON (" .. SpeedHackValue .. ")", 2500)
        if SpeedHackTimer then LuaTimer:cancel(SpeedHackTimer); SpeedHackTimer = nil end
        pcall(function() player:setSpeedAdditionLevel(SpeedHackValue) end)
        SpeedHackTimer = LuaTimer:scheduleTimer(function()
            local me = PlayerManager:getClientPlayer()
            if me and me.Player then
                me.Player:setSpeedAdditionLevel(SpeedHackValue)
            else
                if SpeedHackTimer then LuaTimer:cancel(SpeedHackTimer); SpeedHackTimer = nil end
                SpeedEnabled = false
                _G["togSpeed"] = false
                UpdateButtonState("Speed", false)
            end
        end, 1000, -1)
    else
        Toast("Speed OFF", 2000)
        if SpeedHackTimer then LuaTimer:cancel(SpeedHackTimer); SpeedHackTimer = nil end
        pcall(function() player:setSpeedAdditionLevel(100) end)
    end
end

function SetSpeedValue()
    local speeds = { 300, 500, 800, 1200, 2000 }
    local nextSpeed = 500
    for i, s in ipairs(speeds) do
        if SpeedHackValue == s then
            nextSpeed = speeds[(i % #speeds) + 1]
            break
        end
    end
    SpeedHackValue = nextSpeed
    Toast("Speed Set To: " .. SpeedHackValue, 2500)
    if NClient_BtnWidgets["Set Speed"] then
        NClient_BtnWidgets["Set Speed"]:SetText("Speed:" .. SpeedHackValue)
    end
    if SpeedEnabled then
        local me = PlayerManager:getClientPlayer()
        if me and me.Player then
            pcall(function() me.Player:setSpeedAdditionLevel(SpeedHackValue) end)
        end
    end
end

-- ============================================================================
-- 2. INFINITE JUMP
-- ============================================================================
function InfJump()
    InfJumpEnabled = not InfJumpEnabled
    _G["togInfJump"] = InfJumpEnabled
    UpdateButtonState("Inf Jump", InfJumpEnabled)

    pcall(function()
        ClientHelper.putBoolPrefs("EnableDoubleJumps", InfJumpEnabled)
        if InfJumpEnabled then
            ClientHelper.putIntPrefs("InTheAirCntLimit", 999999)
            ClientHelper.putIntPrefs("InTheAirTimeLimit", -1)
        else
            -- Restore conservative defaults so disabling the feature actually takes effect.
            ClientHelper.putIntPrefs("InTheAirCntLimit", 1)
            ClientHelper.putIntPrefs("InTheAirTimeLimit", 0)
        end
    end)
    Toast(InfJumpEnabled and "Infinite Jump ON" or "Infinite Jump OFF", 2500)
end

-- ============================================================================
-- 3. TRACER (GUIDE ARROW TO PLAYERS)
-- ============================================================================
function Tracer()
    TracerEnabled = not TracerEnabled
    _G["togTracer"] = TracerEnabled
    UpdateButtonState("Tracer", TracerEnabled)
    Toast(TracerEnabled and "Tracer ON" or "Tracer OFF", 2000)

    local me = PlayerManager:getClientPlayer()
    if not me or not me.Player then
        TracerEnabled = false
        _G["togTracer"] = false
        UpdateButtonState("Tracer", false)
        return
    end

    if TracerEnabled then
        if TracerTimer then LuaTimer:cancel(TracerTimer); TracerTimer = nil end
        TracerTimer = LuaTimer:scheduleTimer(function()
            local m = PlayerManager:getClientPlayer()
            if not m or not m.Player then
                if TracerTimer then LuaTimer:cancel(TracerTimer); TracerTimer = nil end
                return
            end
            pcall(function() m.Player:deleteAllGuideArrow() end)
            for _, c_player in pairs(PlayerManager:getPlayers()) do
                if c_player ~= m and c_player.getPosition and c_player:getPosition() then
                    pcall(function() m.Player:addGuideArrow(c_player:getPosition()) end)
                end
            end
        end, 500, -1)
    else
        if TracerTimer then LuaTimer:cancel(TracerTimer); TracerTimer = nil end
        pcall(function() me.Player:deleteAllGuideArrow() end)
    end
end

-- ============================================================================
-- 4. ESP LINE
-- ============================================================================
function ToggleESPLine()
    if ESP_Line_Active then
        ESP_Line_Active = false
        _G["togToggleESPLine"] = false
        UpdateButtonState("ESP Line", false)

        if ESP_Line_Ticker then
            LuaTimer:cancel(ESP_Line_Ticker)
            ESP_Line_Ticker = nil
        end
        for _, line in pairs(NClient_Line_Cache) do
            if line then GUIManager:destroyGUIWindow(line) end
        end
        NClient_Line_Cache = {}
        Toast("ESP Line OFF", 2000)
        return
    end

    ESP_Line_Active = true
    _G["togToggleESPLine"] = true
    UpdateButtonState("ESP Line", true)
    Toast("ESP Line ON", 2500)

    ESP_Line_Ticker = LuaTimer:scheduleTimer(function()
        local me = PlayerManager:getClientPlayer()
        local players = PlayerManager:getPlayers()
        if not me or not players then return end

        local cam = SceneManager.Instance():getMainCamera()
        if not cam then return end
        local root = GUISystem.Instance():GetRootWindow()
        if not root then return end
        local _espPixel = root:GetPixelSize()
        local sw, sh = _espPixel.x, _espPixel.y
        local camPos, camDir = cam:getPosition(), cam:getDirection()

        for id, obj in pairs(NClient_Line_Cache) do
            local exists = false
            for _, p in pairs(players) do
                if p.userId == id then exists = true; break end
            end
            if not exists then
                GUIManager:destroyGUIWindow(obj)
                NClient_Line_Cache[id] = nil
            end
        end

        local startX, startY = sw * 0.5, sh * 0.5

        for _, target in pairs(players) do
            if target and target.userId ~= me.userId then
                local entity = target.Player
                local lineObj = NClient_Line_Cache[target.userId]
                if not lineObj then
                    lineObj = GUIManager:createGUIWindow(GUIType.StaticText, "NL_" .. target.userId)
                    pcall(function() lineObj:SetLevel(99); lineObj:SetAlwaysOnTop(true) end)
                    root:AddChildWindow(lineObj)
                    NClient_Line_Cache[target.userId] = lineObj
                end

                if lineObj then
                    if not entity or not IsEntityAliveSafe(target) then
                        lineObj:SetVisible(false)
                    else
                        local isAlly = false
                        pcall(function() isAlly = (me:getTeamId() == target:getTeamId()) end)
                        local lineColor = isAlly and {0, 1, 0, 1} or {1, 0, 0, 1}

                        local pos = entity:getPosition(0)
                        local dist3D = math.sqrt((pos.x - camPos.x)^2 + (pos.y - camPos.y)^2 + (pos.z - camPos.z)^2)
                        local dot = (pos.x - camPos.x) * camDir.x + (pos.y - camPos.y) * camDir.y + (pos.z - camPos.z) * camDir.z
                        if dot > 0 and dist3D < 500 then
                            local height = entity:getHeight() or 1.9
                            local center2D = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y + height / 2, z = pos.z})
                            if center2D and center2D.z > 0 then
                                local p2d = {x = center2D.x, y = center2D.y, z = center2D.z}
                                local p1Norm = {x = startX / sw, y = startY / sh}
                                DrawUILine(lineObj, p1Norm, p2d, lineColor, 2, sw, sh)
                            else
                                lineObj:SetVisible(false)
                            end
                        else
                            lineObj:SetVisible(false)
                        end
                    end
                end
            end
        end
    end, 16, -1)
end

-- ============================================================================
-- 5. ESP 2D BOX
-- ============================================================================
local function GetESP2DComponents(userId)
    if NPanel_2D_Cache[userId] then return NPanel_2D_Cache[userId] end
    local root = GUISystem.Instance():GetRootWindow()
    local box = {}
    for i = 1, 4 do
        local l = GUIManager:createGUIWindow(GUIType.StaticText, "N2D_" .. userId .. "_" .. i)
        pcall(function() l:SetLevel(99); l:SetAlwaysOnTop(true) end)
        root:AddChildWindow(l)
        box[i] = l
    end
    NPanel_2D_Cache[userId] = box
    return box
end

function ToggleESP2D()
    if ESP_2D_Active then
        ESP_2D_Active = false
        _G["togToggleESP2D"] = false
        UpdateButtonState("ESP 2D", false)
        if ESP_2D_Ticker then
            LuaTimer:cancel(ESP_2D_Ticker)
            ESP_2D_Ticker = nil
        end
        for _, box in pairs(NPanel_2D_Cache) do
            for i = 1, 4 do if box[i] then box[i]:SetVisible(false) end end
        end
        Toast("ESP 2D OFF", 2000)
        return
    end

    ESP_2D_Active = true
    _G["togToggleESP2D"] = true
    UpdateButtonState("ESP 2D", true)
    Toast("ESP 2D ON", 2500)

    ESP_2D_Ticker = LuaTimer:scheduleTimer(function()
        local me = PlayerManager:getClientPlayer()
        local players = PlayerManager:getPlayers()
        local cam = SceneManager.Instance():getMainCamera()
        if not (me and players and cam) then return end
        local root = GUISystem.Instance():GetRootWindow()
        if not root then return end
        local _espPixel = root:GetPixelSize()
        local sw, sh = _espPixel.x, _espPixel.y
        local camPos, camDir = cam:getPosition(), cam:getDirection()

        for cachedUserId, box in pairs(NPanel_2D_Cache) do
            local stillInGame = false
            for _, p in pairs(players) do
                if p.userId == cachedUserId then stillInGame = true; break end
            end
            if not stillInGame then
                for i = 1, 4 do if box[i] then GUIManager:destroyGUIWindow(box[i]) end end
                NPanel_2D_Cache[cachedUserId] = nil
            end
        end

        for _, target in pairs(players) do
            if target and target.userId ~= me.userId then
                local box = GetESP2DComponents(target.userId)
                local entity = target.Player
                local isVisible = false
                if entity and IsEntityAliveSafe(target) then
                    local pos = entity:getPosition(0)
                    local dot = (pos.x - camPos.x) * camDir.x + (pos.y - camPos.y) * camDir.y + (pos.z - camPos.z) * camDir.z
                    local dist3D = math.sqrt((pos.x - camPos.x)^2 + (pos.y - camPos.y)^2 + (pos.z - camPos.z)^2)
                    if dot > 0 and dist3D < 500 then
                        local entityHeight = entity:getHeight() or 1.9
                        local pTop = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y + entityHeight, z = pos.z})
                        local pBot = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y - 0.1, z = pos.z})
                        if pTop and pTop.z > 0 and pBot and pBot.z > 0 then
                            isVisible = true
                            local isAlly = false
                            pcall(function() isAlly = (me:getTeamId() == target:getTeamId()) end)
                            local teamColor = isAlly and {0, 1, 0, 1} or {1, 0, 0, 1}
                            local h = pBot.y - pTop.y
                            local w = h * (sh / sw) * 0.45
                            local left = pTop.x - (w / 2)
                            local right = pTop.x + (w / 2)
                            local top = pTop.y
                            local bot = pBot.y
                            DrawUILine(box[1], {x = left, y = top}, {x = right, y = top}, teamColor, 2, sw, sh)
                            DrawUILine(box[2], {x = left, y = bot}, {x = right, y = bot}, teamColor, 2, sw, sh)
                            DrawUILine(box[3], {x = left, y = top}, {x = left, y = bot}, teamColor, 2, sw, sh)
                            DrawUILine(box[4], {x = right, y = top}, {x = right, y = bot}, teamColor, 2, sw, sh)
                        end
                    end
                end
                if not isVisible then
                    for i = 1, 4 do box[i]:SetVisible(false) end
                end
            end
        end
    end, 16, -1)
end

-- ============================================================================
-- 6. ESP 3D BOX
-- ============================================================================
local function GetESP3DComponents(userId)
    if NPanel_3D_Cache[userId] then return NPanel_3D_Cache[userId] end
    local root = GUISystem.Instance():GetRootWindow()
    local box = {}
    for i = 1, 12 do
        local l = GUIManager:createGUIWindow(GUIType.StaticText, "N3D_" .. userId .. "_" .. i)
        pcall(function() l:SetLevel(99); l:SetAlwaysOnTop(true) end)
        root:AddChildWindow(l)
        box[i] = l
    end
    NPanel_3D_Cache[userId] = box
    return box
end

function ToggleESP3D()
    if ESP_Box_Active then
        ESP_Box_Active = false
        _G["togToggleESP3D"] = false
        UpdateButtonState("ESP 3D", false)
        if ESP_Box_Ticker then
            LuaTimer:cancel(ESP_Box_Ticker)
            ESP_Box_Ticker = nil
        end
        for _, box in pairs(NPanel_3D_Cache) do
            for i = 1, 12 do if box[i] then box[i]:SetVisible(false) end end
        end
        Toast("ESP 3D OFF", 2000)
        return
    end

    ESP_Box_Active = true
    _G["togToggleESP3D"] = true
    UpdateButtonState("ESP 3D", true)
    Toast("ESP 3D ON", 2500)

    ESP_Box_Ticker = LuaTimer:scheduleTimer(function()
        local me = PlayerManager:getClientPlayer()
        local players = PlayerManager:getPlayers()
        local cam = SceneManager.Instance():getMainCamera()
        if not (me and players and cam) then return end
        local root = GUISystem.Instance():GetRootWindow()
        if not root then return end
        local _espPixel = root:GetPixelSize()
        local sw, sh = _espPixel.x, _espPixel.y
        local camPos, camDir = cam:getPosition(), cam:getDirection()

        for cachedUserId, box in pairs(NPanel_3D_Cache) do
            local stillInGame = false
            for _, p in pairs(players) do
                if p.userId == cachedUserId then stillInGame = true; break end
            end
            if not stillInGame then
                for i = 1, 12 do if box[i] then GUIManager:destroyGUIWindow(box[i]) end end
                NPanel_3D_Cache[cachedUserId] = nil
            end
        end

        for _, target in pairs(players) do
            if target and target.userId ~= me.userId then
                local box = GetESP3DComponents(target.userId)
                local entity = target.Player
                local isVisible = false

                if entity and IsEntityAliveSafe(target) then
                    local pos = entity:getPosition(0)
                    local dot = (pos.x - camPos.x) * camDir.x + (pos.y - camPos.y) * camDir.y + (pos.z - camPos.z) * camDir.z

                    if dot > 0 then
                        local isAlly = false
                        pcall(function() isAlly = (me:getTeamId() == target:getTeamId()) end)
                        local rgbColor = isAlly and {0, 1, 0, 1} or {1, 0, 0, 1}

                        local yaw = math.rad(entity:getYaw() or 0)
                        local cosY, sinY = math.cos(yaw), math.sin(yaw)
                        local corners = {{-0.45, -0.45}, {0.45, -0.45}, {0.45, 0.45}, {-0.45, 0.45}}
                        local pts2D = {}
                        local onScreen = true
                        local entityHeight = entity:getHeight() or 1.9

                        for i = 1, 4 do
                            local rx = corners[i][1] * cosY - corners[i][2] * sinY
                            local rz = corners[i][1] * sinY + corners[i][2] * cosY
                            local pB = Blockman.Instance():getScreenPos({x = pos.x + rx, y = pos.y - 0.1, z = pos.z + rz})
                            local pT = Blockman.Instance():getScreenPos({x = pos.x + rx, y = pos.y + entityHeight, z = pos.z + rz})

                            if not (pB and pB.z > 0 and pT and pT.z > 0) then
                                onScreen = false; break
                            end
                            pts2D[i], pts2D[i+4] = {x = pB.x * sw, y = pB.y * sh}, {x = pT.x * sw, y = pT.y * sh}
                        end

                        if onScreen then
                            isVisible = true
                            DrawUILine(box[1], {x=pts2D[1].x/sw, y=pts2D[1].y/sh}, {x=pts2D[2].x/sw, y=pts2D[2].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[2], {x=pts2D[2].x/sw, y=pts2D[2].y/sh}, {x=pts2D[3].x/sw, y=pts2D[3].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[3], {x=pts2D[3].x/sw, y=pts2D[3].y/sh}, {x=pts2D[4].x/sw, y=pts2D[4].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[4], {x=pts2D[4].x/sw, y=pts2D[4].y/sh}, {x=pts2D[1].x/sw, y=pts2D[1].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[5], {x=pts2D[5].x/sw, y=pts2D[5].y/sh}, {x=pts2D[6].x/sw, y=pts2D[6].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[6], {x=pts2D[6].x/sw, y=pts2D[6].y/sh}, {x=pts2D[7].x/sw, y=pts2D[7].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[7], {x=pts2D[7].x/sw, y=pts2D[7].y/sh}, {x=pts2D[8].x/sw, y=pts2D[8].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[8], {x=pts2D[8].x/sw, y=pts2D[8].y/sh}, {x=pts2D[5].x/sw, y=pts2D[5].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[9], {x=pts2D[1].x/sw, y=pts2D[1].y/sh}, {x=pts2D[5].x/sw, y=pts2D[5].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[10], {x=pts2D[2].x/sw, y=pts2D[2].y/sh}, {x=pts2D[6].x/sw, y=pts2D[6].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[11], {x=pts2D[3].x/sw, y=pts2D[3].y/sh}, {x=pts2D[7].x/sw, y=pts2D[7].y/sh}, rgbColor, 2, sw, sh)
                            DrawUILine(box[12], {x=pts2D[4].x/sw, y=pts2D[4].y/sh}, {x=pts2D[8].x/sw, y=pts2D[8].y/sh}, rgbColor, 2, sw, sh)
                        end
                    end
                end

                if not isVisible then
                    for i = 1, 12 do box[i]:SetVisible(false) end
                end
            end
        end
    end, 16, -1)
end

-- ============================================================================
-- 7. ESP HEALTH
-- ============================================================================
local function GetESPHealthComponents(userId)
    if NPanel_HP_Cache[userId] then return NPanel_HP_Cache[userId] end
    local root = GUISystem.Instance():GetRootWindow()
    local box = {}
    box.info = GUIManager:createGUIWindow(GUIType.StaticText, "NHP_I_" .. userId)
    box.info:SetTextScale(0.85)
    box.info:SetTextHorzAlign(HorizontalAlignment.Center)
    pcall(function() box.info:SetLevel(99); box.info:SetAlwaysOnTop(true) end)
    root:AddChildWindow(box.info)

    box.hpBg = GUIManager:createGUIWindow(GUIType.StaticText, "NHP_BG_" .. userId)
    box.hpBg:SetBackgroundColor({0, 0, 0, 1})
    pcall(function() box.hpBg:SetLevel(98); box.hpBg:SetAlwaysOnTop(true) end)
    root:AddChildWindow(box.hpBg)

    box.hpFg = GUIManager:createGUIWindow(GUIType.StaticText, "NHP_FG_" .. userId)
    box.hpFg:SetBackgroundColor({0, 1, 0, 1})
    box.hpBg:AddChildWindow(box.hpFg)

    NPanel_HP_Cache[userId] = box
    return box
end

function ToggleESPHealth()
    if ESP_Health_Active then
        ESP_Health_Active = false
        _G["togToggleESPHealth"] = false
        UpdateButtonState("ESP Health", false)
        if ESP_Health_Ticker then
            LuaTimer:cancel(ESP_Health_Ticker)
            ESP_Health_Ticker = nil
        end
        for _, box in pairs(NPanel_HP_Cache) do
            if box.info then box.info:SetVisible(false) end
            if box.hpBg then box.hpBg:SetVisible(false) end
            if box.hpFg then box.hpFg:SetVisible(false) end
        end
        Toast("ESP Health OFF", 2000)
        return
    end

    ESP_Health_Active = true
    _G["togToggleESPHealth"] = true
    UpdateButtonState("ESP Health", true)
    Toast("ESP Health ON", 2500)

    ESP_Health_Ticker = LuaTimer:scheduleTimer(function()
        local me = PlayerManager:getClientPlayer()
        local players = PlayerManager:getPlayers()
        local cam = SceneManager.Instance():getMainCamera()
        if not (me and players and cam) then return end
        local root = GUISystem.Instance():GetRootWindow()
        if not root then return end
        local _espPixel = root:GetPixelSize()
        local sw, sh = _espPixel.x, _espPixel.y
        local camPos, camDir = cam:getPosition(), cam:getDirection()

        for cachedUserId, box in pairs(NPanel_HP_Cache) do
            local stillInGame = false
            for _, p in pairs(players) do
                if p.userId == cachedUserId then stillInGame = true; break end
            end
            if not stillInGame then
                if box.info then GUIManager:destroyGUIWindow(box.info) end
                if box.hpBg then GUIManager:destroyGUIWindow(box.hpBg) end
                if box.hpFg then GUIManager:destroyGUIWindow(box.hpFg) end
                NPanel_HP_Cache[cachedUserId] = nil
            end
        end

        for _, target in pairs(players) do
            if target and target.userId ~= me.userId then
                local box = GetESPHealthComponents(target.userId)
                local entity = target.Player
                local isVisible = false

                if entity and IsEntityAliveSafe(target) then
                    local pos = entity:getPosition(0)
                    local dist3D = math.sqrt((pos.x - camPos.x)^2 + (pos.y - camPos.y)^2 + (pos.z - camPos.z)^2)
                    local dot = (pos.x - camPos.x) * camDir.x + (pos.y - camPos.y) * camDir.y + (pos.z - camPos.z) * camDir.z

                    if dot > 0 and dist3D < 500 then
                        local entityHeight = entity:getHeight() or 1.9
                        local pTop = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y + entityHeight, z = pos.z})
                        local pBot = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y - 0.1, z = pos.z})

                        if pTop and pTop.z > 0 and pBot and pBot.z > 0 then
                            isVisible = true
                            local curHP = target:getHealth() or 0
                            local maxHP = target:getMaxHealth() or 1
                            if maxHP <= 0 then maxHP = 1 end
                            local pct = math.max(0, math.min(1, curHP / maxHP))

                            local isAlly = false
                            pcall(function() isAlly = (me:getTeamId() == target:getTeamId()) end)
                            local teamColor = isAlly and {0, 1, 0, 1} or {1, 0, 0, 1}

                            local hpColor = {1 - pct, pct, 0, 1}
                            local name = target.name or target.nickName or ("ID:" .. target.userId)
                            box.info:SetVisible(true)
                            box.info:SetText(name .. " [" .. math.floor(curHP) .. " HP]")
                            box.info:SetTextColor(teamColor)

                            local tx, ty = pTop.x * sw, pTop.y * sh
                            local bx, by = pBot.x * sw, pBot.y * sh
                            box.info:SetArea({0, tx - 100}, {0, ty - 25}, {0, 200}, {0, 20})
                            local bH = math.max(1, by - ty)
                            local bW, bdr = 4, 1
                            local dynamicOffset = (bH * 0.225) + 6
                            local bX = tx - dynamicOffset

                            local fgH = bH * pct
                            box.hpBg:SetVisible(true)
                            box.hpBg:SetArea({0, bX - bdr}, {0, ty - bdr}, {0, bW + (bdr * 2)}, {0, bH + (bdr * 2)})
                            box.hpFg:SetVisible(true)
                            box.hpFg:SetArea({0, bdr}, {0, bdr + (bH - fgH)}, {0, bW}, {0, fgH})
                            box.hpFg:SetBackgroundColor(hpColor)
                        end
                    end
                end

                if not isVisible then
                    box.info:SetVisible(false)
                    box.hpBg:SetVisible(false)
                    box.hpFg:SetVisible(false)
                end
            end
        end
    end, 16, -1)
end

-- ============================================================================
-- 8. ESP SKELETON
-- ============================================================================
local function GetESPSkelComponents(userId)
    if NPanel_Skel_Cache[userId] then return NPanel_Skel_Cache[userId] end
    local root = GUISystem.Instance():GetRootWindow()
    local box = {}
    for i = 1, SKEL_LINE_COUNT do
        local l = GUIManager:createGUIWindow(GUIType.StaticText, "NSkel_" .. userId .. "_" .. i)
        pcall(function() l:SetLevel(99); l:SetAlwaysOnTop(true) end)
        root:AddChildWindow(l)
        box[i] = l
    end
    NPanel_Skel_Cache[userId] = box
    return box
end

function ToggleESPSkeleton()
    if ESP_Skel_Active then
        ESP_Skel_Active = false
        _G["togToggleESPSkeleton"] = false
        UpdateButtonState("ESP Skel", false)
        if ESP_Skel_Ticker then
            LuaTimer:cancel(ESP_Skel_Ticker)
            ESP_Skel_Ticker = nil
        end
        for _, box in pairs(NPanel_Skel_Cache) do
            for i = 1, SKEL_LINE_COUNT do if box[i] then box[i]:SetVisible(false) end end
        end
        Toast("ESP Skeleton OFF", 2000)
        return
    end

    ESP_Skel_Active = true
    _G["togToggleESPSkeleton"] = true
    UpdateButtonState("ESP Skel", true)
    Toast("ESP Skeleton ON", 2500)

    ESP_Skel_Ticker = LuaTimer:scheduleTimer(function()
        local me = PlayerManager:getClientPlayer()
        local players = PlayerManager:getPlayers()
        local cam = SceneManager.Instance():getMainCamera()
        if not (me and players and cam) then return end
        local root = GUISystem.Instance():GetRootWindow()
        if not root then return end
        local _espPixel = root:GetPixelSize()
        local sw, sh = _espPixel.x, _espPixel.y
        local camPos, camDir = cam:getPosition(), cam:getDirection()

        for cachedUserId, box in pairs(NPanel_Skel_Cache) do
            local stillInGame = false
            for _, p in pairs(players) do
                if p.userId == cachedUserId then stillInGame = true; break end
            end
            if not stillInGame then
                for i = 1, SKEL_LINE_COUNT do if box[i] then GUIManager:destroyGUIWindow(box[i]) end end
                NPanel_Skel_Cache[cachedUserId] = nil
                NSkel_State[cachedUserId] = nil
            end
        end

        for _, target in pairs(players) do
            if target and target.userId ~= me.userId then
                local box = GetESPSkelComponents(target.userId)
                local entity = target.Player
                local drawn = false

                if entity and IsEntityAliveSafe(target) then
                    local pos = entity:getPosition(0)
                    local dot = (pos.x - camPos.x) * camDir.x + (pos.y - camPos.y) * camDir.y + (pos.z - camPos.z) * camDir.z
                    if dot > 0 then
                        local isAlly = false
                        pcall(function() isAlly = (me:getTeamId() == target:getTeamId()) end)
                        local col = isAlly and {0, 1, 0, 1} or {1, 0, 0, 1}

                        local height = entity:getHeight() or 1.9
                        local head = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y + height, z = pos.z})
                        local chest = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y + height * 0.75, z = pos.z})
                        local pelvis = Blockman.Instance():getScreenPos({x = pos.x, y = pos.y + height * 0.45, z = pos.z})
                        local footL = Blockman.Instance():getScreenPos({x = pos.x - 0.25, y = pos.y, z = pos.z})
                        local footR = Blockman.Instance():getScreenPos({x = pos.x + 0.25, y = pos.y, z = pos.z})
                        local handL = Blockman.Instance():getScreenPos({x = pos.x - 0.4, y = pos.y + height * 0.6, z = pos.z})
                        local handR = Blockman.Instance():getScreenPos({x = pos.x + 0.4, y = pos.y + height * 0.6, z = pos.z})

                        if head and head.z > 0 and chest and chest.z > 0 and pelvis and pelvis.z > 0 then
                            drawn = true
                            DrawUILine(box[1], head, chest, col, 2, sw, sh)
                            DrawUILine(box[2], chest, pelvis, col, 2, sw, sh)
                            DrawUILine(box[3], chest, handL, col, 2, sw, sh)
                            DrawUILine(box[4], chest, handR, col, 2, sw, sh)
                            DrawUILine(box[5], pelvis, footL, col, 2, sw, sh)
                            DrawUILine(box[6], pelvis, footR, col, 2, sw, sh)
                        end
                    end
                end

                if not drawn then
                    for i = 1, SKEL_LINE_COUNT do box[i]:SetVisible(false) end
                end
            end
        end
    end, 16, -1)
end

-- ============================================================================
-- 9. RUN CODE
-- ============================================================================
function RunCode(customCode)
    local code = customCode
    if not code or code == "" then
        code = "Speed(); InfJump(); Toast('Running Default Combo!', 2000)"
    end
    local loader = loadstring or load
    local func, err = loader(code)
    if not func then
        Toast("Syntax Error: " .. tostring(err), 3000)
        return
    end
    local ok, runErr = pcall(func)
    if not ok then
        Toast("Runtime Error: " .. tostring(runErr), 3000)
    else
        Toast("Code Executed OK!", 2000)
    end
end

-- ============================================================================
-- ============================================================================
-- 10. MENU UI SYSTEM (PURE STATICTEXT - PURE ASCII - NO EMOJIS)
--     - Toggle button [MENU] draggable (position saved)
--     - Title bar draggable -> moves whole panel (position saved)
--     - Bottom tabs: MOVE / ESP / MISC
-- ============================================================================
function UpdateButtonState(name, isEnabled)
    local btn = NClient_BtnWidgets[name]
    if btn then
        pcall(function()
            if isEnabled then
                btn:SetBackgroundColor({ 0.9, 0.25, 0.25, 0.95 })
                btn:SetTextColor({ 1, 1, 1, 1 })
            else
                btn:SetBackgroundColor({ 0.15, 0.17, 0.24, 0.92 })
                btn:SetTextColor({ 0.7, 0.75, 0.85, 1 })
            end
        end)
    end
end

-- ---------------------------------------------------------------------------
-- UI CONSTANTS
-- ---------------------------------------------------------------------------
local PANEL_W = 360
local PANEL_H = 360
local TITLE_H = 42
local TAB_H = 38
local TAB_Y = PANEL_H - TAB_H - 8

local BTN_W = 165
local BTN_H = 52
local BTN_GAP_X = 8
local BTN_GAP_Y = 10
local BTN_X0 = 10
local BTN_Y0 = TITLE_H + 12

local PREF_BTN_X = 'NClient_Btn_X2'
local PREF_BTN_Y = 'NClient_Btn_Y2'
local PREF_PANEL_X = 'NClient_Panel_X2'
local PREF_PANEL_Y = 'NClient_Panel_Y2'

NClient_ActiveTab = NClient_ActiveTab or 'MOVE'
NClient_TabButtons = NClient_TabButtons or {}
NClient_FeatureButtons = NClient_FeatureButtons or {}

-- Resolve engine event names (fallback to plain string names)
local function EvName(key, fallback)
    local v = nil
    pcall(function()
        if GUIEvent then v = GUIEvent[key] end
    end)
    if v == nil then v = fallback end
    return v
end
local EV_DOWN = EvName('TouchDown', 'WindowTouchDown')
local EV_MOVE = EvName('TouchMove', 'WindowTouchMove')
local EV_UP = EvName('TouchUp', 'WindowTouchUp')
local EV_END = EvName('DragEnd', 'WindowDragEnd')

-- ============================================================================
-- HELPER: GET UI ROOT
-- ============================================================================
local function GetUIRoot()
    local root = nil
    pcall(function()
        if GUISystem and GUISystem.Instance then
            root = GUISystem.Instance():GetRootWindow()
        end
    end)
    if not root then
        pcall(function()
            if GUIManager and GUIManager.getMainControl then
                root = GUIManager:getMainControl()
            end
        end)
    end
    return root
end

-- ============================================================================
-- HELPER: POSITION SAVE / LOAD / DRAG
-- ============================================================================
local function SaveWinPos(win, kx, ky)
    pcall(function()
        local x, y = nil, nil
        pcall(function() x = win:GetXPosition() end)
        pcall(function() y = win:GetYPosition() end)
        if x and y then
            ClientHelper.putFloatPrefs(kx, x[2] or 0)
            ClientHelper.putFloatPrefs(ky, y[2] or 0)
        end
    end)
end

local function LoadWinPos(win, kx, ky)
    local ok = false
    pcall(function()
        local x = ClientHelper.getFloatPrefs(kx)
        local y = ClientHelper.getFloatPrefs(ky)
        if x and y and (x ~= 0 or y ~= 0) then
            win:SetHorizontalAlignment(HorizontalAlignment.Left)
            win:SetVerticalAlignment(VerticalAlignment.Top)
            win:SetXPosition({ 0, x })
            win:SetYPosition({ 0, y })
            ok = true
        end
    end)
    return ok
end

local function GetScreenSize(root)
    local sw, sh = 960, 540
    pcall(function()
        if root and root.GetPixelSize then
            local sz = root:GetPixelSize()
            if sz and sz.x and sz.y and sz.x > 0 and sz.y > 0 then
                sw, sh = sz.x, sz.y
            end
        end
    end)
    return sw, sh
end

local function MakeDraggable(handle, target, onDrop)
    if not handle then return end
    if not target then target = handle end
    local dragging = false
    local sx, sy, ox, oy = 0, 0, 0, 0
    local tw, th = 0, 0
    local moved = 0
    pcall(function()
        handle:registerEvent('WindowTouchDown', function(args)
            local pos = args and args.position
            sx = (pos and pos.x) or 0
            sy = (pos and pos.y) or 0
            moved = 0
            dragging = true
            NClient_Dragging = true
            NClient_Dragged = false
            pcall(function()
                local p1 = target:GetXPosition()
                local p2 = target:GetYPosition()
                ox = (p1 and p1[2]) or 0
                oy = (p2 and p2[2]) or 0
                if target.GetPixelSize then
                    local sz = target:GetPixelSize()
                    if sz then
                        tw = sz.x or 0
                        th = sz.y or 0
                    end
                end
            end)
        end)
        handle:registerEvent('WindowTouchMove', function(args)
            if not dragging then return end
            local pos = args and args.position
            if not pos then return end
            local dx = (pos.x or 0) - sx
            local dy = (pos.y or 0) - sy
            local d = math.abs(dx) + math.abs(dy)
            if d > moved then moved = d end
            if moved > 8 then NClient_Dragged = true end
            pcall(function()
                local sw, sh = GetScreenSize(GetUIRoot())
                local maxX = (tw > 0) and math.max(8, sw - tw - 4) or (sw - 40)
                local maxY = (th > 0) and math.max(8, sh - th - 4) or (sh - 40)
                local nx = math.max(4, math.min(maxX, math.floor(ox + dx)))
                local ny = math.max(4, math.min(maxY, math.floor(oy + dy)))
                target:SetHorizontalAlignment(HorizontalAlignment.Left)
                target:SetVerticalAlignment(VerticalAlignment.Top)
                if tw > 0 and th > 0 then
                    target:SetArea({ 0, nx }, { 0, ny }, { 0, tw }, { 0, th })
                else
                    target:SetXPosition({ 0, nx })
                    target:SetYPosition({ 0, ny })
                end
            end)
        end)
        local function finish()
            if not dragging then return end
            dragging = false
            NClient_Dragging = false
            if onDrop then pcall(onDrop) end
            pcall(function()
                if LuaTimer and LuaTimer.scheduleTimer then
                    LuaTimer:scheduleTimer(function() NClient_Dragged = false end, 350, 1)
                else
                    NClient_Dragged = false
                end
            end)
        end
        handle:registerEvent('WindowTouchUp', finish)
        handle:registerEvent('WindowDragEnd', finish)
    end)
end

-- ============================================================================
-- TABS
-- ============================================================================
local function ApplyTab(tabName)
    NClient_ActiveTab = tabName or 'MOVE'
    for label, rec in pairs(NClient_FeatureButtons) do
        pcall(function()
            if rec.tab == NClient_ActiveTab then
                rec.btn:SetVisible(true)
            else
                rec.btn:SetVisible(false)
            end
        end)
    end
    for name, tbtn in pairs(NClient_TabButtons) do
        pcall(function()
            if name == NClient_ActiveTab then
                tbtn:SetBackgroundColor({ 0.9, 0.25, 0.25, 0.95 })
                tbtn:SetTextColor({ 1, 1, 1, 1 })
            else
                tbtn:SetBackgroundColor({ 0.15, 0.17, 0.24, 0.92 })
                tbtn:SetTextColor({ 0.7, 0.75, 0.85, 1 })
            end
        end)
    end
    if NClient_StatusText then
        pcall(function()
            NClient_StatusText:SetText('Tab: ' .. tostring(NClient_ActiveTab) .. '   |   drag title to move')
        end)
    end
end

-- ============================================================================
-- SHOW / HIDE / TOGGLE
-- ============================================================================
function ShowMenu()
    pcall(function()
        if _G.DeltaGO and _G.DeltaGO.isOpen and type(_G.DeltaGO.close) == 'function' then
            _G.DeltaGO.close()
        end
    end)
    if NClient_MenuPanel then
        pcall(function()
            local root = GetUIRoot()
            if root and NClient_MenuPanel:GetParent() ~= root then
                pcall(function() root:AddChildWindow(NClient_MenuPanel) end)
            end
            NClient_MenuPanel:SetVisible(true)
        end)
    end
    MenuVisible = true
    -- Dat MenuVisible TRUOC roi moi day len: watchdog chi day khi menu dang mo
    RaiseMenu()
end

function HideMenu()
    if NClient_MenuPanel then
        pcall(function()
            NClient_MenuPanel:SetVisible(false)
        end)
    end
    MenuVisible = false
end

function ToggleMenu()
    if MenuVisible then
        HideMenu()
    else
        ShowMenu()
    end
end

-- ============================================================================
-- RAISE TO TOP  (fix "menu hien nhung dong bang" khi chay qua Delta Go)
--   Mod in-game duoc tao luc boot (TRUOC khi HUD dung) nen nam san tren cung.
--   Chay qua executor thi panel tao SAU khi HUD da xong -> lop touch cua game
--   (vung xoay camera full-screen) nam TREN panel => panel nhin thay nhung moi
--   cu cham bi game nuot, khong bam/keo duoc.
--   MoveFront = dua window len DAU danh sach ve (khac SetLevel). Phai lam lai
--   dinh ky vi engine chen window khac len bat cu luc nao.
-- ============================================================================
NClient_TopWatch = NClient_TopWatch or nil

local function RaiseWin(w)
    if not w then return end
    pcall(function() w:MoveFront() end)
    pcall(function() w:SetAlwaysOnTop(true) end)
    pcall(function() w:SetLevel(1) end)
end

function RaiseMenu()
    if NClient_MenuPanel then RaiseWin(NClient_MenuPanel) end
    if NClient_ToggleBtn then RaiseWin(NClient_ToggleBtn) end
end

local function StartTopWatch()
    if NClient_TopWatch then return end
    if not (LuaTimer and LuaTimer.scheduleTimer) then return end
    pcall(function()
        NClient_TopWatch = LuaTimer:scheduleTimer(function()
            if NClient_Dragging then return end
            if MenuVisible then RaiseWin(NClient_MenuPanel) end
            RaiseWin(NClient_ToggleBtn)
        end, 800, -1)
    end)
end

-- ============================================================================
-- HELPER: BIND CLICK (co fallback WindowTouchUp)
--   Engine ban 'WindowClick'. Mot so executor/context chi ban TouchUp =>
--   nut bam khong an du window da touchable. Fallback chi bat khi window DO
--   chua tung ban WindowClick, va delay 120ms de huy neu Click toi sau
--   (tranh an 2 lan: bat/tat lien tuc = tuong nhu khong an gi).
-- ============================================================================
local function BindClick(win, fn)
    if not win or type(fn) ~= 'function' then return end
    local clickSeen = false
    local pending = nil

    local function cancelPending()
        if pending and LuaTimer and LuaTimer.cancel then
            pcall(function() LuaTimer:cancel(pending) end)
        end
        pending = nil
    end

    pcall(function()
        win:registerEvent('WindowClick', function()
            clickSeen = true
            cancelPending()
            pcall(fn)
        end)
    end)

    pcall(function()
        win:registerEvent('WindowTouchUp', function()
            if clickSeen or NClient_Dragged then return end
            if not (LuaTimer and LuaTimer.scheduleTimer) then
                pcall(fn)
                return
            end
            cancelPending()
            pending = LuaTimer:scheduleTimer(function()
                pending = nil
                if clickSeen then return end
                pcall(fn)
            end, 120, 1)
        end)
    end)
end

-- ============================================================================
-- BUILD UI
-- ============================================================================
function EnsureMenuUI(forceRecreate)
    pcall(function()
        local root = GetUIRoot()
        if not root then return end

        -- ---------------------------------------------------------------
        -- 1. TOGGLE BUTTON [MENU] (draggable)
        -- ---------------------------------------------------------------
        local btn = GUIManager:getWindowByName('NClientToggleBtn')
        if btn then
            local p = nil
            pcall(function() p = btn:GetParent() end)
            if forceRecreate or p ~= root then
                pcall(function() GUIManager:destroyGUIWindow(btn) end)
                btn = nil
            end
        end

        if not btn then
            local sw, sh = GetScreenSize(root)
            local bx = math.max(8, math.floor((sw - 75) / 2))
            btn = GUIManager:createGUIWindow(GUIType.StaticText, 'NClientToggleBtn')
            if not btn then return end
            btn:SetArea({ 0, bx }, { 0, 16 }, { 0, 75 }, { 0, 36 })
            btn:SetBackgroundColor({ 0.85, 0.2, 0.2, 0.95 })
            btn:SetTextColor({ 1, 1, 1, 1 })
            btn:SetText('[MENU]')
            btn:SetTextHorzAlign(HorizontalAlignment.Center)
            btn:SetTextVertAlign(VerticalAlignment.Center)
            btn:SetTouchable(true)
            btn:SetLevel(1)
            btn:SetAlwaysOnTop(true)

            pcall(function()
                btn:registerEvent('WindowClick', function()
                    if NClient_Dragged then return end
                    ToggleMenu()
                end)
            end)
            MakeDraggable(btn, btn, function()
                SaveWinPos(btn, PREF_BTN_X, PREF_BTN_Y)
            end)
            pcall(function() root:AddChildWindow(btn) end)
            LoadWinPos(btn, PREF_BTN_X, PREF_BTN_Y)
        end
        btn:SetVisible(true)
        NClient_ToggleBtn = btn

        -- ---------------------------------------------------------------
        -- 2. MAIN PANEL
        -- ---------------------------------------------------------------
        local panel = GUIManager:getWindowByName('NClientMenuPanel')
        if panel then
            local p = nil
            pcall(function() p = panel:GetParent() end)
            if forceRecreate or p ~= root then
                pcall(function() GUIManager:destroyGUIWindow(panel) end)
                panel = nil
            end
        end

        if not panel then
            local sw, sh = GetScreenSize(root)
            local px = math.max(20, math.floor((sw - PANEL_W) / 2))
            local py = math.max(20, math.floor((sh - PANEL_H) / 2))
            panel = GUIManager:createGUIWindow(GUIType.StaticText, 'NClientMenuPanel')
            if not panel then return end
            panel:SetArea({ 0, px }, { 0, py }, { 0, PANEL_W }, { 0, PANEL_H })
            panel:SetBackgroundColor({ 0.08, 0.09, 0.14, 0.97 })
            panel:SetLevel(1)
            panel:SetAlwaysOnTop(true)
            panel:SetTouchable(true)

            NClient_TabButtons = {}
            NClient_FeatureButtons = {}

            -- -----------------------------------------------------------
            -- 2a. TITLE BAR (drag handle for whole panel)
            -- -----------------------------------------------------------
            local titleBar = GUIManager:createGUIWindow(GUIType.StaticText, 'NClientTitleBar')
            titleBar:SetArea({ 0, 0 }, { 0, 0 }, { 0, PANEL_W }, { 0, TITLE_H })
            titleBar:SetBackgroundColor({ 0.13, 0.16, 0.26, 1 })
            titleBar:SetTouchable(true)
            panel:AddChildWindow(titleBar)

            local title = GUIManager:createGUIWindow(GUIType.StaticText, 'NClientTitle')
            title:SetArea({ 0, 14 }, { 0, 9 }, { 0, 250 }, { 0, 24 })
            title:SetText('NCLIENT MOD MENU')
            title:SetTextColor({ 0.3, 0.8, 1.0, 1.0 })
            title:SetTextVertAlign(VerticalAlignment.Center)
            title:SetTouchable(false)
            titleBar:AddChildWindow(title)

            MakeDraggable(titleBar, panel, function()
                SaveWinPos(panel, PREF_PANEL_X, PREF_PANEL_Y)
            end)

            -- -----------------------------------------------------------
            -- 2b. CLOSE BUTTON (on top of title bar)
            -- -----------------------------------------------------------
            local closeBtn = GUIManager:createGUIWindow(GUIType.StaticText, 'NClientCloseBtn')
            closeBtn:SetArea({ 1, -36 }, { 0, 7 }, { 0, 28 }, { 0, 28 })
            closeBtn:SetText('[X]')
            closeBtn:SetTextColor({ 1, 1, 1, 1 })
            closeBtn:SetBackgroundColor({ 0.6, 0.1, 0.1, 0.95 })
            closeBtn:SetTextHorzAlign(HorizontalAlignment.Center)
            closeBtn:SetTextVertAlign(VerticalAlignment.Center)
            closeBtn:SetTouchable(true)
            BindClick(closeBtn, function() HideMenu() end)
            panel:AddChildWindow(closeBtn)

            -- -----------------------------------------------------------
            -- 2c. FEATURE BUTTONS (grouped by tab)
            -- -----------------------------------------------------------
            local features = {
                { label = 'Speed',      tab = 'MOVE', action = function() Speed() end },
                { label = 'Set Speed',  tab = 'MOVE', action = function() SetSpeedValue() end },
                { label = 'Inf Jump',   tab = 'MOVE', action = function() InfJump() end },
                { label = 'Tracer',     tab = 'ESP',  action = function() Tracer() end },
                { label = 'ESP Line',   tab = 'ESP',  action = function() ToggleESPLine() end },
                { label = 'ESP 2D',     tab = 'ESP',  action = function() ToggleESP2D() end },
                { label = 'ESP 3D',     tab = 'ESP',  action = function() ToggleESP3D() end },
                { label = 'ESP Health', tab = 'ESP',  action = function() ToggleESPHealth() end },
                { label = 'ESP Skel',   tab = 'ESP',  action = function() ToggleESPSkeleton() end },
                { label = 'RunCode',    tab = 'MISC', action = function() RunCode() end },
                { label = 'Hide Menu',  tab = 'MISC', action = function() HideMenu() end },
                { label = 'Reload UI',  tab = 'MISC', action = function() EnsureMenuUI(true) end },
            }

            local rowIndex = {}
            for _, feat in ipairs(features) do
                local r = rowIndex[feat.tab] or 0
                rowIndex[feat.tab] = r + 1

                local col = r % 2
                local row = math.floor(r / 2)
                local posX = BTN_X0 + col * (BTN_W + BTN_GAP_X)
                local posY = BTN_Y0 + row * (BTN_H + BTN_GAP_Y)

                local fBtn = GUIManager:createGUIWindow(GUIType.StaticText, 'NCBtn_' .. feat.label)
                fBtn:SetArea({ 0, posX }, { 0, posY }, { 0, BTN_W }, { 0, BTN_H })
                fBtn:SetText(feat.label)
                fBtn:SetTextHorzAlign(HorizontalAlignment.Center)
                fBtn:SetTextVertAlign(VerticalAlignment.Center)
                fBtn:SetBackgroundColor({ 0.15, 0.17, 0.24, 0.92 })
                fBtn:SetTextColor({ 0.7, 0.75, 0.85, 1 })
                fBtn:SetTouchable(true)

                local actionFunc = feat.action
                BindClick(fBtn, actionFunc)

                panel:AddChildWindow(fBtn)
                NClient_BtnWidgets[feat.label] = fBtn
                NClient_FeatureButtons[feat.label] = { btn = fBtn, tab = feat.tab }
            end

            -- -----------------------------------------------------------
            -- 2d. STATUS LINE
            -- -----------------------------------------------------------
            local status = GUIManager:createGUIWindow(GUIType.StaticText, 'NClientStatus')
            status:SetArea({ 0, 14 }, { 0, TAB_Y - 44 }, { 0, PANEL_W - 28 }, { 0, 22 })
            status:SetText('Tab: MOVE   |   drag title to move')
            status:SetTextColor({ 0.45, 0.5, 0.6, 1 })
            status:SetTextHorzAlign(HorizontalAlignment.Left)
            status:SetTextVertAlign(VerticalAlignment.Center)
            status:SetTouchable(false)
            panel:AddChildWindow(status)
            NClient_StatusText = status

            -- -----------------------------------------------------------
            -- 2e. TAB BAR (bottom)
            -- -----------------------------------------------------------
            local tabNames = { 'MOVE', 'ESP', 'MISC' }
            local tabW = 110
            local tabGap = 8
            local tx = 10
            for _, tname in ipairs(tabNames) do
                local tb = GUIManager:createGUIWindow(GUIType.StaticText, 'NCTab_' .. tname)
                tb:SetArea({ 0, tx }, { 0, TAB_Y }, { 0, tabW }, { 0, TAB_H })
                tb:SetText(tname)
                tb:SetTextHorzAlign(HorizontalAlignment.Center)
                tb:SetTextVertAlign(VerticalAlignment.Center)
                tb:SetBackgroundColor({ 0.15, 0.17, 0.24, 0.92 })
                tb:SetTextColor({ 0.7, 0.75, 0.85, 1 })
                tb:SetTouchable(true)

                local nm = tname
                BindClick(tb, function() ApplyTab(nm) end)

                panel:AddChildWindow(tb)
                NClient_TabButtons[nm] = tb
                tx = tx + tabW + tabGap
            end

            ApplyTab(NClient_ActiveTab)
            pcall(function() root:AddChildWindow(panel) end)
            LoadWinPos(panel, PREF_PANEL_X, PREF_PANEL_Y)
            panel:SetVisible(MenuVisible == true)
        end

        NClient_MenuPanel = panel
    end)
    -- ⛔ NGOAI pcall: build loi giua duong van phai day menu len tren + bat watchdog
    RaiseMenu()
    StartTopWatch()
end

local function NClientBootMenu()
    pcall(function()
        if _G.DeltaGO and _G.DeltaGO.isOpen and type(_G.DeltaGO.close) == 'function' then
            _G.DeltaGO.close()
        end
    end)
    local function doOpen()
        pcall(function()
            EnsureMenuUI(true)
            ShowMenu()
            Toast('NCLIENT OLD v3', 2000)
        end)
    end
    local _, isMain = coroutine.running()
    if isMain == false and LuaTimer and LuaTimer.scheduleTimer then
        LuaTimer:scheduleTimer(doOpen, 180, 1)
    else
        doOpen()
    end
end
NClientBootMenu()
