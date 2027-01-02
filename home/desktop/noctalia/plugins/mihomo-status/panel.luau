local api = require("./api.luau")
local indicator = require("./indicator.luau")
local nodes = require("./nodes.luau")
local profiles = require("./profiles.luau")
local rules = require("./rules.luau")
local service = require("./service.luau")
local connections = require("./connections.luau")
local logs = require("./logs.luau")

local modes = {
  { label = indicator.labels.rule, value = "rule" },
  { label = indicator.labels.global, value = "global" },
  { label = indicator.labels.direct, value = "direct" },
}
local tabs = {
  { label = "节点", glyph = "world" },
  { label = "订阅", glyph = "stack-2", page = profiles },
  { label = "规则", glyph = "list-check", page = rules },
  { label = "连接", glyph = "arrows-exchange", page = connections },
  { label = "日志", glyph = "list-details", page = logs },
}
-- The service view opens from the title bar and leaves the five tabs visible.
tabs[0] = { page = service }
local active
local render

local function rate(value)
  if not value then return "—" end
  if value < 1024 then return string.format("%d B/s", value) end
  if value < 1048576 then return string.format("%.1f KiB/s", value / 1024) end
  return string.format("%.1f MiB/s", value / 1048576)
end

local function traffic(s)
  local peak = math.max(1024, unpack(s.down))
  peak = math.max(peak, unpack(s.up))
  local down, up = {}, {}
  for i, v in ipairs(s.down) do
    down[i], up[i] = v / peak, s.up[i] / peak
  end
  local function meter(icon, color, value)
    return ui.row({ align = "center", gap = 6 }, {
      ui.glyph({ name = icon, color = color, size = 16 }),
      ui.label({ text = rate(value), fontSize = 13, fontWeight = "bold" }),
    })
  end
  return ui.row({ radius = 14, padding = 12, align = "center", gap = 14, fill = "surface_container_high" }, {
    ui.column({ width = 126, gap = 6 }, {
      meter("arrow-down", "primary", s.live and s.down[#s.down]),
      meter("arrow-up", "tertiary", s.live and s.up[#s.up]),
    }),
    ui.graph({
      flexGrow = 1, height = 44, values = down, values2 = up,
      color = "primary", color2 = "tertiary", lineWidth = 2, fillOpacity = 0.12,
    }),
  })
end

local function startStream(s)
  if s.stream then return end
  s.stream = api.traffic(function(down, up)
    if s ~= active then return end
    table.remove(s.down, 1)
    table.remove(s.up, 1)
    table.insert(s.down, down)
    table.insert(s.up, up)
    s.live = true
    render(s)
  end, function()
    if s ~= active then return end
    s.stream, s.live = nil, false
    render(s)
  end)
end

local function applyStatus(s, cfg)
  local previous = s.cfg
  local modeChanged = (cfg and cfg.mode) ~= (previous and previous.mode)
  local changed = not s.loaded or modeChanged or (cfg and cfg.tun ~= previous.tun)
  s.reading, s.loaded, s.cfg = false, true, cfg
  if cfg then
    s.nodes.mode(cfg.mode)
    if modeChanged and s.tab == 1 then s.content = nil end
    if s.confirm then
      if cfg.mode ~= s.confirm.mode or cfg.tun ~= s.confirm.tun then
        s.error = "设置未生效，请重试"
      end
    end
    startStream(s)
  elseif s.stream then
    s.stream.stop()
    s.stream, s.live = nil, false
    s.down, s.up = table.create(45, 0), table.create(45, 0)
  end
  local confirming = s.confirm
  s.confirm = nil
  if (previous == nil) ~= (cfg == nil) then service.onAvailabilityChanged() end
  if changed or confirming then render(s) end
end

-- Shortcuts and service hooks wake the bar even while the panel is open.
-- A local write has its own confirmation read, which must finish first.
noctalia.state.watch("barRouting", function(cfg)
  local s = active
  if not s or s.pending or s.confirm then return end
  s.revision = s.revision + 1
  applyStatus(s, cfg or nil)
end)

local function refresh(s, statusOnly)
  if s ~= active then return end
  if not s.reading and not s.pending then
    s.reading = true
    local revision = s.revision
    api.status(function(cfg)
      if s ~= active or s.revision ~= revision then return end
      applyStatus(s, cfg)
      noctalia.state.set("routing", cfg or false)
    end)
  end
  if not statusOnly and s.tab == 1 then s.nodes.refresh() end
end

local function change(s, patch)
  if not s.cfg or s.pending or s.confirm then return end
  -- Render the requested value immediately, then read the controller back.
  -- A read started before this change must not undo the control's new state.
  s.revision = s.revision + 1
  s.reading, s.error = false, nil
  s.pending = table.clone(s.cfg)
  if patch.tun then s.pending.tun = patch.tun.enable end
  if patch.mode then s.pending.mode = patch.mode end
  render(s)
  api.configure(patch, function(ok)
    if s ~= active then
      noctalia.state.set("refresh", true)
      return
    end
    if ok then s.confirm = s.pending else s.error = "操作失败，请检查 Mihomo" end
    s.pending = nil
    refresh(s, true)
    render(s)
  end)
end

local function controls(s)
  local cfg = s.pending or s.confirm or s.cfg
  local enabled = s.cfg ~= nil and not s.pending and not s.confirm
  local index = 0
  for i, mode in ipairs(modes) do
    if cfg and mode.value == cfg.mode then index = i - 1 end
  end
  return ui.row({ gap = 10, align = "center" }, {
    ui.segmented({
      options = modes, selectedIndex = index, enabled = enabled,
      onChange = function(_, mode) change(s, { mode = mode }) end,
    }),
    ui.spacer({ flexGrow = 1 }),
    ui.label({ text = "TUN", fontWeight = "bold", fontSize = 13 }),
    ui.toggle({
      checked = cfg and cfg.tun or false, enabled = enabled,
      onChange = function(value) change(s, { tun = { enable = value == "true" } }) end,
    }),
  })
end

local function selectTab(s, index)
  if index == s.tab then return end
  if tabs[s.tab].page then tabs[s.tab].page.close() end
  s.tab, s.content = index, nil
  local page = tabs[index].page
  if page then
    page.open(s.redraw, s.changed)
  else
    s.nodes.refresh()
  end
  render(s)
end

render = function(s)
  if s ~= active then return end
  local status = s.cfg and "运行中" or (s.loaded and "连接失败" or "连接中…")
  local errorText = s.loaded and not s.cfg and "无法连接 Mihomo，检查服务后刷新" or s.error
  local items = {
    ui.row({ align = "center", gap = 8 }, {
      ui.image({ path = s.loaded and indicator.path(s.cfg) or "icons/unknown-off.svg",
        width = 22, height = 22, fit = "contain" }),
      ui.label({ text = "Mihomo", fontWeight = "bold", fontSize = 17 }),
      ui.label({ text = status, color = s.cfg and "primary" or "on_surface_variant", fontSize = 12 }),
      ui.spacer({ flexGrow = 1 }),
      ui.button({
        glyph = "power", variant = s.tab == 0 and "secondary" or "ghost",
        controlSize = "sm", tooltip = "管理 Mihomo 服务",
        onClick = function() selectTab(s, s.tab == 0 and 1 or 0) end,
      }),
      ui.button({
        glyph = "refresh", variant = "ghost", controlSize = "sm", tooltip = "刷新核心状态和节点",
        onClick = function() s.error = nil; refresh(s); render(s) end,
      }),
      ui.button({ glyph = "close", variant = "ghost", controlSize = "sm", tooltip = "关闭", onClick = function() panel.close() end }),
    }),
    traffic(s),
    controls(s),
  }
  if errorText then table.insert(items, ui.label({ key = "notice", text = errorText, color = "error", fontSize = 12 })) end
  local buttons = {}
  for i, tab in ipairs(tabs) do
    table.insert(buttons, ui.button({
      key = tab.label, text = tab.label, glyph = tab.glyph, glyphSize = 14,
      variant = i == s.tab and "primary" or "ghost", controlSize = "sm", flexGrow = 1, width = 0,
      onClick = function() selectTab(s, i) end,
    }))
  end
  table.insert(items, ui.row({ key = "tabs", gap = 4, radius = 12, padding = 3, fill = "surface_container" }, buttons))
  -- Traffic samples change the header, not the list or its callbacks.
  if not s.content then s.content = (tabs[s.tab].page or s.nodes).view() end
  table.insert(items, s.content)
  panel.render(ui.column({ flexGrow = 1, gap = 11 }, items))
end

function onOpen()
  local s = {
    tab = 1, revision = 0, ticks = 0,
    down = table.create(45, 0), up = table.create(45, 0),
  }
  active = s
  s.redraw = function()
    s.content = nil
    render(s)
  end
  s.changed = function()
    if s ~= active then
      noctalia.state.set("refresh", true)
      return
    end
    s.nodes.close()
    s.nodes = nodes.new(s.redraw)
    if s.tab == 1 then s.content = nil end
    refresh(s)
  end
  s.nodes = nodes.new(s.redraw)
  panel.setWantsSecondTicks(true)
  refresh(s)
  render(s)
end

function update()
  if not active then return end
  active.ticks = active.ticks + 1
  local page = tabs[active.tab].page
  if page and page.update then page.update() end
  if active.tab == 1 and active.ticks % 5 == 0 then active.nodes.refresh() end
end

function onClose()
  local s = active
  active = nil
  if not s then return end
  if s.confirm then noctalia.state.set("refresh", true) end
  s.nodes.close()
  s.content = nil
  if s.stream then s.stream.stop() end
  if tabs[s.tab].page then tabs[s.tab].page.close() end
end
