-- in race quick chat. a button opens preset phrases; messages show as a bubble over the sender and in a
-- short log under the home button. lan races send them to the other players, chatty bots answer back.

local storyboard = require("modules.storyboard")
local gui = require("modules.gui")

local raceChat = {}

raceChat.PHRASES = { "Good luck!", "Haha!", "Nice one!", "Oops!", "Catch me!", "GG", "Revenge!", "#YOLO" }
local GOOD_LUCK, HAHA, NICE, OOPS, CATCH_ME, GG, REVENGE = 1, 2, 3, 4, 5, 6, 7

local SEND_COOLDOWN = 1500
local BOT_COOLDOWN = 6000
local BUBBLE_TIME = 2500
local LOG_TIME = 5000
local LOG_LINES = 3
local PANEL_TIMEOUT = 6000
local BUBBLE_WIDTH, BUBBLE_HEIGHT = 74, 34
local BUBBLE_RISE = 62
-- the top left column (home, chat button, log) and the kill feed at the top right.
local HUD_BOTTOM = 92
local KILL_FEED_WIDTH, KILL_FEED_BOTTOM = 230, 60
local WHITE = { 1, 1, 1 }
local BROWN = { 0.24313725490196078, 0.14901960784313725, 0.11764705882352941 }

function raceChat.isEnabled()
  return storyboard.database.getChat() ~= 0
end

