local api = require("./api.luau")

local function paint(state)
  local total = api.total(state)
  local failed = state and not total
  local color = failed and "error" or (total and total > 0 and "primary" or "on_surface")
  local icons = { ui.glyph({ name = "mail", size = 16, color = color }) }
  if failed or (total and total > 0) then
    table.insert(icons, ui.label({
      text = failed and "?" or (total > 99 and "99+" or tostring(total)),
      fontWeight = "bold", fontSize = 11, color = color,
    }))
  end
  local layout = barWidget.isVertical() and ui.column or ui.row
  barWidget.render(layout({ align = "center", gap = 2 }, icons))
  local hint = not state and "正在查询" or (failed and "部分账户不可用" or (total .. " 封未读"))
  if state and not failed and #state.accounts == 0 then hint = "尚未配置邮箱" end
  local tip = { { "收件箱", hint } }
  for _, account in ipairs(state and state.accounts or {}) do
    table.insert(tip, { account.name, account.unread and tostring(account.unread) or "查询失败" })
  end
  table.insert(tip, { "左键", "打开收件箱" })
  table.insert(tip, { "右键", "写信" })
  table.insert(tip, { "中键", "同步收件箱" })
  barWidget.setTooltip(tip)
end

function onClick()
  noctalia.togglePanel("wenjiu/mail:inbox")
end

function onRightClick()
  api.terminal("compose")
end

function onMiddleClick()
  noctalia.state.set("refreshInbox", true)
end

noctalia.state.watch("counts", paint)
paint(noctalia.state.get("counts"))
