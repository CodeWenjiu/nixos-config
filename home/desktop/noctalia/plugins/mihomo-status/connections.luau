local api = require("./api.luau")
local connections = {}
local active
local limit = 80

local function targetOf(m)
  local host = m.host and m.host ~= "" and m.host or m.destinationIP
  return (host and host ~= "" and host or "未知目标")
    .. (m.destinationPort and ":" .. tostring(m.destinationPort) or "")
end

local function describe(c)
  local m = c.metadata or {}
  local process = m.process and m.process ~= "" and m.process or m.network or ""
  local rule = c.rule or ""
  if c.rulePayload and c.rulePayload ~= "" then rule = rule .. " · " .. c.rulePayload end
  local route = table.concat(c.chains or {}, " ← ")
  local detail = process .. (route ~= "" and "  ·  " .. route or "")
  return { id = c.id, target = targetOf(m), detail = detail, rule = rule }
end

local function contains(text, needle)
  return text and text:lower():find(needle, 1, true)
end

local function matches(c, needle)
  local m = c.metadata or {}
  if contains(m.host, needle) or contains(m.destinationIP, needle) or contains(m.process, needle)
    or contains(m.network, needle) or contains(c.rule, needle) or contains(c.rulePayload, needle)
    or (m.destinationPort and contains(tostring(m.destinationPort), needle))
    or (needle:find(":", 1, true) and contains(targetOf(m), needle)) then return true end
  for _, name in ipairs(c.chains or {}) do
    if contains(name, needle) then return true end
  end
  return false
end

local function newer(a, b)
  local left, right = a.start or "", b.start or ""
  if left == right then return a.id < b.id end
  return left > right
end

-- A snapshot arrives in arbitrary order. Only rank the newest matching
-- connections, with a cheap rejection once the visible list is full.
local function keepNewest(top, c)
  if #top == limit and not newer(c, top[limit]) then return end
  local lo, hi = 1, #top + 1
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if newer(c, top[mid]) then hi = mid else lo = mid + 1 end
  end
  if #top == limit then top[limit] = nil end
  table.insert(top, lo, c)
end

local function filter(s)
  local top, count = {}, 0
  local needle = s.query:lower()
  for _, c in ipairs(s.entries or {}) do
    if type(c.id) == "string" and c.id ~= "" and (needle == "" or matches(c, needle)) then
      count = count + 1
      keepNewest(top, c)
    end
  end
  local rows, selected = {}, nil
  for i, c in ipairs(top) do
    rows[i] = describe(c)
    if s.selected == c.id then selected = c.id end
  end
  s.rows, s.count, s.selected = rows, count, selected
end

local function refresh(s)
  if s.reading or s.closing then return end
  local request = {}
  s.ticks, s.reading = 0, request
  api.connections(function(entries)
    if active ~= s or s.reading ~= request then return end
    s.reading, s.failed = nil, not entries
    s.entries = entries
    filter(s)
    s.redraw()
  end)
end

local function disconnect(s, id)
  if active ~= s or s.closing or s.selected ~= id then return end
  s.reading = nil -- Ignore any poll that began before this disconnect.
  s.selected, s.closing, s.problem = nil, id, nil
  s.redraw()
  api.disconnect(id, function(ok)
    if active ~= s then return end
    s.closing = nil
    if not ok then s.problem = "断开失败，请重试" end
    refresh(s)
    s.redraw()
  end)
end

function connections.open(redraw)
  active = { redraw = redraw, query = "", filterId = 0, count = 0 }
  refresh(active)
end

function connections.update()
  if not active then return end
  active.ticks = active.ticks + 1
  if active.ticks >= 3 then refresh(active) end
end

function connections.close()
  if active then active.entries, active.rows = nil, nil end
  active = nil
end

local function row(s, item)
  local id = item.id
  local selected = id == s.selected
  local width = selected and 218 or 286
  local children = {
    ui.column({ gap = 2, flexGrow = 1, width = 0,
      tooltip = item.target .. "\n" .. item.detail .. "\n匹配规则  " .. item.rule }, {
      ui.label({ text = item.target, maxLines = 1, maxWidth = width, fontSize = 14 }),
      ui.label({ text = item.detail, maxLines = 1, maxWidth = width, fontSize = 12, color = "on_surface_variant" }),
    }),
  }
  if selected then
    table.insert(children, ui.button({
      text = "确认", variant = "destructive", controlSize = "sm",
      onClick = function() disconnect(s, id) end,
    }))
  end
  -- Keep Cancel under the pointer so double-clicking never confirms.
  table.insert(children, ui.button({
    text = selected and "取消" or (s.closing == id and "断开中" or "断开"),
    controlSize = "sm", variant = "ghost", enabled = not s.closing,
    onClick = function()
      s.selected, s.problem = not selected and id or nil, nil
      s.redraw()
    end,
  }))
  return ui.row({ key = "conn:" .. id, gap = 4, align = "center", paddingH = 10, paddingV = 6,
    radius = 10, fill = selected and "primary/0.12" or "surface_container" }, children)
end

function connections.view()
  local s = active
  local rows, count = {}, s.count
  for i, item in ipairs(s.rows or {}) do rows[i] = row(s, item) end
  local hint = s.problem or (s.failed and "无法读取连接，稍后自动重试")
    or (not s.entries and "正在读取连接…") or (count == 0 and (s.query == "" and "暂无连接" or "没有匹配的连接"))
    or (count > limit and "仅显示最近 " .. limit .. " 条，请缩小搜索范围") or "悬停查看匹配规则和完整策略链"
  return ui.column({ key = "connections", flexGrow = 1, gap = 8 }, {
    ui.row({ gap = 8, align = "center" }, {
      ui.input({
        key = "connection-search", value = s.query, placeholder = "搜索主机、进程、策略或规则",
        flexGrow = 1, width = 0, controlSize = "sm",
        onChange = function(value)
          s.query, s.selected, s.problem = value, nil, nil
          s.filterId = s.filterId + 1
          filter(s)
          s.redraw()
        end,
      }),
      ui.label({ text = count .. " 条", fontSize = 13, color = "on_surface_variant" }),
    }),
    ui.scroll({ key = "connections:" .. s.filterId, flexGrow = 1, gap = 5 }, rows),
    ui.label({ text = hint, fontSize = 12, color = (s.problem or s.failed) and "error" or "on_surface_variant" }),
  })
end

return connections
