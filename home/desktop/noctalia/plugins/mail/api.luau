local api = {}

-- Display dates omit the year. Sort by the instant and disambiguate IDs
-- belonging to different accounts, including messages with no Date header.
function api.newer(a, b)
  local left, right = a.stamp or 0, b.stamp or 0
  if left ~= right then return left > right end
  if a.account ~= b.account then return a.account < b.account end
  local x, y = tonumber(a.id) or -1, tonumber(b.id) or -1
  if x ~= y then return x > y end
  return a.id > b.id
end

-- Pass account names and mailbox IDs as distinct arguments. Never print
-- process output or interpolate message data into a command.
function api.run(args, done, timeoutMs)
  table.insert(args, 1, "mail-panel")
  local started = noctalia.runAsync(args, function(result)
    local data = result.exitCode == 0 and not result.timedOut and not result.stdoutTruncated
      and noctalia.json.decode(result.stdout or "")
    done(type(data) == "table" and data or nil)
  end, timeoutMs or 30000)
  if not started then done(nil) end
end

function api.terminal(action, account, id)
  local args = { "ghostty", "-e", "mail-action", action }
  if account then table.insert(args, account) end
  if id then table.insert(args, id) end
  return noctalia.runAsync(args)
end

-- Partial counts must never look like an empty inbox.
function api.total(state)
  if not state or state.failed then return nil end
  local total = 0
  for _, account in ipairs(state.accounts) do
    if account.error or type(account.unread) ~= "number" then return nil end
    total = total + account.unread
  end
  return total
end

return api
