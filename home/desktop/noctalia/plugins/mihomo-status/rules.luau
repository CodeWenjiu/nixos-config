local api = require("./api.luau")
local rules = {}
local active
local limit = 40

-- Rule indices are positions, not stable IDs. Check the selected row against
-- a fresh snapshot before PATCH, then verify the result even on HTTP 204.
local function lookup(page, expected)
  for _, item in ipairs(page.rows) do
    if item.index == expected.index and item.type == expected.type and item.payload == expected.payload
        and item.proxy == expected.proxy and item.managed == false and type(item.disabled) == "boolean" then
      return item
    end
  end
end

local function loadPage(s, offset, expected)
  if s ~= active or s.busy then return end
  s.busy, s.notice, s.selected = true, nil, nil
  s.redraw()
  local function finish(page, notice)
    if active ~= s then return end
    s.busy, s.page, s.offset = false, page, page and page.offset or offset
    s.notice = notice or (not page and "无法读取规则，请重试")
    s.redraw()
  end
  api.rules(s.term, offset, limit, function(page)
    if active ~= s then return end
    if not expected or not page then finish(page); return end
    local current = lookup(page, expected)
    if not current or current.disabled ~= expected.disabled then
      finish(page, "规则已变化，请重新选择")
      return
    end
    api.disableRule(current.index, not current.disabled, function(ok)
      if active ~= s then return end
      if not ok then finish(page, "操作失败，请刷新重试"); return end
      api.rules(s.term, offset, limit, function(updated)
        if active ~= s then return end
        local after = updated and lookup(updated, expected)
        if after and after.disabled ~= current.disabled then
          finish(updated)
        else
          finish(updated, "未能确认规则状态，请刷新")
        end
      end)
    end)
  end)
end

function rules.open(redraw)
  active = { term = "", draft = "", offset = 0, redraw = redraw }
  loadPage(active, 0)
end

function rules.close()
  active = nil
end

local function row(s, r)
  local selected = s.selected == r.index
  local label = r.payload ~= "" and r.payload or r.type
  local detail = r.type .. " → " .. r.proxy
  local tooltip = "#" .. (r.index + 1) .. "  " .. label .. "\n" .. detail
  if r.hits then tooltip = tooltip .. "\n命中 " .. r.hits .. " 次" end
  local width = selected and 216 or 274
  local children = {
    ui.column({ width = 0, flexGrow = 1, gap = 2, tooltip = tooltip }, {
      ui.label({ text = label, maxLines = 1, maxWidth = width, fontSize = 14 }),
      ui.label({ text = detail, maxLines = 1, maxWidth = width, color = "on_surface_variant", fontSize = 12 }),
    }),
  }
  if r.managed ~= false or type(r.disabled) ~= "boolean" then
    table.insert(children, ui.label({
      text = r.managed and "系统管理" or "只读", color = "on_surface_variant", fontSize = 12,
    }))
  else
    if selected then
      table.insert(children, ui.button({
        text = "确认", variant = "destructive", controlSize = "sm",
        onClick = function()
          if s.selected == r.index then loadPage(s, s.offset, r) end
        end,
      }))
    end
    table.insert(children, ui.button({
      text = selected and "取消" or (r.disabled and "启用" or "禁用"),
      enabled = not s.busy, controlSize = "sm", variant = "ghost",
      onClick = function()
        s.selected, s.notice = not selected and r.index or nil, nil
        s.redraw()
      end,
    }))
  end
  return ui.row({
    key = "rule:" .. r.index, gap = 4, align = "center", radius = 10,
    paddingH = 10, paddingV = 6, fill = r.disabled and "error/0.12" or "surface_container",
  }, children)
end

function rules.view()
  local s = active
  local function submit()
    if s.busy then return end
    s.term = s.draft
    loadPage(s, 0)
  end
  local total = s.page and s.page.total or 0
  local rows = {}
  for _, r in ipairs(s.page and s.page.rows or {}) do table.insert(rows, row(s, r)) end
  local caption = total == 0 and "没有匹配的规则"
    or string.format("%d–%d / %d", s.offset + 1, s.offset + #rows, total)
  return ui.column({ key = "rules", flexGrow = 1, gap = 8 }, {
    ui.row({ gap = 6, align = "center" }, {
      ui.input({
        key = "rules-search", value = s.draft, placeholder = "搜索域名、类型或策略，回车查询",
        flexGrow = 1, width = 0, controlSize = "sm", enabled = not s.busy,
        onChange = function(value) s.draft = value end, onSubmit = submit,
      }),
      ui.button({ glyph = "search", tooltip = "查询规则", controlSize = "sm", enabled = not s.busy, onClick = submit }),
    }),
    ui.scroll({ key = "rules:" .. s.offset .. ":" .. s.term, flexGrow = 1, gap = 4 }, rows),
    ui.row({ gap = 6, align = "center" }, {
      ui.label({ text = s.busy and "读取中…" or caption, flexGrow = 1, fontSize = 13 }),
      ui.button({ glyph = "refresh", variant = "ghost", tooltip = "刷新规则", controlSize = "sm",
        enabled = not s.busy, onClick = function() loadPage(s, s.offset) end }),
      ui.button({ glyph = "chevron-left", variant = "ghost", tooltip = "上一页", controlSize = "sm",
        enabled = not s.busy and s.offset > 0, onClick = function() loadPage(s, s.offset - limit) end }),
      ui.button({ glyph = "chevron-right", variant = "ghost", tooltip = "下一页", controlSize = "sm",
        enabled = not s.busy and s.offset + limit < total, onClick = function() loadPage(s, s.offset + limit) end }),
    }),
    ui.label({
      text = s.notice or "临时启停，重启服务或重载配置后重置", fontSize = 12,
      color = s.notice and "error" or "on_surface_variant",
    }),
  })
end

return rules
