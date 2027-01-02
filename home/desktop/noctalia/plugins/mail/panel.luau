local api = require("./api.luau")
local active, writing
local render
local muted = "on_surface_variant"

local function terminal(s, action, message)
  if api.terminal(action, message and message.account or s.account, message and message.id) then
    panel.close()
  else
    s.error = "无法打开终端"
    render(s)
  end
end

local function showList(s)
  s.message, s.body, s.confirm, s.error = nil, nil, nil, nil
  render(s)
end

local function accountFor(index, name)
  for _, a in ipairs(index.accounts) do
    if a.name == name then return a end
  end
end

local function preview(s, message)
  if s ~= active or writing then return end
  s.message, s.body, s.error = message, nil, nil
  s.validity = accountFor(s.index, message.account).validity
  local token = {}
  s.preview = token
  render(s)
  api.run({ "read", message.account, message.id }, function(data)
    if active ~= s or s.message ~= message or s.preview ~= token then return end
    if data and type(data.text) == "string" then
      s.body = data
    else
      s.error = "读取正文失败，请重试"
    end
    render(s)
  end)
end

local function change(s, m, action)
  if s ~= active or writing then return end
  writing, s.confirm, s.error = true, nil, nil
  render(s)
  api.run({ action, m.account, m.id }, function(data)
    writing = false
    if data and data.ok then
      noctalia.state.set("mailAction", { action = action, account = m.account, id = m.id })
    end
    if active ~= s then
      if active then render(active) end
      return
    end
    if not data or not data.ok then
      s.error = (action == "archive" or action == "trash")
        and "移动失败，请检查目标文件夹" or "操作失败，请刷新后重试"
      render(s)
      return
    end
    if action == "seen" or action == "unseen" then m.unread = action == "unseen" end
    if action == "star" or action == "unstar" then m.starred = action == "star" end
    if action == "trash" or action == "archive" then showList(s) else render(s) end
  end)
end

local function icon(name, tip, click, enabled)
  return ui.button({ glyph = name, tooltip = tip, variant = "ghost", controlSize = "sm",
    enabled = enabled ~= false, onClick = click })
end

local function subject(m)
  return m.subject ~= "" and m.subject or "（无主题）"
end

local function row(s, m)
  local sender = m.from ~= "" and m.from or "未知发件人"
  local lines = {
    ui.row({ gap = 6, align = "center" }, {
      ui.box({ width = 6, height = 6, radius = 3, fill = m.unread and "primary" or "outline_variant/0.35" }),
      ui.label({ text = sender, fontSize = 14, fontWeight = m.unread and "bold" or "medium",
        flexGrow = 1, width = 0, maxWidth = 190, maxLines = 1 }),
      ui.label({ text = m.account, fontSize = 11, maxWidth = 72, maxLines = 1, color = "secondary" }),
      ui.label({ text = "·  " .. m.date, fontSize = 11, color = muted }),
    }),
    ui.label({ text = subject(m), maxWidth = 345, maxLines = 1, fontSize = 13,
      color = m.unread and "on_surface" or muted }),
  }
  return ui.row({ gap = 4, paddingH = 10, paddingV = 8, radius = 11, align = "center",
    fill = m.unread and "primary/0.10" or "surface_container" }, {
    ui.column({ gap = 5, width = 0, flexGrow = 1, tooltip = subject(m),
      onClick = function() preview(s, m) end }, lines),
    icon(m.starred and "star-filled" or "star", m.starred and "取消星标" or "添加星标",
      function() change(s, m, m.starred and "unstar" or "star") end, not writing),
  })
end

local function filter(s, account, mode)
  s.account, s.filter, s.error = account, mode, nil
  render(s)
end

