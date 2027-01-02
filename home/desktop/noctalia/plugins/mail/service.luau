local api = require("./api.luau")
-- Only the service owns the index. Noctalia keeps it in memory, including
-- while the panel is closed. Body text never travels through shared state.
local accounts = {}
local running, full, lastSync, failed
local pending = {}

local function find(name)
  for i, account in ipairs(accounts) do
    if account.name == name then return account, i end
  end
end

local function publish()
  local counts = {}
  for i, a in ipairs(accounts) do
    counts[i] = { name = a.name, unread = a.unread, error = a.error }
  end
  noctalia.state.set("counts", { accounts = counts, failed = failed })
  noctalia.state.set("inbox", {
    accounts = accounts, failed = failed, loading = running ~= nil,
  })
end

-- Bound the union of two independent pages. Older unread mail can be
-- outside the newest 20, and a repeated delivery must not duplicate a UID.
local function merge(old, fresh)
  local rows, seen = {}, {}
  for _, group in ipairs({ fresh, old }) do
    for _, m in ipairs(group) do
      if not seen[m.id] then
        seen[m.id] = true
        table.insert(rows, m)
      end
    end
  end
  table.sort(rows, api.newer)
  local result, unread = {}, 0
  for i, m in ipairs(rows) do
    if m.unread then unread += 1 end
    if i <= 20 or (m.unread and unread <= 20) then table.insert(result, m) end
  end
  return result
end

-- A slow unread search must never block the inbox or its refresh button.
local function fillUnread(a)
  if a.stale or a.unreadLoading or not a.messages then return end
  local visible = 0
  for _, m in ipairs(a.messages) do if m.unread then visible += 1 end end
  if visible >= math.min(20, a.unread or 20) then return end
  a.unreadLoading, a.unreadIncomplete = true, nil
  api.run({ "list", "unread", a.name }, function(data)
    -- A newer snapshot or move supersedes this query. Local flags win
    -- over older results for UIDs already present in the index.
    if find(a.name) ~= a or not a.unreadLoading then return end
    a.unreadLoading = nil
    if data and data.messages and data.failed and #data.failed == 0 then
      a.messages = merge(data.messages, a.messages)
    else
      a.unreadIncomplete = true
    end
    publish()
  end, 12000)
end

local function accept(a)
  local old = find(a.name)
  if a.validity == "" then a.validity = nil end
  if not a.messages then
    a.stale = true
    if old and (not a.validity or a.validity == old.validity) then
      a.messages, a.validity = old.messages, old.validity
    end
  elseif a.delta then
    a.messages = merge(old.messages, a.messages)
  end
  return a
end

-- A full refresh supersedes individual account requests. Batch arrivals
-- during a read and reconcile changes that raced an older snapshot.
local function drain()
  if running then return end
  local name, additions = next(pending)
  local args = { "sync" }
  if full then
    full, pending, name = false, {}, nil
  elseif name then
    pending[name] = nil
    table.insert(args, name)
    local a = find(name)
    if additions ~= true and a and a.messages and a.validity and not a.stale then
      -- A preceding snapshot may already include the queued arrivals.
      for _, m in ipairs(a.messages) do
        local i = table.find(additions, m.id)
        if i then table.remove(additions, i) end
      end
      if #additions == 0 then drain(); return end
      table.insert(args, a.validity)
      table.insert(args, table.concat(additions, ","))
    end
  else
    return
  end
  running = name or true
  publish()
  api.run(args, function(data)
    running = nil
    local batch = data and data.accounts
    if not name then
      failed = not batch
      if batch then
        local updated = {}
        for i, a in ipairs(batch) do
          updated[i] = (pending[a.name] == true and find(a.name)) or accept(a)
        end
        accounts, lastSync = updated, os.time()
        for _, a in ipairs(accounts) do
          if pending[a.name] ~= true then fillUnread(a) end
        end
      end
    elseif pending[name] ~= true then
      local old, index = find(name)
      if batch and batch[1] and batch[1].name == name and index then
        accounts[index] = accept(batch[1])
        fillUnread(accounts[index])
      elseif batch and #batch == 0 then
        full = true -- removed or renamed account
      elseif old then
        old.stale, old.error = true, true
      end
    end
    publish()
    drain()
  end)
end

local function refresh(name, uid)
  if not name or not find(name) then
    full = true
  elseif uid and pending[name] ~= true then
    local ids = pending[name] or {}
    if not table.find(ids, uid) then table.insert(ids, uid) end
    pending[name] = #ids > 20 or ids
  else
    pending[name] = true
  end
  drain()
end

local function changed(action, name, id)
  local a = find(name)
  if not a or not a.messages then refresh(name); return end
  local removal = action == "archive" or action == "trash"
  for i, m in ipairs(a.messages) do
    if m.id == id then
      -- Both the local action and its IDLE echo may report the same flag.
      local wasUnread = m.unread
      if action == "seen" or action == "unseen" then m.unread = action == "unseen" end
      if action == "star" or action == "unstar" then m.starred = action == "star" end
      if removal then
        a.unreadLoading = nil
        table.remove(a.messages, i)
      end
      local unread = not removal and m.unread
      if a.unread and wasUnread ~= unread then
        a.unread = math.max(0, a.unread + (unread and 1 or -1))
      end
      if removal or running == true or running == name then
        refresh(name)
      elseif wasUnread ~= unread then
        fillUnread(a)
      end
      publish()
      return
    end
  end
  refresh(name)
end

function onIpc(event, payload)
  if event == "refresh" then refresh(); return end
  if event == "changed" then refresh(payload); return end
  local name, uid = (payload or ""):match("^(%S+) (%d+)$")
  if not name then return end
  if event == "added" then
    refresh(name, uid)
  elseif event == "seen" or event == "unseen" or event == "star" or event == "unstar" then
    changed(event, name, uid)
  end
end

function onResume()
  refresh()
end

noctalia.state.watch("mailAction", function(change)
  changed(change.action, change.account, change.id)
end)
noctalia.state.watch("refreshInbox", function() refresh() end)
noctalia.state.watch("openedInbox", function()
  -- Catch missed events on demand, without a periodic timer.
  if not running and (failed or not lastSync or os.time() - lastSync >= 300) then refresh() end
end)
refresh()
