-- custom play layout shared by the lan screens: a sky with fence posts on the left, a paper panel on the right
-- and signs that sit on the posts along the bottom.

local storyboard = require("modules.storyboard")
local createSprite = require("modules.createSprite")

local ui = {}

ui.PANEL_WIDTH = 180
ui.HEADER_HEIGHT = 42
ui.SIGN_Y = 288
ui.SIGN_WIDTH, ui.SIGN_HEIGHT = 80, 50
ui.PAPER = { 0.9529411764705882, 0.8980392156862745, 0.803921568627451 }
ui.LINE = { 0.43137254901960786, 0.2627450980392157, 0.17647058823529413 }
ui.DARK = { 0.24313725490196078, 0.14901960784313725, 0.11764705882352941 }
ui.WHITE = { 1, 1, 1 }

function ui.leftWidth()
  return display.contentWidth - ui.PANEL_WIDTH
end

function ui.panelLeft()
  return display.contentWidth - ui.PANEL_WIDTH
end

function ui.panelCenter()
  return display.contentWidth - ui.PANEL_WIDTH * 0.5
end

-- the background art has its two posts at these shares of the sky's width. a third, middle post is added
-- with addMiddlePost when a screen needs three signs.
local POSTS = { 0.177, 0.5, 0.809 }

function ui.signX(index)
  return ui.leftWidth() * POSTS[index]
end

function ui.newBackground(view, headerText)
  local font = storyboard.gameDataTable.font
  local sky = display.newImageRect("images/gui/background/customPlay.png", ui.leftWidth(), 320)
  sky.anchorX, sky.anchorY = 0, 0
  sky.x, sky.y = 0, (display.contentHeight - 320) * 0.5
  view:insert(sky)

  local panel = display.newImageRect("images/gui/customplay/customplayfriends.png", ui.PANEL_WIDTH, 320)
  panel.anchorX, panel.anchorY = 0, 0
  panel.x, panel.y = ui.panelLeft(), 0
  view:insert(panel)
  local paper = display.newRect(ui.panelLeft() + 2, ui.HEADER_HEIGHT, ui.PANEL_WIDTH - 2, 320 - ui.HEADER_HEIGHT)
  paper.anchorX, paper.anchorY = 0, 0
  paper:setFillColor(ui.PAPER[1], ui.PAPER[2], ui.PAPER[3])
  view:insert(paper)

  local header = ui.newText(view, headerText, ui.panelCenter(), 19, 22, ui.WHITE)
  return { sky = sky, panel = panel, paper = paper, header = header }
end

function ui.addMiddlePost(view)
  local post = display.newImageRect("images/gui/background/customPlayCover.png", 17, 40)
  post.anchorY = 1
  post.x, post.y = ui.signX(2), 320
  view:insert(post)
  return post
end

-- text drawn at double size and halved, like the rest of the game, so it stays sharp.
function ui.newText(parent, text, x, y, size, color, width, align)
  local label = display.newText({
    text = text or "", x = x, y = y, width = width and width * 2 or nil, font = storyboard.gameDataTable.font,
    fontSize = size * 2, align = align or "center",
  })
  label.xScale, label.yScale = 0.5, 0.5
  color = color or ui.DARK
  label:setFillColor(color[1], color[2], color[3])
  parent:insert(label)
  return label
end

function ui.newRowLine(parent, y)
  local line = display.newRect(ui.panelLeft() + 2, y, ui.PANEL_WIDTH - 2, 2)
  line.anchorX, line.anchorY = 0, 0.5
  line:setFillColor(ui.LINE[1], ui.LINE[2], ui.LINE[3])
  parent:insert(line)
  return line
end

-- a standing avatar (body, hat, boots) for the lobby slots. returns the parts so they can be removed.
function ui.newAvatar(group, avatar, slot, scale)
  local parts = {}
  parts.body = createSprite.changeSpriteAvatar(avatar[1], group, slot)
  parts.hat = createSprite.changeSpriteHat(avatar[2], group, slot)
  parts.boots = createSprite.changeSpriteBoots(avatar[4], group, slot)
  parts.boots:setFrame(4)
  for _, part in pairs(parts) do
    part.xScale, part.yScale = scale, scale
  end
  parts.hat.y = -24 * scale
  return parts
end

function ui.removeAvatar(parts)
  for _, part in pairs(parts or {}) do
    display.remove(part)
  end
end

return ui
