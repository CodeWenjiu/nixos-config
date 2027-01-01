-- The eyes show the routing mode. A filled face means TUN is enabled.
local indicator = { labels = { rule = "规则", direct = "直连", global = "全局" } }

function indicator.path(cfg)
  if not cfg then return "icons/unavailable.svg" end
  local face = indicator.labels[cfg.mode] and cfg.mode or "unknown"
  return "icons/" .. face .. (cfg.tun and "-on.svg" or "-off.svg")
end

return indicator
