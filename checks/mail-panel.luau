-- Each plugin entry has its own globals. Only the state bus crosses runtimes.
-- Capture argv and deliver results explicitly, including out-of-order replies.
local queue, values, watchers = {}, {}, {}
local bar, tree, inbox
local function copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for k, v in pairs(value) do result[k] = copy(v) end
  return result
end
local runtime = {
  state = {
    get = function(key) return copy(values[key]) end,
    set = function(key, value)
      values[key] = copy(value)
      for _, fn in ipairs(watchers[key] or {}) do fn(copy(value)) end
    end,
    watch = function(key, fn)
      watchers[key] = watchers[key] or {}
      table.insert(watchers[key], fn)
    end,
  },
  json = { decode = function(value) return value end },
  runAsync = function(args, done, timeoutMs)
    assert(type(args) == "table", "mail must use argv")
    if args[2] == "list" and args[3] == "unread" then
      assert(timeoutMs and timeoutMs <= 12000)
    end
    table.insert(queue, { args = args, done = done })
    return true
  end,
  togglePanel = function(id)
    assert(id == "wenjiu/mail:inbox")
    inbox.onOpen()
  end,
}
local ui = setmetatable({}, { __index = function(_, kind)
  return function(props, children)
    props.kind, props.children = kind, children
    return props
  end
end })

local function load(name, globals)
  local env = setmetatable(globals or {}, { __index = getfenv() })
  env.noctalia, env.ui = runtime, ui
  env.require = function(path)
    return setfenv(assert(loadstring(sources[path], path)), env)()
  end
  env.require("./" .. name .. ".luau")
  assert(not env.update, "mail must not poll")
  return env
end

local function take(...)
  local expected = table.concat({...}, "\0")
  for i, request in ipairs(queue) do
    if table.concat(request.args, "\0") == expected then
      table.remove(queue, i)
      return function(data, timedOut)
        request.done({ exitCode = 0, stdout = copy(data), timedOut = timedOut })
      end
    end
  end
  error("missing command: " .. table.concat({...}, " "))
end

local function find(kind, key, value, node)
  node = node or tree
  if node.kind == kind and (not key or node[key] == value) then return node end
  for _, child in ipairs(node.children or {}) do
    local match = find(kind, key, value, child)
    if match then return match end
  end
end

local function click(glyph)
  local button = assert(find("button", "glyph", glyph), glyph)
  assert(button.enabled ~= false)
  button.onClick()
end

local clock = 1000
local service = load("service", { os = { time = function() return clock end } })
local widget = load("widget", { barWidget = {
  render = function(t) bar = t end, isVertical = function() return true end,
  setTooltip = function() end,
} })
inbox = load("panel", { panel = {
  render = function(t) tree = t end,
  close = function() inbox.onClose(); tree = nil end,
} })

local function message(account, id, title, unread)
  return {
    account = account, id = id, unread = unread, starred = false, stamp = tonumber(id) or 0,
    from = "example", subject = title, date = "10:30",
  }
end
local function work(unread, rows, delta)
  return { name = "work", unread = unread, validity = "4242", messages = rows, delta = delta }
end
local home = { name = "home", unread = 1, messages = { message("home", "42", "home subject", true) } }
local first = message("work", "42", "test subject", true)
local initial = { accounts = { home, work(1, { first, message("work", "41", "older", false) }) } }
local function row(title)
  return find("column", "tooltip", title)
end
local function preview(m)
  assert(row(m.subject)).onClick()
  return take("mail-panel", "read", m.account, m.id)
end

