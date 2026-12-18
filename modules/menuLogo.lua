-- the fun run logo with "Replayed" under it, for the loading screen and the main menu.

local menuLogo = {}

menuLogo.WIDTH, menuLogo.HEIGHT = 302, 77.5

local OUTLINE = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }

-- blurs a background image. the loading screen uses a strong blur, the main menu a lighter one.
function menuLogo.blur(image, amount)
  image.fill.effect = "filter.blurGaussian"
  image.fill.effect.horizontal.blurSize = amount * 2
  image.fill.effect.horizontal.sigma = amount
  image.fill.effect.vertical.blurSize = amount * 2
  image.fill.effect.vertical.sigma = amount
end

-- returns a group whose origin is the centre of the logo image, and the height of logo and subtitle together.
function menuLogo.new(parent, scale, font)
  local group = display.newGroup()
  parent:insert(group)
  local logo = display.newImageRect(group, "images/gui/menu_logo.png", menuLogo.WIDTH * scale, menuLogo.HEIGHT * scale)
  local size = 50 * scale
  local subtitleY = logo.height * 0.5 + size * 0.45
  -- the font has no stroke, so the dark outline is drawn as copies behind the text.
  local outline = 1.6 * scale
  for _, offset in ipairs(OUTLINE) do
    local edge = display.newText(group, "Replayed", offset[1] * outline, subtitleY + offset[2] * outline, font, size * 2)
    edge.xScale, edge.yScale = 0.5, 0.5
    edge:setFillColor(0.17, 0.1, 0.07)
  end
  local subtitle = display.newText(group, "Replayed", 0, subtitleY, font, size * 2)
  subtitle.xScale, subtitle.yScale = 0.5, 0.5
  subtitle:setFillColor({ type = "gradient", color1 = { 1, 1, 1 }, color2 = { 0.78, 0.66, 0.58 }, direction = "down" })
  return group, logo.height * 0.5 + subtitleY + size * 0.4
end

return menuLogo
