local api = require("./api.luau")
local indicator = require("./indicator.luau")
local SIZE = 20
local request = 0
local panelStatusUntil = 0

noctalia.setUpdateInterval(3000)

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
  -- A pending poll may finish after a click has already fetched the new state.
  request = request + 1
  local current = request
  api.status(function(cfg)
    if current ~= request then
      return
    end
    paint(cfg)
  end)
end

-- While the panel is open it owns /configs. Expire the handoff if the
-- panel runtime is reloaded without a matching onClose.
noctalia.state.watch("routing", function(cfg)
  if cfg and cfg.closed then
    panelStatusUntil = 0
    return
  end
  panelStatusUntil = os.time() + 5
  request = request + 1
  paint(cfg)
end)

function update()
  if os.time() >= panelStatusUntil then refresh() end
end

function onClick()
  noctalia.togglePanel("wenjiu/mihomo-status:control")
end

function onRightClick()
  noctalia.runAsync({ "mihomo-tun-toggle" }, refresh)
end

function onMiddleClick()
  noctalia.runAsync({ "mihomo-proxy-toggle" }, refresh)
end
