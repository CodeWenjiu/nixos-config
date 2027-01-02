local api = require("./api.luau")
local indicator = require("./indicator.luau")
local SIZE = 14
local request = 0

local function paint(cfg)
  barWidget.setImage(indicator.path(cfg), false, SIZE)
  if not cfg then
    barWidget.setTooltip("无法连接 Mihomo，左键打开面板")
    return
  end

  barWidget.setTooltip({
    { "TUN", cfg.tun and "已开启" or "已关闭" },
    { "路由", indicator.labels[cfg.mode] or "未知" },
    { "左键", "打开代理面板" },
    { "右键", "切换 TUN" },
    { "中键", "切换规则 / 直连" },
  })
end

local function refresh()
  request = request + 1
  local current = request
  api.status(function(cfg)
    if current ~= request then return end
    paint(cfg)
    noctalia.state.set("barRouting", cfg or false)
  end)
end

-- Share completed reads in both directions. Receiving a snapshot never
-- starts another request, even when both entries are visible.
noctalia.state.watch("routing", function(cfg)
  request = request + 1
  paint(cfg)
end)
noctalia.state.watch("refresh", refresh)

function onIpc(event)
  if event == "refresh" then refresh() end
end

-- Pick up runtime changes made by clients that don't signal Noctalia.
function onHover(inside)
  if inside then refresh() end
end

function onClick()
  noctalia.togglePanel("wenjiu/mihomo-status:control")
end

-- The same scripts handle Niri shortcuts and signal us after the write.
function onRightClick()
  noctalia.runAsync({ "mihomo-tun-toggle" })
end

function onMiddleClick()
  noctalia.runAsync({ "mihomo-proxy-toggle" })
end

refresh()
