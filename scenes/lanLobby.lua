-- custom play lobby. the racers on the left, the map on the right; the host picks the map and starts.

local storyboard = require("modules.storyboard")
local gui = require("modules.gui")
local mapInfo = require("modules.mapInfo")
local createSprite = require("modules.createSprite")
local lan = require("modules.lan")
local ui = require("modules.customPlayUI")

local scene = storyboard.newScene()

local SLOT_SHARES = { { 0.3, 72 }, { 0.7, 72 }, { 0.3, 182 }, { 0.7, 182 } }
local NAME_OFFSET = 52
local AVATAR_SCALE = 0.45
local CARD_Y = 128

local homeButton, startButton, prevButton, nextButton
local slotGroups, noUserImages, nameTexts, avatars = {}, {}, {}, {}
local mapImage, mapCard, mapText, infoText, countText
local mapIds = {}
local shownMap = -1
local started = false
local alert
local onFrame, onKey

function scene:createScene()
  local view = self.view
  local isHost = lan.getRole() == "host"
  local leftWidth = ui.leftWidth()
  started = false
  avatars = { {}, {}, {}, {} }
  slotGroups, noUserImages, nameTexts = {}, {}, {}
  shownMap, mapImage = -1, nil

  mapIds = {}
  for _, name in ipairs(mapInfo.getAllMapImageNames(storyboard.gameDataTable.serverVersion)) do
    mapIds[#mapIds + 1] = mapInfo.getMapId(name)
  end

  ui.newBackground(view, isHost and "Choose a Map" or "Map")

  for i = 1, 4 do
    local x, y = leftWidth * SLOT_SHARES[i][1], SLOT_SHARES[i][2]
    slotGroups[i] = display.newGroup()
    slotGroups[i].x, slotGroups[i].y = x, y
    view:insert(slotGroups[i])
    noUserImages[i] = display.newImageRect("images/gui/lobby/noUser.png", 84, 84)
    slotGroups[i]:insert(noUserImages[i])
    nameTexts[i] = ui.newText(view, "Waiting", x, y + NAME_OFFSET, 15, ui.WHITE)
    nameTexts[i].alpha = 0.7
  end

  countText = ui.newText(view, "", leftWidth * 0.5, 14, 13, ui.WHITE)

  mapCard = display.newImageRect("images/gui/customplay/mapMarker.png", 100, 130)
  mapCard.x, mapCard.y = ui.panelCenter(), CARD_Y
  view:insert(mapCard)
  mapText = ui.newText(view, "", ui.panelCenter(), CARD_Y + 78, 15, ui.DARK, ui.PANEL_WIDTH - 10)

  local info
  if isHost then
    info = "Friends join from Custom Play.\nYour address: " .. (lan.getLocalIP() or "unknown")
  else
    info = "Waiting for the host\nto start the race."
  end
  infoText = ui.newText(view, info, ui.panelCenter(), 252, 10, ui.DARK, ui.PANEL_WIDTH - 14)

  local function stepMap(step)
    local current = 1
    for i, id in ipairs(mapIds) do
      if id == lan.getMap() then
        current = i
      end
    end
    current = (current - 1 + step) % #mapIds + 1
    lan.setMap(mapIds[current])
  end

  if isHost then
    prevButton = gui.newButton({
      image = "images/gui/button/left.png", width = 28, height = 28, x = ui.panelLeft() + 20, y = CARD_Y,
      onRelease = function() stepMap(-1) end, displayGroup = view,
    })
    nextButton = gui.newButton({
      image = "images/gui/button/right.png", width = 28, height = 28, x = display.contentWidth - 20, y = CARD_Y,
      onRelease = function() stepMap(1) end, displayGroup = view,
    })
    function mapCard:touch(event)
      if event.phase == "ended" then
        stepMap(1)
      end
      return true
    end
    startButton = gui.newButton({
      image = "images/gui/button/blank.png",
      text = { string = storyboard.localized.get("Start"), size = 22 },
      width = ui.SIGN_WIDTH, height = ui.SIGN_HEIGHT, x = ui.signX(3), y = ui.SIGN_Y, displayGroup = view,
      onRelease = function()
        if scene.onStart then
          scene.onStart()
        end
      end,
    })
  end
  homeButton = gui.newButton({
    image = "images/gui/button/home.png",
    width = ui.SIGN_WIDTH, height = ui.SIGN_HEIGHT, x = ui.signX(1), y = ui.SIGN_Y, displayGroup = view,
    onRelease = function()
      lan.leave()
      storyboard.gotoScene("scenes.lan")
      storyboard.purgeScene("scenes.lanLobby")
    end,
  })
end

function scene:enterScene()
  local view = self.view
  local backKeyEnabled, backPressed = false, false
  local isHost = lan.getRole() == "host"
  local canStart = false

  -- a greyed sign while nobody has joined. tinted, not faded, so the post behind it does not show through.
  local function setStartEnabled(enabled)
    canStart = enabled
    if startButton then
      startButton:setFillColor(enabled and 1 or 0.6)
      startButton.getText().alpha = enabled and 1 or 0.5
    end
  end
  setStartEnabled(false)

  local function removeAvatar(slot)
    ui.removeAvatar(avatars[slot])
    avatars[slot] = {}
  end

  local function showAvatar(slot, avatar)
    removeAvatar(slot)
    noUserImages[slot].alpha = 0
    avatars[slot] = ui.newAvatar(slotGroups[slot], avatar, slot, AVATAR_SCALE)
  end

  local function showMap(id)
    if id == shownMap then
      return
    end
    shownMap = id
    display.remove(mapImage)
    mapImage = display.newImageRect("images/map/" .. mapInfo.getMapIcon(id) .. ".png", 80, 104)
    mapImage.x, mapImage.y = mapCard.x, mapCard.y
    view:insert(mapImage)
    mapText.text = mapInfo.getMapName(id)
  end

  local function leave(sceneName)
    storyboard.gotoScene(sceneName)
    storyboard.purgeScene("scenes.lanLobby")
  end

  local closedMessages = {
    full = "The game is full",
    started = "The race already started",
    hostLeft = "The host left",
    lost = "Connection lost",
    timeout = "The host did not answer",
  }

  local function onEvent(event)
    if started then
      return
    end
    if event.type == "lobby" then
      local count = #event.players
      for slot = 1, 4 do
        local player = event.players[slot]
        if player then
          if nameTexts[slot].text ~= player.n or not avatars[slot].body then
            nameTexts[slot].text = player.n
            nameTexts[slot].alpha = 1
            showAvatar(slot, player.a)
          end
        else
          nameTexts[slot].text = "Waiting"
          nameTexts[slot].alpha = 0.7
          removeAvatar(slot)
          noUserImages[slot].alpha = 1
        end
      end
      countText.text = count .. " / 4 racers"
      showMap(event.map)
      if isHost then
        setStartEnabled(count > 1)
      end
    elseif event.type == "start" then
      started = true
      local names = {}
      for i, player in ipairs(event.players) do
        names[i] = { username = player.n, avatar = player.a }
      end
      storyboard.gameDataTable.playerListNames = names
      storyboard.gameDataTable.mapSelected = event.map
      leave("scenes.gamePlay")
    elseif event.type == "closed" then
      started = true
      alert = native.showAlert("Custom Play", closedMessages[event.reason] or "Disconnected",
        { storyboard.localized.get("Ok") }, function() leave("scenes.lan") end)
    end
  end

  function scene.onStart()
    if canStart then
      lan.start()
    else
      setStartEnabled(false)
      infoText.text = "Wait for a friend to join\nbefore starting."
    end
  end

  lan.setHandler(onEvent)
  lan.requestLobby()

  function onFrame()
    if backPressed then
      backPressed = false
      backKeyEnabled = false
      lan.leave()
      leave("scenes.lan")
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
    if storyboard.getCurrentSceneName() == "scenes.lanLobby" then
      homeButton.addListener()
      if isHost then
        startButton.addListener()
        prevButton.addListener()
        nextButton.addListener()
        mapCard:addEventListener("touch", mapCard)
      end
      backKeyEnabled = true
    end
  end, 1)
  Runtime:addEventListener("key", onKey)
  Runtime:addEventListener("enterFrame", onFrame)
end

function scene:exitScene()
  lan.setHandler(nil)
  if alert then
    native.cancelAlert(alert)
    alert = nil
  end
  if not started then
    createSprite.cleanSuperfluousSprites()
  end
  homeButton.removeListener()
  if startButton then
    startButton.removeListener()
    prevButton.removeListener()
    nextButton.removeListener()
    mapCard:removeEventListener("touch", mapCard)
  end
  Runtime:removeEventListener("key", onKey)
  Runtime:removeEventListener("enterFrame", onFrame)
end

function scene:destroyScene()
  avatars = { {}, {}, {}, {} }
  homeButton, startButton, prevButton, nextButton = nil, nil, nil, nil
  mapImage, mapCard = nil, nil
end

scene:addEventListener("createScene", scene)
scene:addEventListener("enterScene", scene)
scene:addEventListener("exitScene", scene)
scene:addEventListener("destroyScene", scene)

return scene
