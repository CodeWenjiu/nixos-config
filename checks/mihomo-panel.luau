-- Exercise the real UI callbacks with an in-memory controller. Identity
-- encoding lets the fake transport inspect the exact PATCH/PUT payload.
local tree, command, applied, deleted
local streams, modules = {}, {}
local cfg = { mode = "rule", tun = { enable = true } }
local group = { type = "Selector", all = { "东京 01", "香港 02" }, now = "东京 01" }
local proxies = { ["A/B"] = group, GLOBAL = { type = "Selector", all = { "DIRECT" } } }
local offline, defer, stale, refuse
local base = "http://127.0.0.1:9091"
local endpointReads, ruleWrites, serviceWrites = 0, 0, 0
local watchers = {}
local rule = { index = 6, type = "Domain", payload = "example.org", proxy = "DIRECT", disabled = false, managed = false }
local protected = { index = 0, type = "Domain", payload = "api.noctalia.dev", proxy = "DIRECT",
  disabled = false, managed = true }

function require(path)
  if not modules[path] then modules[path] = assert(loadstring(sources[path], path))() end
  return modules[path]
end

local function http(req, done)
  local route = req.method .. " " .. req.url:sub(#base + 1)
  assert(req.url:sub(1, #base) == base)
  local body
  if route == "GET /configs" then
    endpointReads = endpointReads + 1
    if defer then stale = done; defer = false; return true end
    if offline then done({ ok = false, status = 0 }); return true end
    body = cfg
  elseif route == "PATCH /configs" then
    if not refuse then
      for k, v in pairs(req.body) do cfg[k] = v end
    end
  elseif route == "GET /proxies" then
    body = { proxies = proxies }
  elseif route == "PATCH /rules/disable" then
    assert(req.body["6"] == not rule.disabled and not req.body["0"])
    rule.disabled = req.body["6"]
    ruleWrites = ruleWrites + 1
  elseif route == "PUT /proxies/A%2FB" then
    group.now = req.body.name
  elseif route:find("GET /group/A%2FB/delay?", 1, true) == 1 then
    body = { [group.now] = 42 }
  elseif route:find("GET /proxies/", 1, true) == 1 then
    done({ ok = true, status = 503 })
    return true
  elseif route == "GET /connections" then
    body = { connections = deleted and {} or { { id = "ab-12", metadata = { host = "example.org" } } } }
  elseif route == "DELETE /connections/ab-12" then
    assert(not deleted)
    deleted = true
  else
    error("unexpected request " .. route)
  end
  done({ ok = true, status = body and 200 or 204, body = body })
  return true
end

local function identity(value) return value end
noctalia = {
  http = http, json = { encode = identity, decode = identity },
  pluginDir = function() return "/plugin" end,
  state = {
    set = function(key, value)
      if watchers[key] then watchers[key](value) end
    end,
    watch = function(key, fn)
      assert(not watchers[key])
      watchers[key] = fn
    end,
  },
  string = { urlEncode = function(name) return (name:gsub("/", "%%2F")) end },
  httpStream = function(req, receive)
    assert(not streams[req.url])
    streams[req.url] = receive
    return { stop = function() streams[req.url] = nil end }
  end,
  runAsync = function(args, done)
    if args[1] == "nu" and args[3] == "/plugin/rules.nu" then
      assert(args[4] == base .. "/rules" and args[5] == "q=" and args[6] == "0")
      done({ exitCode = 0, stdout = { total = 2, rows = { protected, table.clone(rule) } } })
    elseif args[1] == "nu" then
      done({ exitCode = 0, stdout = { names = { "A", "B & C" }, current = "A" } })
    elseif args[1] == "/run/current-system/sw/bin/systemctl" then
      assert(args[2] == "is-active" and args[3] == "mihomo")
      done(offline and { exitCode = 3, stdout = "inactive\n" } or { exitCode = 0, stdout = "active\n" })
    elseif args[1] == "/run/wrappers/bin/sudo" then
      assert(table.concat(args, " ") == "/run/wrappers/bin/sudo -n /run/current-system/sw/bin/systemctl restart mihomo")
      serviceWrites = serviceWrites + 1
      done({ exitCode = 0 })
    else
      command = args
      applied = done
    end
    return true
  end,
}
panel = { render = function(t) tree = t end, setWantsSecondTicks = identity }
ui = setmetatable({}, { __index = function(_, kind)
  return function(props, children)
    props.kind, props.children = kind, children
    return props
  end
end })

local function find(kind, text, node)
  node = node or tree
  if node.kind == kind and (not text or node.text == text) then return node end
  for _, child in ipairs(node.children or {}) do
    local match = find(kind, text, child)
    if match then return match end
  end
end
local function click(text) assert(find("button", text), text).onClick() end
local function tick()
  -- The panel still updates visible node, connection and log data.
  local reads = endpointReads
  for _ = 1, 15 do update() end
  assert(endpointReads == reads, "routing must not be polled")
end

local barImage
barWidget = {
  setImage = function(path, _, size) assert(size == 14); barImage = path end,
  setTooltip = identity,
}
require("./widget.luau")
assert(update == nil and endpointReads == 1 and barImage == "icons/rule-on.svg")
onIpc("other")
onHover(false)
assert(endpointReads == 1)
onHover(true)
assert(endpointReads == 2)
defer = true
onIpc("refresh")
cfg.mode = "direct"
onIpc("refresh")
stale({ ok = true, status = 200, body = { mode = "rule", tun = cfg.tun } })
assert(endpointReads == 4 and barImage == "icons/direct-on.svg")
cfg.mode = "rule"

require("./panel.luau")
onOpen()
assert(find("image").path == "icons/rule-on.svg")
assert(streams[base .. "/traffic"])
local first = find("scroll")
streams[base .. "/traffic"]({ up = 100, down = 2077 })
assert(first == find("scroll") and find("label", "100 B/s"))
tick()
defer = true
for _, button in ipairs(tree.children[1].children) do
  if button.glyph == "refresh" then button.onClick(); break end
end
find("segmented").onChange("1", "global")
stale({ ok = true, status = 200, body = { mode = "rule", tun = cfg.tun } })
assert(find("segmented").selectedIndex == 1 and find("select").selectedIndex == 1)
assert(find("image").path == "icons/global-on.svg" and barImage == find("image").path)
find("segmented").onChange("0", "rule")
find("toggle").onChange("false")
assert(cfg.tun.enable == false and cfg.mode == "rule")
assert(find("image").path == "icons/rule-off.svg")
refuse = true
find("toggle").onChange("true")
assert(not find("toggle").checked and find("label", "设置未生效，请重试"))
refuse = false
find("input").onChange("香港")
assert(not find("button", "东京 01"))
click("香港 02")
assert(group.now == "香港 02")
click("整组测速")
assert(find("button", "42 ms"))
click("42 ms")
assert(find("button", "失败"))

click("订阅")
click("应用")
assert(#command == 4 and command[1] == "clashtui" and command[4] == "--name=B & C")
click("节点")
applied({ exitCode = 0 })
assert(not find("button", "失败") and find("button", "东京 01"))
click("订阅")
click("更新")
assert(table.concat(command, " ") == "clashtui profile update --name=A")
applied({ exitCode = 0 })
click("全部更新")
assert(table.concat(command, " ") == "clashtui profile update --all")
applied({ exitCode = 0 })
click("规则")
assert(find("label", "系统管理"))
click("禁用")
assert(ruleWrites == 0)
rule.payload = "new.example.org"
click("确认")
assert(ruleWrites == 0 and find("label", "规则已变化，请重新选择"))
click("禁用")
click("确认")
assert(rule.disabled and ruleWrites == 1)
click("启用")
click("确认")
assert(not rule.disabled and ruleWrites == 2)
for _, button in ipairs(tree.children[1].children) do
  if button.glyph == "power" then button.onClick(); break end
end
offline = true
onIpc("refresh")
assert(find("button", "启动").enabled and not find("button", "停止").enabled)
offline = false
onIpc("refresh")
assert(not find("button", "启动").enabled and find("button", "停止").enabled)
click("停止")
click("取消")
click("重启")
assert(serviceWrites == 0)
click("确认重启")
assert(serviceWrites == 1)
click("连接")
click("断开")
assert(not deleted)
click("取消")
assert(not deleted)
click("断开")
click("确认")
assert(deleted and not find("button", "断开"))
require("./api.luau").disconnect("", function(ok) assert(not ok) end)

click("日志")
local logs = base .. "/logs?level=info"
for i = 1, 81 do streams[logs]({ type = "info", payload = "entry " .. i }) end
update()
assert(not find("label", "entry 1") and find("label", "entry 81"))
click("节点")
assert(not streams[logs])
local reads = endpointReads
offline = true
onIpc("refresh")
assert(not next(streams) and not find("toggle").enabled)
assert(find("image").path == "icons/unavailable.svg" and barImage == find("image").path)
offline = false
onIpc("refresh")
assert(streams[base .. "/traffic"] and find("toggle").enabled)
assert(endpointReads == reads + 2, "panel must reuse the bar's status")
click("日志")
onClose()
assert(not next(streams))
tick()

-- Closing before the controller confirms a switch cannot strand a stale icon.
onOpen()
defer = true
find("toggle").onChange("true")
onClose()
assert(barImage == "icons/rule-on.svg")
stale({ ok = false })
assert(barImage == "icons/rule-on.svg")
cfg.mode = "new-mode"
onIpc("refresh")
assert(barImage == "icons/unknown-on.svg" and not next(streams))
tick()
