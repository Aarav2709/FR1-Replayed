-- custom play. host a race for friends on the same network, or join one from the list.

local storyboard = require("modules.storyboard")
local gui = require("modules.gui")
local lan = require("modules.lan")
local ui = require("modules.customPlayUI")

local scene = storyboard.newScene()

local MAX_ROWS = 4
local ROW_HEIGHT = 46
local JOIN_Y = 292
local JOIN_WIDTH = 44

local homeButton, hostButton, joinButton
local rowGroup
local rowButtons = {}
local ipField, statusText, searchingText
local avatarParts
local refreshTimer, dotsTimer
local onFrame, onKey

local function clearRows()
  for _, button in ipairs(rowButtons) do
    button:removeEventListener("touch", button)
  end
  rowButtons = {}
  if rowGroup then
    for i = rowGroup.numChildren, 1, -1 do
      display.remove(rowGroup[i])
    end
  end
end

local function leave(sceneName)
  storyboard.gotoScene(sceneName)
  storyboard.purgeScene("scenes.lan")
end

function scene:createScene()
  local view = self.view
  local leftWidth = ui.leftWidth()
  local centerX = leftWidth * 0.5

  ui.newBackground(view, "Join a Game")
  rowGroup = display.newGroup()
  view:insert(rowGroup)

  ui.newText(view, "Custom Play", centerX, 26, 26, ui.WHITE)

  local avatarGroup = display.newGroup()
  avatarGroup.x, avatarGroup.y = centerX, 118
  view:insert(avatarGroup)
  avatarParts = ui.newAvatar(avatarGroup, storyboard.database.getAvatarData(), 1, 0.5)
  ui.newText(view, storyboard.playerInfo.username, centerX, 176, 18, ui.WHITE)

  ui.newText(view, "Host a race for friends on your network,\nor join one from the list.", centerX, 214, 11,
    ui.WHITE, leftWidth - 30)
  local address = lan.getLocalIP()
  if address then
    ui.newText(view, "Your address: " .. address, centerX, 244, 10, ui.WHITE)
  end

  searchingText = ui.newText(view, "Searching", ui.panelCenter(), 80, 14, ui.DARK)
  statusText = ui.newText(view, "", ui.panelCenter(), 256, 10, { 0.7, 0.1, 0.1 }, ui.PANEL_WIDTH - 16)

  ui.newRowLine(view, 268)
  ui.newText(view, "Address", ui.panelLeft() + 26, JOIN_Y, 10, ui.DARK)

  local function enterLobby(gameType)
    storyboard.gameType = gameType
    leave("scenes.lanLobby")
  end

  local function join(ip, port)
    statusText.text = ""
    local ok = lan.join(ip, port, storyboard.playerInfo.username, storyboard.database.getAvatarData())
    if ok then
      enterLobby(4)
    else
      statusText.text = "Could not connect to " .. ip
    end
  end
  scene.join = join

  hostButton = gui.newButton({
    image = "images/gui/button/blank.png",
    text = { string = "Host", size = 22 },
    width = ui.SIGN_WIDTH, height = ui.SIGN_HEIGHT, x = ui.signX(3), y = ui.SIGN_Y, displayGroup = view,
    onRelease = function()
      local ok = lan.host(storyboard.playerInfo.username, storyboard.database.getAvatarData())
      if ok then
        enterLobby(3)
      else
        statusText.text = "Could not host a game"
      end
    end,
  })
  joinButton = gui.newButton({
    image = "images/gui/button/blank.png",
    text = { string = "Join", size = 14 },
    width = JOIN_WIDTH, height = 30, x = display.contentWidth - 10 - JOIN_WIDTH * 0.5, y = JOIN_Y, displayGroup = view,
    onRelease = function()
      local ip = string.gsub(ipField and ipField.text or "", "%s", "")
      if ip == "" then
        statusText.text = "Enter the host's address"
      else
        join(ip)
      end
    end,
  })
  homeButton = gui.newButton({
    image = "images/gui/button/home.png",
    width = ui.SIGN_WIDTH, height = ui.SIGN_HEIGHT, x = ui.signX(1), y = ui.SIGN_Y, displayGroup = view,
    onRelease = function() leave("scenes.mainMenu") end,
  })
  if not lan.isAvailable() then
    statusText.text = "LAN is not available on this device"
    searchingText.isVisible = false
  end
end

