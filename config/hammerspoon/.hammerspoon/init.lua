require("hs.ipc")

local spaces = require("hs.spaces")
local screen = require("hs.screen")
local axuielement = require("hs.axuielement")

local log = hs.logger.new("spaces", "info")

local function reportError(action, err)
    local msg = string.format("%s failed: %s", action, tostring(err or "unknown error"))
    log.e(msg)
    hs.alert.show(msg)
end

local function findChild(element, identifier, predicate)
    for _, child in ipairs(element:attributeValue("AXChildren") or {}) do
        if child.AXIdentifier == identifier and (not predicate or predicate(child)) then
            return child
        end
    end
end

-- macOS 27 hosts Mission Control in WindowManager with mc.display at the top
-- level; older versions nest it under the Dock's "mc" group. Check both.
local function findSpacesGroup(screenID)
    for _, bundleID in ipairs({ "com.apple.WindowManager", "com.apple.dock" }) do
        local app = hs.application.applicationsForBundleID(bundleID)[1]
        if app then
            local root = axuielement.applicationElement(app)
            root = findChild(root, "mc") or root
            local display = findChild(root, "mc.display", function(e)
                return e.AXDisplayID == screenID
            end)
            local spacesGroup = display and findChild(display, "mc.spaces")
            if spacesGroup then
                return spacesGroup
            end
        end
    end
end

