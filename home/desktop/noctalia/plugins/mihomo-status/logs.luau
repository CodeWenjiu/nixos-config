local api = require("./api.luau")
local logs = {}
local active

-- Keep only this view's last 80 messages. Never store them in widget state
-- or write the controller's output (which can include addresses) to disk.
function logs.open(redraw)
  local log = { rows = {}, serial = 0 }
  active = log
  log.stream = api.logs(function(level, message)
    if active ~= log then return end
    log.serial = log.serial + 1
    table.insert(log.rows, {
      key = tostring(log.serial), text = message, time = os.date("%H:%M:%S"),
      alert = level == "error" or level == "warning",
    })
    if #log.rows > 80 then table.remove(log.rows, 1) end
    -- The panel's second tick coalesces bursts of log events.
    log.dirty = true
  end, function()
    if active == log then log.stream = nil; redraw() end
  end)
  log.redraw = redraw
end

function logs.update()
  if active.dirty then
    active.dirty = false
    active.redraw()
  end
end

function logs.close()
  if active.stream then active.stream.stop() end
  active = nil
end

function logs.view()
  local log = active
  local rows = {}
  if log.stream and #log.rows == 0 then
    table.insert(rows, ui.label({ text = "等待新的日志…", color = "on_surface_variant" }))
  end
  for _, row in ipairs(log.rows) do
    table.insert(rows, ui.column({ key = row.key, gap = 4, tooltip = row.text }, {
      ui.label({ text = row.time, fontSize = 11, color = row.alert and "error" or "primary" }),
      ui.label({ text = row.text, fontSize = 12, maxLines = 3, maxWidth = 365 }),
    }))
  end
  return ui.column({ key = "logs", flexGrow = 1, gap = 8 }, {
    ui.row({ align = "center", gap = 8 }, {
      ui.label({ text = log.stream and "实时日志 · 最多保留 80 条" or "日志流已断开",
        flexGrow = 1, fontSize = 12, color = "on_surface_variant" }),
      ui.button({
        text = log.stream and "清空显示" or "重连", controlSize = "sm", variant = "ghost",
        onClick = function()
          if log.stream then log.rows = {} else logs.open(log.redraw) end
          log.redraw()
        end,
      }),
    }),
    ui.scroll({ flexGrow = 1, gap = 10, stickToBottom = true }, rows),
  })
end

return logs