function scene:enterScene()
  local backKeyEnabled, backPressed = false, false
  local lastList
  local dots = 0

  -- the field sits between the label and the join sign with a gap on both sides.
  local fieldLeft = ui.panelLeft() + 50
  local fieldRight = display.contentWidth - 10 - JOIN_WIDTH - 6
  ipField = native.newTextField((fieldLeft + fieldRight) * 0.5, JOIN_Y, fieldRight - fieldLeft, 22)
  ipField.placeholder = "192.168.0.10"
  ipField.size = 10

  local function addRow(index, game)
    local top = ui.HEADER_HEIGHT + (index - 1) * ROW_HEIGHT
    local cell = display.newRect(ui.panelLeft() + 2, top, ui.PANEL_WIDTH - 2, ROW_HEIGHT - 2)
    cell.anchorX, cell.anchorY = 0, 0
    cell:setFillColor(ui.PAPER[1], ui.PAPER[2], ui.PAPER[3])
    rowGroup:insert(cell)
    local name = ui.newText(rowGroup, game.name, ui.panelLeft() + 14, top + 16, 15, ui.DARK)
    name.anchorX = 0
    local players = ui.newText(rowGroup, game.players .. " / 4 players", ui.panelLeft() + 14, top + 32, 10, ui.LINE)
    players.anchorX = 0
    local joinText = ui.newText(rowGroup, "Join", display.contentWidth - 24, top + ROW_HEIGHT * 0.5 - 1, 14, ui.DARK)
    ui.newRowLine(rowGroup, top + ROW_HEIGHT - 1)
    function cell:touch(event)
      if event.phase == "began" then
        cell:setFillColor(0.85, 0.78, 0.66)
        display.getCurrentStage():setFocus(cell, event.id)
      elseif event.phase == "ended" or event.phase == "cancelled" then
        display.getCurrentStage():setFocus(cell, nil)
        cell:setFillColor(ui.PAPER[1], ui.PAPER[2], ui.PAPER[3])
        local b = cell.contentBounds
        if event.phase == "ended" and event.x >= b.xMin and event.x <= b.xMax and event.y >= b.yMin and event.y <= b.yMax then
          joinText.text = "..."
          scene.join(game.ip, game.port)
        end
      end
      return true
    end
    cell:addEventListener("touch", cell)
    rowButtons[#rowButtons + 1] = cell
  end

  local function refreshGames()
    local list = lan.getFound()
    local key = ""
    for _, game in ipairs(list) do
      key = key .. game.ip .. game.port .. game.name .. game.players .. ";"
    end
    if key == lastList then
      return
    end
    lastList = key
    clearRows()
    searchingText.isVisible = #list == 0 and lan.isAvailable()
    for i = 1, math.min(#list, MAX_ROWS) do
      addRow(i, list[i])
    end
  end

  lan.startScan()
  refreshTimer = timer.performWithDelay(500, refreshGames, 0)
  dotsTimer = timer.performWithDelay(400, function()
    dots = dots % 3 + 1
    searchingText.text = "Searching" .. string.rep(".", dots)
  end, 0)

  function onFrame()
    if backPressed then
      backPressed = false
      backKeyEnabled = false
      leave("scenes.mainMenu")
    end
  end

  function onKey(event)
    if event.phase == "up" and event.keyName == "back" then
      if backKeyEnabled then
        backPressed = true
      end
      return true
    end
    return false
  end

  timer.performWithDelay(200, function()
    if storyboard.getCurrentSceneName() == "scenes.lan" then
      hostButton.addListener()
      joinButton.addListener()
      homeButton.addListener()
      backKeyEnabled = true
    end
  end, 1)
  Runtime:addEventListener("key", onKey)
  Runtime:addEventListener("enterFrame", onFrame)
end

function scene:exitScene()
  timer.cancel(refreshTimer)
  timer.cancel(dotsTimer)
  refreshTimer, dotsTimer = nil, nil
  lan.stopScan()
  clearRows()
  display.remove(ipField)
  ipField = nil
  hostButton.removeListener()
  joinButton.removeListener()
  homeButton.removeListener()
  Runtime:removeEventListener("key", onKey)
  Runtime:removeEventListener("enterFrame", onFrame)
end

function scene:destroyScene()
  ui.removeAvatar(avatarParts)
  avatarParts = nil
  homeButton, hostButton, joinButton, rowGroup = nil, nil, nil, nil
end

scene:addEventListener("createScene", scene)
scene:addEventListener("enterScene", scene)
scene:addEventListener("exitScene", scene)
scene:addEventListener("destroyScene", scene)

return scene
