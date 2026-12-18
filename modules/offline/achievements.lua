-- achievements. lifetime goals that each pay coins once, as soon as they are reached.
-- goals are kept low so every one is reachable with normal play. quick play and lan races count.

local serverData = require("modules.offline.serverData")

local achievements = {}

-- kind names the counter a goal reads (see progressOf).
local LIST = {
  { id = "win1", title = "Win a game", text = "Win your first race", kind = "wins", goal = 1, coins = 100 },
  { id = "win5", title = "Winner", text = "Win 5 races", kind = "wins", goal = 5, coins = 200 },
  { id = "win15", title = "Champion", text = "Win 15 races", kind = "wins", goal = 15, coins = 400 },
  { id = "win30", title = "Legend", text = "Win 30 races", kind = "wins", goal = 30, coins = 750 },
  { id = "streak2", title = "Double Trouble", text = "Win 2 races in a row", kind = "streak", goal = 2, coins = 150 },
  { id = "streak3", title = "Hot streak", text = "Win 3 races in a row", kind = "streak", goal = 3, coins = 300 },
  { id = "streak5", title = "Unstoppable", text = "Win 5 races in a row", kind = "streak", goal = 5, coins = 600 },
  { id = "full", title = "Number One", text = "Win a race against 3 other racers", kind = "fullWins", goal = 1, coins = 200 },
  { id = "clean", title = "Untouchable", text = "Win a race without dying", kind = "cleanWins", goal = 1, coins = 200 },
  { id = "games10", title = "Regular", text = "Play 10 races", kind = "games", goal = 10, coins = 100 },
  { id = "games25", title = "Road Runner", text = "Play 25 races", kind = "games", goal = 25, coins = 200 },
  { id = "games75", title = "Veteran", text = "Play 75 races", kind = "games", goal = 75, coins = 500 },
  { id = "kills10", title = "Hunter", text = "Kill 10 racers", kind = "kills", goal = 10, coins = 100 },
  { id = "kills50", title = "Predator", text = "Kill 50 racers", kind = "kills", goal = 50, coins = 300 },
  { id = "kills150", title = "Exterminator", text = "Kill 150 racers", kind = "kills", goal = 150, coins = 600 },
  { id = "deaths25", title = "#YOLO", text = "Die 25 times", kind = "deaths", goal = 25, coins = 100 },
  { id = "deaths75", title = "Daredevil", text = "Die 75 times", kind = "deaths", goal = 75, coins = 200 },
  { id = "deaths200", title = "Crash Test Dummy", text = "Die 200 times", kind = "deaths", goal = 200, coins = 400 },
  { id = "rating25", title = "Rising Star", text = "Reach 25 rating", kind = "rating", goal = 25, coins = 150 },
  { id = "rating100", title = "Contender", text = "Reach 100 rating", kind = "rating", goal = 100, coins = 300 },
  { id = "rating250", title = "Top Racer", text = "Reach 250 rating", kind = "rating", goal = 250, coins = 750 },
  { id = "daily", title = "Daily win", text = "Complete a daily challenge", kind = "daily", goal = 1, coins = 100 },
  { id = "spender", title = "Big Spender", text = "Buy something in the market", kind = "purchases", goal = 1, coins = 100 },
  { id = "lan", title = "Party Time", text = "Finish a LAN race", kind = "lanRaces", goal = 1, coins = 150 },
}
achievements.LIST = LIST

local FULL_LOBBY = 4

-- per profile state: done[id] = true, plus the counters the profile does not already keep.
local function state()
  local profile = serverData.getProfile()
  local s = profile.achievements
  if type(s) ~= "table" then
    s = {}
    profile.achievements = s
  end
  s.done = s.done or {}
  s.streak = s.streak or 0
  s.bestStreak = s.bestStreak or 0
  s.bestRating = math.max(s.bestRating or 0, profile.rating or 0)
  s.fullWins = s.fullWins or 0
  s.cleanWins = s.cleanWins or 0
  s.daily = s.daily or 0
  s.purchases = s.purchases or 0
  s.lan = s.lan or { games = 0, wins = 0, kills = 0, deaths = 0 }
  return s, profile