local function inbox(s)
  local options, selected = { "全部账户" }, 0
  local accounts = s.index and s.index.accounts or {}
  local messages, failed = {}, {}
  local loading = s.index and s.index.loading
  local filling = false
  for i, a in ipairs(accounts) do
    options[i + 1] = a.name .. "  ·  " .. (not a.error and a.unread and tostring(a.unread) or "?")
    if a.name == s.account then selected = i end
    if not s.account or a.name == s.account then
      if s.filter == "unread" and a.unreadLoading then filling = true end
      if a.error or a.stale or (s.filter == "unread" and a.unreadIncomplete) then table.insert(failed, a.name) end
      for _, m in ipairs(a.messages or {}) do
        if s.filter == "all" or m.unread then table.insert(messages, m) end
      end
    end
  end
  table.sort(messages, api.newer)
  local rows = {}
  for i = 1, math.min(#messages, 20) do rows[i] = row(s, messages[i]) end
  local problem = s.error or (not s.index and "邮件服务尚未就绪，请重新加载插件")
    or (s.index.failed and "同步失败，请检查账户或网络")
    or (#failed > 0 and ("同步不完整 · " .. table.concat(failed, "、")))
  local count = #rows
  if #rows == 0 then
    local unconfigured = s.index and not s.index.failed and #accounts == 0
    local hint = loading and "正在收取邮件…" or (filling and "正在查找未读邮件…") or (problem and "未能获取邮件")
      or (unconfigured and "在终端运行 mail-add 账户名 添加邮箱")
      or (s.filter == "unread" and "没有未读邮件" or "收件箱为空")
    table.insert(rows, ui.column({ align = "center", paddingV = 90, gap = 12 }, {
      ui.glyph({ name = "mail-opened", size = 32, color = muted }),
      ui.label({ text = hint, fontSize = 14, color = muted }),
    }))
  end
  local total = api.total(s.index)
  local hint = (writing and "正在更新…") or (loading and "正在同步…") or problem
    or (filling and "正在补取更早的未读邮件…")
    or ("最近 " .. count .. " 封" .. (total and ("    ·    全部账户未读 " .. total .. " 封") or ""))
  return {
    ui.row({ gap = 6, align = "center" }, {
      ui.glyph({ name = "mail", size = 21, color = "primary" }),
      ui.label({ text = "收件箱", fontWeight = "bold", fontSize = 18, flexGrow = 1 }),
      ui.button({ text = "写信", glyph = "edit", variant = "primary", controlSize = "sm",
        onClick = function() terminal(s, "compose") end }),
      icon("refresh", "刷新收件箱", function()
        s.error = nil
        noctalia.state.set("refreshInbox", true)
      end, not loading and not writing),
      icon("close", "关闭", function() panel.close() end),
    }),
    ui.row({ gap = 10, align = "center" }, {
      ui.select({ key = "account", options = options, selectedIndex = selected, enabled = not writing,
        flexGrow = 1, width = 0, controlSize = "sm", onChange = function(index)
          local a = accounts[tonumber(index)]
          filter(s, a and a.name, s.filter)
        end }),
      ui.segmented({ options = { "全部", "未读" }, selectedIndex = s.filter == "all" and 0 or 1,
        enabled = not writing, onChange = function(index)
          filter(s, s.account, tonumber(index) == 1 and "unread" or "all")
        end }),
    }),
    ui.scroll({ key = "inbox:" .. s.filter .. ":" .. (s.account or ""), flexGrow = 1, gap = 6 }, rows),
    ui.label({ text = hint, color = problem and "error" or muted, fontSize = 12, maxLines = 1, maxWidth = 405 }),
  }
end

local function detail(s)
  local m, body = s.message, s.body
  local sender = m.from
  if m.address and m.address ~= "" and m.address ~= sender then
    sender = sender .. "  <" .. m.address .. ">"
  end
  local actions = {
    ui.button({ key = "toggle-seen", text = m.unread and "标为已读" or "标为未读", variant = "secondary", controlSize = "sm",
      enabled = not writing, onClick = function() change(s, m, m.unread and "seen" or "unseen") end }),
    icon(m.starred and "star-filled" or "star", m.starred and "取消星标" or "添加星标",
      function() change(s, m, m.starred and "unstar" or "star") end, not writing),
    ui.spacer({ flexGrow = 1 }),
    icon("archive", "归档", function() change(s, m, "archive") end, not writing),
    icon("trash", "移入废纸篓", function() s.confirm = true; render(s) end, not writing),
    ui.button({ text = "回复", glyph = "arrow-back-up", controlSize = "sm", variant = "primary",
      enabled = not writing, onClick = function() terminal(s, "reply", m) end }),
  }
  if body and (body.attachments or 0) > 0 then
    table.insert(actions, 3, ui.button({ glyph = "paperclip", text = tostring(body.attachments),
      controlSize = "sm", variant = "ghost", tooltip = "查看与下载附件",
      onClick = function() terminal(s, "attachments", m) end }))
  end
  local text = body and (body.text ~= "" and body.text or "（无文字正文）")
    or (s.error and "" or "正在读取正文…")
  local items = {
    ui.row({ gap = 8, align = "center" }, {
      icon("arrow-left", "返回收件箱", function() showList(s) end, not writing),
      ui.label({ text = m.account, maxWidth = 168, maxLines = 1, color = "primary", fontSize = 13 }),
      ui.spacer({ flexGrow = 1 }),
      ui.label({ text = m.date, color = muted, fontSize = 12 }),
      icon("refresh", "重新读取", function() preview(s, m) end, not writing),
      icon("close", "关闭", function() panel.close() end),
    }),
    ui.label({ text = subject(m), maxWidth = 406, maxLines = 3, fontSize = 17, fontWeight = "bold" }),
    ui.label({ text = sender, color = muted, fontSize = 13, maxLines = 2, maxWidth = 400 }),
    ui.scroll({ key = "body", flexGrow = 1, padding = 12, fill = "surface_container", radius = 12 }, {
      ui.label({ text = text, fontSize = 14, maxWidth = 381 }),
    }),
  }
  local note = s.error or (writing and "正在更新…") or (body and body.truncated and "正文较长，仅预览前 32000 字符")
  if note then table.insert(items, ui.label({ text = note, color = s.error and "error" or muted, fontSize = 12 })) end
  if s.confirm then
    actions = {
      ui.label({ text = "移入废纸篓？", fontSize = 14, flexGrow = 1 }),
      ui.button({ key = "confirm-trash", text = "确认移动", variant = "destructive", controlSize = "sm",
        onClick = function() change(s, m, "trash") end }),
      ui.button({ text = "取消", controlSize = "sm", onClick = function() s.confirm = nil; render(s) end }),
    }
  end
  table.insert(items, ui.row({ gap = 5, align = "center" }, actions))
  return items
end

render = function(s)
  if s ~= active then return end
  panel.render(ui.column({ flexGrow = 1, gap = 11 }, s.message and detail(s) or inbox(s)))
end

noctalia.state.watch("inbox", function(index)
  local s = active
  if not s then return end
  s.index = index
  if s.account and not accountFor(index, s.account) then s.account = nil end
  local m = s.message
  if not m then render(s); return end
  local a = accountFor(index, m.account)
  -- A UID can identify a different message after a mailbox reset.
  if not a or (s.validity and a.validity and a.validity ~= s.validity) then
    showList(s)
    return
  end
  -- Keep the preview object (and any in-flight body request) alive.
  for _, fresh in ipairs(a.messages or {}) do
    if fresh.id == m.id then
      if m.unread ~= fresh.unread or m.starred ~= fresh.starred then
        m.unread, m.starred = fresh.unread, fresh.starred
        render(s)
      end
      return
    end
  end
end)

function onOpen()
  active = { filter = "all", index = noctalia.state.get("inbox") }
  render(active)
  noctalia.state.set("openedInbox", true)
end

function onClose()
  active = nil
end
