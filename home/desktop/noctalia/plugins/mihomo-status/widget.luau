-- One square icon fits both orientations of the 36px bar. The shield's
-- fill shows TUN, while the symbol inside shows Mihomo's routing mode.
local API = "http://127.0.0.1:9091/configs"
local SIZE = 20
local modes = { rule = "规则", direct = "直连", global = "全局" }
local request = 0

noctalia.setUpdateInterval(3000)

local function unavailable()
  barWidget.setImage("icons/unavailable.svg", false, SIZE)
  barWidget.setTooltip("无法读取 Mihomo 状态")
end

local function paint(cfg)
  if type(cfg) ~= "table" or type(cfg.tun) ~= "table" or type(cfg.tun.enable) ~= "boolean" then
    unavailable()
    return
  end

  local mode = type(cfg.mode) == "string" and cfg.mode:lower() or ""
  local tun = cfg.tun.enable
  local icon = modes[mode] and mode or "unknown"
  barWidget.setImage("icons/" .. icon .. (tun and "-on.svg" or "-off.svg"), false, SIZE)
  barWidget.setTooltip({
    { "TUN", tun and "已开启" or "已关闭" },
    { "路由", modes[mode] or "未知" },
    { "左键", "切换 TUN" },
    { "右键", "切换规则 / 直连" },
  })
end

local function refresh()
  -- A pending poll may finish after a click has already fetched the new state.
  request = request + 1
  local current = request
  local started = noctalia.http({ url = API }, function(res)
    if current ~= request then
      return
    end
    if res.ok and res.status == 200 then
      paint(noctalia.json.decode(res.body or ""))
    else
      unavailable()
    end
  end)
  if not started then
    unavailable()
  end
end

function update()
  refresh()
end

function onClick()
  noctalia.runAsync({ "mihomo-tun-toggle" }, refresh)
end

function onRightClick()
  noctalia.runAsync({ "mihomo-proxy-toggle" }, refresh)
end