end

local function progressOf(kind, s, profile)
  if kind == "wins" then
    return (profile.wins or 0) + s.lan.wins
  elseif kind == "games" then
    return (profile.games or 0) + s.lan.games
  elseif kind == "kills" then
    return (profile.kills or 0) + s.lan.kills
  elseif kind == "deaths" then
    return (profile.deaths or 0) + s.lan.deaths
  elseif kind == "streak" then
    return s.bestStreak
  elseif kind == "rating" then
    return s.bestRating
  elseif kind == "lanRaces" then
    return s.lan.games
  end
  return s[kind] or 0
end

-- marks every newly reached goal as done and pays it. returns the ones completed now.
function achievements.evaluate()
  if not serverData.getProfile() then
    return {}
  end
  local s, profile = state()
  local completed = {}
  for _, a in ipairs(LIST) do
    if not s.done[a.id] and progressOf(a.kind, s, profile) >= a.goal then
      s.done[a.id] = true
      profile.coins = profile.coins + a.coins
      completed[#completed + 1] = a
    end
  end
  serverData.save()
  return completed
end

local function recordCommon(s, result)
  local won = result.position == 1
  if won then
    s.streak = s.streak + 1
    s.bestStreak = math.max(s.bestStreak, s.streak)
    if result.racers and #result.racers >= FULL_LOBBY then
      s.fullWins = s.fullWins + 1
    end
    if (result.deaths or 0) == 0 then
      s.cleanWins = s.cleanWins + 1
    end
  else
    s.streak = 0
  end
end

-- a quick play race. the profile's own totals (wins, games, kills, deaths, rating) are already updated.
function achievements.recordRace(result, dailyCompleted)
  local s, profile = state()
  if result.quit then
    s.streak = 0
  else
    recordCommon(s, result)
  end
  s.bestRating = math.max(s.bestRating, profile.rating or 0)
  s.daily = s.daily + (dailyCompleted or 0)
  return achievements.evaluate()
end

-- a lan race. these are not part of the profile's ranking stats, so they are counted here.
function achievements.recordLanRace(result)
  local s = state()
  s.lan.games = s.lan.games + 1
  if result.position == 1 then
    s.lan.wins = s.lan.wins + 1
  end
  s.lan.kills = s.lan.kills + (result.kills or 0)
  s.lan.deaths = s.lan.deaths + (result.deaths or 0)
  recordCommon(s, result)
  return achievements.evaluate()
end

function achievements.recordPurchase()
  local s = state()
  s.purchases = s.purchases + 1
  return achievements.evaluate()
end

-- rows in the same shape as daily challenges: h title, b text, c coins, p progress, g goal.
-- unfinished ones come first, closest to done on top; finished ones go to the bottom.
function achievements.getList()
  local s, profile = state()
  local open, finished = {}, {}
  local doneCount = 0
  for index, a in ipairs(LIST) do
    local done = s.done[a.id] == true
    local progress = done and a.goal or math.min(a.goal, progressOf(a.kind, s, profile))
    local row = { i = 2, h = a.title, b = a.text, c = a.coins, p = progress, g = a.goal, order = index }
    if done then
      doneCount = doneCount + 1
      finished[#finished + 1] = row
    else
      open[#open + 1] = row
    end
  end
  table.sort(open, function(x, y)
    local fx, fy = x.p / x.g, y.p / y.g
    if fx ~= fy then
      return fx > fy
    end
    return x.order < y.order
  end)
  local list = {}
  for _, row in ipairs(open) do
    list[#list + 1] = row
  end
  for _, row in ipairs(finished) do
    list[#list + 1] = row
  end
  for _, row in ipairs(list) do
    row.order = nil
  end
  return list, doneCount, #LIST
end

return achievements
