-- Only the loopback controller receives requests. Names from a profile are
-- data, never shell commands or unescaped URL components.
local base = "http://127.0.0.1:9091"
local encode = noctalia.string.urlEncode
local api = {}

local function request(method, path, body, done)
  local req = { method = method, url = base .. path }
  if body then
    req.headers = { "Content-Type: application/json" }
    req.body = noctalia.json.encode(body)
  end
  local started = noctalia.http(req, function(res)
    if not res.ok or res.status < 200 or res.status >= 300 then
      done(nil, res.status)
    elseif method ~= "GET" then
      done(true) -- PATCH and PUT normally return 204.
    else
      local result = noctalia.json.decode(res.body or "")
      done(type(result) == "table" and result or nil, res.status)
    end
  end)
  if not started then done(nil, 0) end
end

function api.status(done)
  request("GET", "/configs", nil, function(cfg)
    if cfg and type(cfg.tun) == "table" and type(cfg.tun.enable) == "boolean" then
      done({ tun = cfg.tun.enable, mode = type(cfg.mode) == "string" and cfg.mode:lower() or "" })
    else
      done(nil)
    end
  end)
end

function api.configure(changes, done)
  request("PATCH", "/configs", changes, done)
end

function api.disableRule(index, disabled, done)
  request("PATCH", "/rules/disable", { [tostring(index)] = disabled }, done)
end

function api.rules(query, offset, limit, done)
  -- Keep the full multi-megabyte /rules response outside the UI VM.
  local args = { "nu", "--no-config-file", noctalia.pluginDir() .. "/rules.nu",
    base .. "/rules", "q=" .. query, tostring(offset), tostring(limit) }
  local started = noctalia.runAsync(args, function(result)
    local data = result.exitCode == 0 and not result.timedOut and not result.stdoutTruncated
      and noctalia.json.decode(result.stdout or "")
    done(type(data) == "table" and type(data.rows) == "table" and type(data.total) == "number" and data or nil)
  end, 8000)
  if not started then done(nil) end
end

function api.proxies(done)
  request("GET", "/proxies", nil, function(result)
    done(result and type(result.proxies) == "table" and result.proxies or nil)
  end)
end

-- A bare dot segment can be normalized away even in an encoded URL.
local function validName(name)
  return type(name) == "string" and name ~= "" and name ~= "." and name ~= ".."
end

function api.select(group, name, done)
  if not validName(group) then done(nil); return end
  request("PUT", "/proxies/" .. encode(group), { name = name }, done)
end

function api.delay(name, wholeGroup, done)
  if not validName(name) then done(nil); return end
  local path = (wholeGroup and "/group/" or "/proxies/") .. encode(name)
  request("GET", path .. "/delay?timeout=5000&url=" .. encode("https://www.gstatic.com/generate_204"), nil, done)
end

function api.traffic(sample, closed)
  return noctalia.httpStream({ url = base .. "/traffic" }, function(line)
    local data = noctalia.json.decode(line)
    if type(data) == "table" and type(data.down) == "number" and type(data.up) == "number" then
      sample(data.down, data.up)
    end
  end, closed)
end

function api.connections(done)
  request("GET", "/connections", nil, function(result)
    if result and result.connections == nil then done({}); return end
    done(result and type(result.connections) == "table" and result.connections or nil)
  end)
end

function api.disconnect(id, done)
  -- The collection endpoint would close *all* connections.
  if type(id) ~= "string" or not id:match("^[%w%-]+$") then done(nil); return end
  request("DELETE", "/connections/" .. id, nil, done)
end

function api.logs(receive, closed)
  return noctalia.httpStream({ url = base .. "/logs?level=info" }, function(line)
    local event = noctalia.json.decode(line)
    if type(event) == "table" and type(event.payload) == "string" then
      receive(event.type, event.payload)
    end
  end, closed)
end

return api