-- A cold open joins the in-flight sync. A burst of refreshes queues just one more.
widget.onClick()
for _ = 1, 10 do service.onIpc("refresh") end
assert(#queue == 1)
take("mail-panel", "sync")({ accounts = { { name = "home", error = true } } })
assert(find("label", "text", "?", bar))
take("mail-panel", "sync")(initial)
assert(find("label", "text", "2", bar))
assert(not values.counts.accounts[1].messages)
click("close")
widget.onRightClick()
take("ghostty", "-e", "mail-action", "compose")

-- Reopening, switching accounts and filtering are all local.
for _ = 1, 3 do
  widget.onClick()
  assert(row("home subject") and row("test subject"))
  find("select").onChange("2")
  assert(row("older") and not row("home subject"))
  find("segmented").onChange("1")
  assert(row("test subject") and not row("older"))
  click("close")
end
assert(#queue == 0)

-- After expiry, show the cached rows even while the refresh is outstanding.
clock += 301
widget.onClick()
assert(row("test subject"))
local refresh = take("mail-panel", "sync")
click("close")
widget.onClick()
assert(#queue == 0 and row("test subject"))
refresh(initial)

-- A slow or timed-out unread search cannot hold the inbox open in sync mode.
local recent = message("work", "52", "recent", false)
local more = { accounts = { work(1, { recent }) } }
click("refresh")
take("mail-panel", "sync")(more)
assert(row("recent") and not values.inbox.loading and find("button", "glyph", "refresh").enabled)
find("segmented").onChange("1")
assert(find("label", "text", "正在查找未读邮件…"))
take("mail-panel", "list", "unread", "work")(nil, true)
assert(find("label", "text", "同步不完整 · work"))
find("segmented").onChange("0")
assert(row("recent") and not find("label", "text", "同步不完整 · work"))
click("refresh")
take("mail-panel", "sync")(more)
take("mail-panel", "list", "unread", "work")({ messages = { first }, failed = {} })
assert(row("recent") and row("test subject"))
click("refresh")
take("mail-panel", "sync")(more)
local oldSearch = take("mail-panel", "list", "unread", "work")
click("refresh")
take("mail-panel", "sync")(initial)
oldSearch({ messages = { message("work", "29", "obsolete", true) }, failed = {} })
assert(not row("obsolete") and #queue == 0)

-- A new UID is merged into the right account, even with the panel closed.
click("close")
service.onIpc("added", "work 43")
for _ = 1, 3 do service.onIpc("added", "work 44") end
local second = message("work", "43", "second", true)
take("mail-panel", "sync", "work", "4242", "43")({ accounts = { work(2, { second }, true) } })
local third = message("work", "44", "third", true)
take("mail-panel", "sync", "work", "4242", "44")({ accounts = { work(3, { third }, true) } })
widget.onClick()
assert(row("third") and row("second") and row("test subject") and row("home subject"))
service.onIpc("added", "work 44")
assert(#queue == 0 and find("label", "text", "4", bar))

-- A preview keeps its body while flags change. The IDLE echo of a local
-- change must neither decrement twice nor affect the other account's UID 42.
preview(first)({ text = "preview" })
service.onIpc("star", "work 42")
assert(find("label", "text", "preview") and find("button", "glyph", "star-filled"))
assert(find("button", "key", "toggle-seen")).onClick()
take("mail-panel", "seen", "work", "42")({ ok = true })
service.onIpc("seen", "work 42")
assert(#queue == 0 and find("label", "text", "3", bar))
assert(values.inbox.accounts[1].messages[1].unread)
click("trash")
assert(#queue == 0)
assert(find("button", "key", "confirm-trash")).onClick()
take("mail-panel", "trash", "work", "42")({ ok = true })
assert(not row("test subject") and row("home subject"))
take("mail-panel", "sync", "work")({ accounts = { work(2, { third, second }) } })

-- Network failure keeps the last good headers, with an explicit warning.
service.onIpc("changed", "work")
take("mail-panel", "sync", "work")({ accounts = { { name = "work", error = true } } })
assert(row("third") and find("label", "text", "?", bar))
assert(find("label", "text", "同步不完整 · work"))
click("refresh")
take("mail-panel", "sync")(initial)
assert(row("test subject") and not row("third"))

-- A flag arriving during a sync cannot be undone by its older result.
service.onIpc("changed", "work")
service.onIpc("seen", "work 42")
take("mail-panel", "sync", "work")({ accounts = { initial.accounts[2] } })
assert(find("label", "text", "1", bar))
local seen = message("work", "42", "test subject", false)
take("mail-panel", "sync", "work")({ accounts = { work(0, { seen }) } })
assert(#queue == 0)

-- UID reuse must invalidate an in-flight preview of the old mailbox.
local stale = preview(first)
service.onIpc("changed", "work")
local replacement = work(1, { message("work", "42", "replacement", true) })
replacement.validity = "4243"
take("mail-panel", "sync", "work")({ accounts = { replacement } })
stale({ text = "old body" })
assert(row("replacement") and not find("label", "text", "old body"))
click("close")

-- Keep identifiers as separate arguments, even when they contain shell syntax.
local odd = message("work & study", "42; echo", "special", true)
widget.onMiddleClick()
take("mail-panel", "sync")({ accounts = { { name = odd.account, unread = 1, messages = { odd } } } })
for glyph, action in pairs({ paperclip = "attachments", ["arrow-back-up"] = "reply" }) do
  widget.onClick()
  preview(odd)({ text = "preview", attachments = 1 })
  click(glyph)
  take("ghostty", "-e", "mail-action", action, odd.account, odd.id)
  assert(not tree and #queue == 0)
end
widget.onClick()
local late = preview(odd)
click("close")
late({ text = "late" })
service.onResume()
take("mail-panel", "sync")(initial)
assert(not tree and #queue == 0)
