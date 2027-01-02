local service = {}
local active, writing
local systemctl = "/run/current-system/sw/bin/systemctl"
local actions = { start = "启动", restart = "重启", stop = "停止" }
local states = {
  active = "运行中", inactive = "已停止", failed = "运行失败",
  activating = "启动中", deactivating = "停止中", reloading = "重载中",
}

local function refresh(s)
  if s ~= active or s.reading or writing then return end
  s.reading, s.confirm, s.ticks = true, nil, 0
  s.redraw()
  local function finish(result)
    if s ~= active then return end
    -- is-active reports inactive and failed on stdout with exit code 3.
    local state = (result.stdout or ""):match("^%s*(%S+)%s*$")
    local valid = (result.exitCode == 0 or result.exitCode == 3)
      and not result.timedOut and not result.stdoutTruncated and states[state]
    s.state, s.reading = valid and state or nil, false
    s.redraw()
  end
  if not noctalia.runAsync({ systemctl, "is-active", "mihomo" }, finish, 5000) then
    finish({ exitCode = -1 })
  end
end

local function allowed(s, action)
  if s ~= active or writing or s.reading or not actions[action] then return false end
  if action == "start" then return s.state == "inactive" or s.state == "failed" end
  return s.state == "active"
end

local function execute(s, action)
  if not allowed(s, action) or (action ~= "start" and s.confirm ~= action) then return end
  writing, s.confirm, s.problem = action, nil, nil
  s.redraw()
  local function finish(result)
    writing = nil
    -- Serialize writes across visits, but never redraw a page that has closed.
    if active then
      if result.timedOut then
        active.problem = "操作超时，请核对服务状态"
      elseif result.exitCode ~= 0 then
        active.problem = actions[action] .. "失败，请检查服务日志和权限"
      end
      refresh(active)
    end
    (active or s).changed()
  end
  -- Match the exact sudo-rs whitelist in nixos/services/mihomo.nix.
  local args = { "/run/wrappers/bin/sudo", "-n", systemctl, action, "mihomo" }
  if not noctalia.runAsync(args, finish, 60000) then finish({ exitCode = -1 }) end
end

function service.open(redraw, changed)
  active = { redraw = redraw, changed = changed }
  refresh(active)
end

function service.close()
  active = nil
end

-- A service started or stopped outside the panel can change the available
-- actions while this page is visible. Leave ordinary routing changes alone.
function service.onAvailabilityChanged()
  if active then refresh(active) end
end

function service.update()
  local s = active
  if not s or s.reading or writing then return end
  if s.state == "activating" or s.state == "deactivating" or s.state == "reloading" then
    s.ticks = s.ticks + 1
    if s.ticks >= 2 then refresh(s) end
  end
end

function service.view()
  local s = active
  local confirm = s.confirm
  local status = writing and "正在" .. actions[writing] .. "…" or (s.reading and "查询中…")
    or states[s.state] or "无法读取状态"
  local function button(action)
    return ui.button({
      text = actions[action], flexGrow = 1, width = 0, controlSize = "sm",
      variant = action == "stop" and "ghost" or "secondary",
      enabled = not confirm and allowed(s, action),
      onClick = function()
        if s.confirm or not allowed(s, action) then return end
        if action == "start" then execute(s, action); return end
        s.confirm, s.problem = action, nil
        s.redraw()
      end,
    })
  end
  local rows = {
    ui.row({ align = "center", gap = 8 }, {
      ui.label({ text = "系统服务", flexGrow = 1, fontWeight = "bold", fontSize = 14 }),
      ui.button({ glyph = "refresh", tooltip = "刷新服务状态", variant = "ghost", controlSize = "sm",
        enabled = not s.reading and not writing, onClick = function() s.problem = nil; refresh(s) end }),
    }),
    ui.column({ gap = 12, padding = 14, fill = "surface_container", radius = 12 }, {
      ui.row({ align = "center", gap = 8 }, {
        ui.label({ text = "mihomo.service", fontSize = 15, fontWeight = "bold", flexGrow = 1 }),
        ui.label({ text = status, fontSize = 13, color = s.state == "active" and "primary" or "on_surface_variant" }),
      }),
      ui.row({ gap = 8 }, { button("start"), button("restart"), button("stop") }),
    }),
  }
  if confirm then
    -- Keep confirmation below the original buttons so a double click is safe.
    table.insert(rows, ui.label({ text = actions[confirm] .. "服务可能中断当前代理和 TUN 连接。", fontSize = 13 }))
    table.insert(rows, ui.row({ gap = 8 }, {
      ui.spacer({ flexGrow = 1 }),
      ui.button({ text = "取消", variant = "ghost", controlSize = "sm",
        onClick = function() s.confirm = nil; s.redraw() end }),
      ui.button({ text = "确认" .. actions[confirm], variant = "destructive", controlSize = "sm",
        onClick = function() execute(s, confirm) end }),
    }))
  else
    table.insert(rows, ui.label({
      text = s.problem or "启停服务不会更改开机自启设置。",
      color = s.problem and "error" or "on_surface_variant", fontSize = 12,
    }))
  end
  return ui.column({ key = "service", flexGrow = 1, gap = 10 }, rows)
end

return service
