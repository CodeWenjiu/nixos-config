-- ClashTUI 0.3.1 saves its database even after `profile list`. Read only the
-- names and selection here. All writes still go through its profile commands.
local list = { "nu", "--no-config-file", "-c", [[
try {
  let config = ($env.XDG_CONFIG_HOME? | default ($env.HOME | path join ".config"))
  let dir = ($env.CLASHTUI_CONFIG_DIR? | default ($config | path join clashtui))
  let db = (open --raw ($dir | path join clashtui.db) | from yaml --ignore-tags)
  if $db.core_type != "mihomo" { exit 1 }
  { names: ($db.mihomo.profiles | columns | sort), current: ($db.mihomo.cur_profile? | default "") } | to json -r
} catch { exit 1 }
]] }

local profiles = {}
local redraw, changed
local names, current = {}, ""
local reading, writing
local notice, failed

-- ClashTUI derives cache paths from these names, including during --all.
local function safeName(name)
  return type(name) == "string" and name ~= "" and name ~= "." and name ~= ".."
    and not name:find("[/\\%c?=]")
end

local function canUpdateAll()
  for _, name in ipairs(names) do
    if not safeName(name) then return false end
  end
  return #names > 0
end

local function refresh(message, isError)
  if not redraw or reading or writing then return end
  local request = {}
  reading = request
  redraw()
  local function finish(result)
    if reading ~= request then return end
    reading = nil
    local data = result.exitCode == 0 and not result.timedOut and not result.stdoutTruncated
      and noctalia.json.decode(result.stdout or "")
    if type(data) == "table" and type(data.names) == "table" then
      names, current = data.names, data.current
      notice, failed = message, isError
    else
      names, current = {}, ""
      notice, failed = "无法读取订阅，请检查 ClashTUI 配置", true
    end
    redraw()
  end
  if not noctalia.runAsync(list, finish, 5000) then finish({ exitCode = -1 }) end
end

-- ClashTUI 0.3.1 exposes add/edit/delete only in its interactive Files tab.
-- The terminal command is constant, so subscription URLs stay out of argv.
local function manage()
  if not redraw or reading or writing then return end
  if noctalia.runInTerminal("clashtui") then
    panel.close()
  else
    notice, failed = "无法打开终端，请手动运行 clashtui", true
    redraw()
  end
end

local function apply(action, name)
  if not redraw or reading or writing then return end
  if name then
    if not safeName(name) or not table.find(names, name) then return end
  elseif not canUpdateAll() then return end
  local onChanged = changed
  local selecting = action == "select"
  local args = { "clashtui", "profile", action, name and "--name=" .. name or "--all" }
  writing = selecting and "正在应用订阅…" or (name and "正在更新订阅…" or "正在更新全部订阅…")
  redraw()
  local function finish(result)
    writing = nil
    -- Individual update failures are printed on stderr even with exit code 0.
    local ok = result.exitCode == 0 and not result.timedOut and not result.stderrTruncated
      and not (result.stderr or ""):find("%S")
    if ok then
      -- The user may have returned to the node list during the update.
      onChanged()
      refresh(selecting and "已应用订阅" or "订阅已更新")
    else
      refresh(result.timedOut and "操作超时，请检查 ClashTUI"
        or (selecting and "应用失败，请检查 ClashTUI")
        or (name and "更新失败，请检查 ClashTUI" or "部分订阅可能更新失败，请检查 ClashTUI"), true)
    end
  end
  if not noctalia.runAsync(args, finish, 60000) then finish({ exitCode = -1 }) end
end

function profiles.open(render, onChanged)
  redraw, changed = render, onChanged
  refresh()
end

function profiles.close()
  -- Ignore late reads, but keep writes serialized across tab changes.
  redraw, changed, reading = nil, nil, nil
end

function profiles.view()
  local busy = reading ~= nil or writing ~= nil
  local rows = {}
  for i, name in ipairs(names) do
    local selected = name == current
    local safe = safeName(name)
    table.insert(rows, ui.row({
      key = "profile-" .. i, gap = 8, paddingH = 10, paddingV = 6, align = "center",
      fill = selected and "primary/0.12" or "surface_container", radius = 10,
    }, {
      ui.label({ text = safe and name or "请在 ClashTUI 中管理此项", flexGrow = 1, width = 0, maxLines = 1,
        fontSize = 14, color = selected and "primary" or "on_surface" }),
      ui.button({ text = "更新", variant = "ghost", controlSize = "sm",
        enabled = safe and not busy, onClick = function() apply("update", name) end }),
      ui.button({ text = selected and "已选" or "应用", variant = "ghost", controlSize = "sm",
        enabled = safe and not busy and not selected, onClick = function() apply("select", name) end }),
    }))
  end
  local status = writing or (reading and "正在读取订阅…") or notice
  return ui.column({ key = "profiles", flexGrow = 1, gap = 10 }, {
    ui.row({ align = "center", gap = 6 }, {
      ui.label({ text = "订阅 · " .. #names, flexGrow = 1, fontWeight = "bold", fontSize = 14 }),
      ui.button({ glyph = "refresh", tooltip = "刷新列表", controlSize = "sm", variant = "ghost",
        enabled = not busy, onClick = function() refresh() end }),
      ui.button({ text = "管理订阅", tooltip = "打开 ClashTUI。按 2 再按 i 导入，同名新地址会覆盖原订阅", controlSize = "sm",
        variant = "ghost", enabled = not busy, onClick = manage }),
      ui.button({ text = "全部更新", controlSize = "sm", variant = "secondary",
        enabled = not busy and canUpdateAll(), onClick = function() apply("update") end }),
    }),
    ui.scroll({ flexGrow = 1, gap = 6 }, rows),
    ui.label({ text = status or (#names == 0 and "暂无订阅，点击「管理订阅」后按 2 再按 i 导入"
        or "ClashTUI 按 2 进入订阅，i 导入，dd 删除（需确认）"),
      fontSize = 12, color = not busy and failed and "error" or "on_surface_variant" }),
  })
end

return profiles
