local api = require("./api.luau")
local nodes = {}

-- Only Selector groups accept manual choices. Prefer the main (largest)
-- ordinary selector in rule mode, without relying on subscription naming.
local function selectors(proxies)
  local names = {}
  for name, p in pairs(proxies) do
    if p.type == "Selector" and not p.hidden and type(p.all) == "table" then
      table.insert(names, name)
    end
  end
  table.sort(names, function(a, b)
    if a == "GLOBAL" or b == "GLOBAL" then return b == "GLOBAL" and a ~= b end
    local n, m = #proxies[a].all, #proxies[b].all
    if n ~= m then return n > m end
    return a < b
  end)
  return names
end

local function latency(proxy, measured)
  if measured == false then return "失败" end
  local history = proxy.history or {}
  local last = history[#history]
  local ms = measured or (last and last.delay)
  if type(ms) ~= "number" then return "测速" end
  if ms <= 0 or ms >= 65535 then return "超时" end
  return tostring(ms) .. " ms"
end

local function empty(text)
  return ui.column({ flexGrow = 1, align = "center", justify = "center" }, {
    ui.label({ text = text, color = "on_surface_variant" }),
  })
end

-- Give every open panel a separate model so delayed replies cannot update
-- another instance of the panel or another subscription.
function nodes.new(redraw)
  local model = {}
  local data, groups, group, mode, previous
  local query, delays = "", {}
  local loading, switching, test, problem
  local revision = 0

  function model.close()
    revision = revision + 1
    redraw = nil
  end

  function model.mode(value)
    if mode == value then return end
    mode = value
    if groups and value == "global" and table.find(groups, "GLOBAL") then
      previous = group
      group, query = "GLOBAL", ""
    elseif groups and group == "GLOBAL" then
      group, query = table.find(groups, previous) and previous or groups[1], ""
    end
  end

  function model.refresh()
    if loading or switching then return end
    loading = true
    local current = revision
    api.proxies(function(proxies)
      if current ~= revision then return end
      loading = false
      data = proxies
      if data then
        groups = selectors(data)
        if not table.find(groups, group) then
          group = (mode == "global" and table.find(groups, "GLOBAL")) and "GLOBAL" or groups[1]
          query = ""
        end
      end
      redraw()
    end)
  end

  local function choose(name)
    if switching or not data or data[group].now == name then return end
    revision = revision + 1
    loading, switching, problem = false, name, nil
    local selected = data[group]
    redraw()
    api.select(group, name, function(ok)
      if not redraw then return end
      switching = nil
      if ok then
        selected.now = name
      else
        problem = "切换失败，请确认节点仍在此策略组中"
      end
      model.refresh()
      redraw()
    end)
  end

  local function measure(name, batch)
    if test then return end
    test, problem = { name = name, batch = batch }, nil
    redraw()
    api.delay(name, batch, function(result, status)
      if not redraw then return end
      test = nil
      if not batch and status == 504 then
        delays[name] = 0
      elseif not result then
        if not batch then delays[name] = false end
        problem = "测速失败，请稍后重试"
      elseif batch then
        for node, delay in pairs(result) do
          if type(delay) == "number" then delays[node] = delay end
        end
      else
        delays[name] = result.delay
      end
      redraw()
    end)
  end

  local function row(name, selected)
    local proxy = data[name] or {}
    local busy = test and (test.batch or test.name == name)
    local label = switching == name and "切换中…" or name
    local detail = proxy.now and ("策略组 → " .. proxy.now) or proxy.type
    return ui.row({
      key = "node:" .. name, align = "center", gap = 4, radius = 10,
      fill = selected and "primary/0.13" or "surface/0",
    }, {
      ui.button({
        text = label, glyph = selected and "circle-check" or "circle",
        contentAlign = "start", variant = "ghost", controlSize = "sm",
        flexGrow = 1, width = 0, enabled = not switching,
        tooltip = name .. (detail and (" · " .. detail) or ""),
        onClick = function() choose(name) end,
      }),
      ui.button({
        text = busy and "…" or latency(proxy, delays[name]),
        variant = "ghost", controlSize = "sm", width = 85,
        tooltip = "测试此节点延迟", enabled = not test,
        onClick = function() measure(name, false) end,
      }),
    })
  end

  function model.view()
    if not data then return empty(loading and "正在读取策略组…" or "无法读取策略组，请刷新") end
    if not group then return empty("当前配置中没有可手动选择的策略组") end
    local current = data[group]
    local options = {}
    for i, name in ipairs(groups) do
      options[i] = name .. "  ·  " .. tostring(#data[name].all)
    end
    local rows = {}
    local needle = query:lower()
    for _, name in ipairs(current.all) do
      if name:lower():find(needle, 1, true) then
        -- The host accepts at most 256 children per container.
        if #rows == 255 then
          table.insert(rows, ui.label({ text = "仅显示前 255 项，请缩小搜索范围" }))
          break
        end
        table.insert(rows, row(name, name == current.now))
      end
    end
    if #rows == 0 then table.insert(rows, ui.label({ text = "没有匹配的节点", color = "on_surface_variant" })) end

    return ui.column({ key = "nodes", gap = 8, flexGrow = 1 }, {
      ui.row({ gap = 8, align = "center" }, {
        ui.select({
          key = "groups", options = options, selectedIndex = table.find(groups, group) - 1,
          flexGrow = 1, width = 0, controlSize = "sm", enabled = not switching and not test,
          onChange = function(index)
            group, query, problem = groups[tonumber(index) + 1], "", nil
            redraw()
          end,
        }),
        ui.button({
          text = test and test.batch and "测速中" or "整组测速", glyph = "activity",
          variant = "outline", controlSize = "sm", enabled = not test and not switching,
          onClick = function() measure(group, true) end,
        }),
      }),
      ui.input({
        key = "search:" .. group, value = query, placeholder = "搜索当前策略组的节点",
        controlSize = "sm", onChange = function(value) query = value; redraw() end,
      }),
      ui.label({
        text = problem or ("当前  ·  " .. (current.now or "未选择")),
        color = problem and "error" or "on_surface_variant", fontSize = 12, maxLines = 1, maxWidth = 380,
      }),
      ui.scroll({ key = "list:" .. group .. ":" .. query, flexGrow = 1, gap = 3 }, rows),
    })
  end

  return model
end

return nodes