-- Desktop buttons in Mission Control, in the same order as spacesForScreen.
local function desktopButtons(spacesGroup, expectedCount)
    local list = findChild(spacesGroup, "mc.spaces.list")
    local buttons = list and list:attributeValue("AXChildren") or {}
    if #buttons ~= expectedCount then
        return nil, string.format("space count mismatch (%d buttons, %d spaces)", #buttons, expectedCount)
    end
    return buttons
end

-- Act on the screen under the mouse; focus may stay on another screen when
-- the current space has no windows.
local function targetScreen()
    return hs.mouse.getCurrentScreen() or screen.mainScreen()
end

-- Menubar indicator ---------------------------------------------------------

local function shortScreenName(scr)
    return (scr:name() or "?"):match("^(%S+)") or "?"
end

local function updateMenubar()
    if not SpacesMenubar then
        return
    end
    local screens = screen.allScreens()
    table.sort(screens, function(a, b)
        local fa, fb = a:fullFrame(), b:fullFrame()
        if fa.x ~= fb.x then
            return fa.x < fb.x
        end
        return fa.y < fb.y
    end)

    local parts = {}
    for _, scr in ipairs(screens) do
        local screenSpaces = spaces.spacesForScreen(scr) or {}
        local index = hs.fnutils.indexOf(screenSpaces, spaces.activeSpaceOnScreen(scr)) or "?"
        table.insert(parts, string.format("%s %s/%d", shortScreenName(scr), index, #screenSpaces))
    end
    SpacesMenubar:setTitle(table.concat(parts, " · "))
end

-- Globals so the objects are not garbage collected.
SpacesMenubar = hs.menubar.new()
SpacesWatcher = spaces.watcher.new(updateMenubar):start()
SpacesScreenWatcher = screen.watcher.new(updateMenubar):start()
updateMenubar()

-- Mission Control driver ----------------------------------------------------

local mcTimer

-- Open Mission Control, wait for the spaces group of the given screen to
-- appear, run `action(spacesGroup)`, then close Mission Control.
-- `action` returns true on success, or nil plus an error message.
-- Pass `opts.selfClosing` when the action itself leaves Mission Control
-- (e.g. pressing a desktop button).
local function withMissionControl(name, screenID, action, opts)
    if mcTimer and mcTimer:running() then
        return
    end
    opts = opts or {}

    local deadline = hs.timer.secondsSinceEpoch() + 2
    spaces.toggleMissionControl()

    mcTimer = hs.timer.doEvery(0.1, function()
        local spacesGroup = findSpacesGroup(screenID)
        if spacesGroup then
            mcTimer:stop()
            local ok, err = action(spacesGroup)
            if not (ok and opts.selfClosing) then
                hs.timer.doAfter(0.3, spaces.toggleMissionControl)
            end
            if not ok then
                reportError(name, err)
            end
            -- Adding/removing spaces does not fire the spaces watcher
            hs.timer.doAfter(1, updateMenubar)
        elseif hs.timer.secondsSinceEpoch() > deadline then
            mcTimer:stop()
            spaces.toggleMissionControl()
            reportError(name, "Mission Control spaces group not found")
        end
    end)
end

-- Actions -------------------------------------------------------------------

local function createNewSpace()
    local screenID = targetScreen():id()
    withMissionControl("createNewSpace", screenID, function(spacesGroup)
        local addButton = findChild(spacesGroup, "mc.spaces.add")
        if not addButton then
            return nil, "add space button not found"
        end
        local ok, err = addButton:performAction("AXPress")
        if not ok then
            return nil, err or "AXPress failed"
        end
        return true
    end)
end

-- Removes the current space even if it has windows. macOS is expected to move
-- them to another desktop, but a test on macOS 27 once left a window with no
-- space at all, so clear important windows first.
local function closeSpace()
    local currentScreen = targetScreen()
    local currentSpace = spaces.activeSpaceOnScreen(currentScreen)
    local screenSpaces = spaces.spacesForScreen(currentScreen) or {}

    if #screenSpaces < 2 then
        hs.alert.show("Cannot remove the only space on this screen")
        return
    end

    local index = hs.fnutils.indexOf(screenSpaces, currentSpace)
    if not index then
        reportError("closeSpace", "current space not found on target screen")
        return
    end

    withMissionControl("closeSpace", currentScreen:id(), function(spacesGroup)
        local buttons, err = desktopButtons(spacesGroup, #screenSpaces)
        if not buttons then
            return nil, err
        end
        local ok, actionErr = buttons[index]:performAction("AXRemoveDesktop")
        if not ok then
            return nil, actionErr or "AXRemoveDesktop failed"
        end
        return true
    end)
end

-- Switch to the space at `index` on the screen under the mouse. `index` may be
-- a function receiving (currentIndex, count) for relative moves.
local function gotoSpaceIndex(index)
    local currentScreen = targetScreen()
    local screenSpaces = spaces.spacesForScreen(currentScreen) or {}
    local currentIndex = hs.fnutils.indexOf(screenSpaces, spaces.activeSpaceOnScreen(currentScreen))

    if type(index) == "function" then
        if not currentIndex then
            reportError("gotoSpace", "current space not found on target screen")
            return
        end
        index = index(currentIndex, #screenSpaces)
    end

    if index < 1 or index > #screenSpaces then
        hs.alert.show(string.format("No space %d on %s", index, shortScreenName(currentScreen)))
        return
    end
    if index == currentIndex then
        return
    end

    withMissionControl("gotoSpace", currentScreen:id(), function(spacesGroup)
        local buttons, err = desktopButtons(spacesGroup, #screenSpaces)
        if not buttons then
            return nil, err
        end
        local ok, actionErr = buttons[index]:performAction("AXPress")
        if not ok then
            return nil, actionErr or "AXPress failed"
        end
        return true
    end, { selfClosing = true })
end

-- Mouse ---------------------------------------------------------------------

local function flashCursor(point)
    local size = 80
    local ring = hs.canvas.new({ x = point.x - size / 2, y = point.y - size / 2, w = size, h = size })
    ring:appendElements({
        type = "circle",
        action = "stroke",
        strokeColor = { red = 1, green = 0.3, blue = 0.2, alpha = 0.9 },
        strokeWidth = 4,
    })
    ring:level(hs.canvas.windowLevels.overlay):show()
    hs.timer.doAfter(0.4, function()
        ring:delete(0.2)
    end)
end

local function moveMouseToNextScreen()
    local current = targetScreen()
    local nextScreen = current:next()
    if not nextScreen or nextScreen == current then
        hs.alert.show("Only one screen")
        return
    end
    local center = nextScreen:frame().center
    hs.mouse.absolutePosition(center)
    flashCursor(center)
end

-- Hotkeys -------------------------------------------------------------------

hs.hotkey.bind({"cmd", "ctrl"}, "N", createNewSpace)
hs.hotkey.bind({"cmd", "ctrl"}, "D", closeSpace)
hs.hotkey.bind({"cmd", "ctrl"}, "M", moveMouseToNextScreen)

for i = 1, 9 do
    hs.hotkey.bind({"cmd", "ctrl"}, tostring(i), function()
        gotoSpaceIndex(i)
    end)
end

hs.hotkey.bind({"cmd", "ctrl"}, "left", function()
    gotoSpaceIndex(function(current) return current - 1 end)
end)
hs.hotkey.bind({"cmd", "ctrl"}, "right", function()
    gotoSpaceIndex(function(current) return current + 1 end)
end)