-- params: view, worldGroup (moves with the map), players, me, homeButton, font, playSound,
-- send(phraseIndex) for lan, bots = { [playerIndex] = true } for chatty bots in quick play.
function raceChat.new(params)
  local chat = {}
  local view, worldGroup, players, me = params.view, params.worldGroup, params.players, params.me
  local font = params.font
  local bots = params.bots or {}
  local bubbles = {}
  local logLines = {}
  local lastSent = -SEND_COOLDOWN
  local botLastSpoke = {}
  local panel, panelButtons, panelTimer
  local timers = {}
  local closed = false
  local screenRight = display.screenOriginX + display.actualContentWidth
  -- right edge of the home and chat buttons, with a little room.
  local hudLeftRight = params.homeButton.x + params.homeButton.width * 0.5 + 22 + 16 + 8

  local function later(delay, fn)
    local handle = timer.performWithDelay(delay, function()
      if not closed then
        fn()
      end
    end, 1)
    timers[#timers + 1] = handle
  end

  local logGroup = display.newGroup()
  view:insert(logGroup)
  logGroup.x = params.homeButton.x - params.homeButton.width * 0.5
  logGroup.y = params.homeButton.y + params.homeButton.height * 0.5 + 6

  local function layoutLog()
    for i, line in ipairs(logLines) do
      line.y = (i - 1) * 13
    end
  end

  local function addLogLine(name, text)
    local line = display.newText({ text = name .. ": " .. text, x = 0, y = 0, font = font, fontSize = 24 })
    line.anchorX, line.anchorY = 0, 0
    line.xScale, line.yScale = 0.5, 0.5
    line:setFillColor(WHITE[1], WHITE[2], WHITE[3])
    logGroup:insert(line)
    table.insert(logLines, line)
    if #logLines > LOG_LINES then
      display.remove(table.remove(logLines, 1))
    end
    layoutLog()
    transition.to(line, { time = 400, delay = LOG_TIME, alpha = 0, onComplete = function()
      for i, other in ipairs(logLines) do
        if other == line then
          table.remove(logLines, i)
          break
        end
      end
      display.remove(line)
      layoutLog()
    end })
  end

  local function removeBubble(index)
    local bubble = bubbles[index]
    if bubble then
      bubbles[index] = nil
      transition.cancel(bubble.group)
      display.remove(bubble.group)
    end
  end

  local function showBubble(index, text)
    local racer = players[index]
    if not racer or not racer.x then
      return
    end
    removeBubble(index)
    local group = display.newGroup()
    local background = display.newImageRect(group, "images/gui/background/chatCell.png", BUBBLE_WIDTH, BUBBLE_HEIGHT)
    background.anchorY = 1
    local label = display.newText({ parent = group, text = text, x = 0, y = -BUBBLE_HEIGHT * 0.5, font = font, fontSize = 26 })
    label.xScale, label.yScale = 0.5, 0.5
    label:setFillColor(BROWN[1], BROWN[2], BROWN[3])
    local maxWidth = BUBBLE_WIDTH - 12
    if label.contentWidth > maxWidth then
      local shrink = maxWidth / label.contentWidth
      label.xScale, label.yScale = 0.5 * shrink, 0.5 * shrink
    end
    worldGroup:insert(group)
    bubbles[index] = { group = group, racer = racer }
    group.x, group.y = racer.x, racer.y - BUBBLE_RISE
    chat.update()
    transition.to(group, { time = 300, delay = BUBBLE_TIME, alpha = 0, onComplete = function()
      if bubbles[index] and bubbles[index].group == group then
        removeBubble(index)
      end
    end })
  end

  -- a message from players[index]. own messages make no sound.
  function chat.receive(index, phraseIndex)
    local text = raceChat.PHRASES[tonumber(phraseIndex) or 0]
    local racer = players[index]
    if closed or not text or not racer or not raceChat.isEnabled() then
      return
    end
    showBubble(index, storyboard.localized.get(text))
    addLogLine(racer.getUsername(), storyboard.localized.get(text))
    if racer ~= me then
      params.playSound("message_received")
    end
  end

  local function botSay(index, phraseIndex, delay)
    if not bots[index] or not raceChat.isEnabled() then
      return
    end
    local now = system.getTimer()
    if botLastSpoke[index] and now - botLastSpoke[index] < BOT_COOLDOWN then
      return
    end
    botLastSpoke[index] = now
    later(delay or math.random(500, 1500), function() chat.receive(index, phraseIndex) end)
  end

  local function pick(...)
    local options = { ... }
    return options[math.random(#options)]
  end

  local function chatBotsExcept(skip)
    local list = {}
    for index in pairs(bots) do
      if index ~= skip then
        list[#list + 1] = index
      end
    end
    return list
  end

  -- bots answer some of the player's messages.
  local REPLIES = {
    [GOOD_LUCK] = { GOOD_LUCK, CATCH_ME }, [HAHA] = { REVENGE, OOPS }, [NICE] = { HAHA, GG },
    [CATCH_ME] = { HAHA, CATCH_ME }, [GG] = { GG, NICE }, [REVENGE] = { HAHA, CATCH_ME },
  }

  local function answer(phraseIndex)
    local replies = REPLIES[phraseIndex]
    local candidates = chatBotsExcept(nil)
    if replies and #candidates > 0 and math.random() < 0.6 then
      local index = candidates[math.random(#candidates)]
      botSay(index, replies[math.random(#replies)], math.random(800, 2000))
    end
  end

  local closePanel

  local function send(phraseIndex)
    local now = system.getTimer()
    if closed or now - lastSent < SEND_COOLDOWN then
      return
    end
    lastSent = now
    closePanel()
    chat.receive(me.id, phraseIndex)
    if params.send then
      params.send(phraseIndex)
    end
    answer(phraseIndex)
  end
  chat.send = send

  function closePanel()
    timer.cancel(panelTimer)
    panelTimer = nil
    if panel then
      for _, button in ipairs(panelButtons) do
        button.removeListener()
      end
      display.remove(panel)
      panel, panelButtons = nil, nil
    end
  end

  local function openPanel()
    if panel or closed then
      return
    end
    panel = display.newGroup()
    view:insert(panel)
    panelButtons = {}
    local COLUMNS, WIDTH, HEIGHT, GAP = 4, 70, 30, 4
    local left = display.contentCenterX - (COLUMNS * WIDTH + (COLUMNS - 1) * GAP) * 0.5 + WIDTH * 0.5
    for i, phrase in ipairs(raceChat.PHRASES) do
      local column = (i - 1) % COLUMNS
      local row = math.floor((i - 1) / COLUMNS)
      local label = storyboard.localized.get(phrase)
      if params.showKeys then
        label = i .. "  " .. label
      end
      local button = gui.newButton({
        image = "images/gui/button/blank.png", text = { string = label, size = 11 },
        width = WIDTH, height = HEIGHT, x = left + column * (WIDTH + GAP), y = 58 + row * (HEIGHT + GAP),
        displayGroup = panel, onRelease = function() send(i) return true end,
      })
      button.addListener()
      panelButtons[#panelButtons + 1] = button
    end
    panelTimer = timer.performWithDelay(PANEL_TIMEOUT, closePanel, 1)
  end

  function chat.togglePanel()
    if panel then
      closePanel()
    else
      openPanel()
    end
  end

  function chat.isPanelOpen()
    return panel ~= nil
  end

  local button
  if raceChat.isEnabled() then
    button = display.newImageRect("images/gui/button/chatOn.png", 32, 32)
    button.x = params.homeButton.x + params.homeButton.width * 0.5 + 22
    button.y = params.homeButton.y
    view:insert(button)
    function button:touch(event)
      if event.phase == "began" then
        chat.togglePanel()
      end
      return true
    end
  end

  function chat.enableInput()
    if button then
      button:addEventListener("touch", button)
    end
  end

  -- pc: enter opens the phrases, 1-8 picks one while they are open. returns true when the key was used.
  function chat.onKey(event)
    if not button or event.phase ~= "down" then
      return false
    end
    if event.keyName == "enter" or event.keyName == "numPadEnter" then
      chat.togglePanel()
      return true
    end
    if panel then
      local number = tonumber(event.keyName)
      if number and raceChat.PHRASES[number] then
        send(number)
        return true
      end
    end
    return false
  end

  -- game events that bots react to.
  function chat.raceStarted()
    for index in pairs(bots) do
      if math.random() < 0.25 then
        botSay(index, pick(GOOD_LUCK, CATCH_ME), math.random(600, 3000))
      end
    end
  end

  function chat.onKill(killerIndex, victimIndex)
    if killerIndex == victimIndex then
      if bots[victimIndex] and math.random() < 0.4 then
        botSay(victimIndex, OOPS)
      end
    elseif victimIndex == me.id and bots[killerIndex] and math.random() < 0.5 then
      botSay(killerIndex, pick(HAHA, CATCH_ME))
    elseif killerIndex == me.id and bots[victimIndex] and math.random() < 0.35 then
      botSay(victimIndex, pick(REVENGE, OOPS))
    end
  end

  local finishSeen = {}
  function chat.onFinish(index, place)
    if finishSeen[index] then
      return
    end
    finishSeen[index] = true
    if index == me.id then
      if place == 1 then
        local others = chatBotsExcept(nil)
        if #others > 0 and math.random() < 0.5 then
          botSay(others[math.random(#others)], pick(GG, NICE), math.random(800, 2000))
        end
      end
    elseif bots[index] and place == 1 and math.random() < 0.5 then
      botSay(index, pick(GG, HAHA))
    end
  end

  -- keeps bubbles over their racers. call every frame.
  function chat.update()
    for _, bubble in pairs(bubbles) do
      local racer = bubble.racer
      if racer.x then
        bubble.group.x, bubble.group.y = racer.x, racer.y - BUBBLE_RISE
        -- the top of the screen holds home, chat, the log and the kill feed. a bubble there would cover
        -- them, so it waits until the racer comes down. the log still shows the message.
        local b = bubble.group.contentBounds
        local overHud = (b.xMin < hudLeftRight and b.yMin < HUD_BOTTOM)
          or (b.xMax > screenRight - KILL_FEED_WIDTH and b.yMin < KILL_FEED_BOTTOM)
        bubble.group.isVisible = racer.isVisible ~= false and (racer.alpha or 1) > 0 and not overHud
      end
    end
  end

  function chat.bringToFront()
    view:insert(logGroup)
    if button then
      view:insert(button)
    end
    if panel then
      view:insert(panel)
    end
  end

  function chat.clean()
    closed = true
    closePanel()
    for _, handle in ipairs(timers) do
      timer.cancel(handle)
    end
    for index in pairs(bubbles) do
      removeBubble(index)
    end
    for _, line in ipairs(logLines) do
      transition.cancel(line)
    end
    logLines = {}
    display.remove(logGroup)
    if button then
      button:removeEventListener("touch", button)
      display.remove(button)
      button = nil
    end
  end

  return chat
end

return raceChat
