local iface = "org.freedesktop.UPower.PowerProfiles"
local path = "/org/freedesktop/UPower/PowerProfiles"
local icons = {performance="performance.svg", balanced="balanced.svg", ["power-saver"]="power-saver.svg"}
local names = {performance="Performance", balanced="Balanced", ["power-saver"]="Power Saver"}
local current, pending, deadline = nil, nil, 0
local generation = 0
local function draw()
    local status = pending and ("Switching to " .. names[pending] .. "…") or ("Power profile · " .. (names[current] or "Unknown"))
    -- Keep the same slot while UPower confirms a profile switch.
    local mark
    if pending or not icons[current] then
        mark = ui.glyph({
            name = if pending then "hourglass" else "alert-circle",
            color = if pending then "primary" else nil,
        })
    else
        mark = ui.image({path=icons[current], width=17, height=17, colorize=true})
    end
    barWidget.render(ui.row({
        width=17, height=17, gap=0, padding=0, align="center", justify="center",
    }, {mark}))
    barWidget.setTooltip(status .. "\nLeft click: Next  ·  Right click: Previous")
end
local function confirm(value)
    if not icons[value] then return end
    generation += 1
    current = value
    if current == pending then pending = nil end
    draw()
end
local function refresh()
    local n = generation
    noctalia.runAsync({"busctl","--system","get-property",iface,path,iface,"ActiveProfile"},function(r)
        if n ~= generation then return end
        if r.exitCode == 0 then confirm(r.stdout:match('"([%w%-]+)"'))
        else current = nil; draw() end
    end)
end
local function fail()
    pending = nil
    generation += 1
    draw()
    refresh()
    noctalia.notify("Power profile","Switch not confirmed. Checking the current profile again.",{})
end
local function selectMode(target)
    if pending or target == current then return end
    pending = target
    generation += 1
    local n = generation
    deadline = noctalia.nowMs() + 6000
    draw()
    local ok = noctalia.runAsync({"busctl","--system","set-property",iface,path,iface,"ActiveProfile","s",target},function(r)
        if pending == target and n == generation and r.exitCode ~= 0 then fail() end
    end)
    if not ok then fail() end
end
local modes = {"power-saver", "balanced", "performance"}
local function cycle(step)
    if pending then return end
    for i, mode in ipairs(modes) do
        if mode == current then
            selectMode(modes[(i - 1 + step) % #modes + 1])
            return
        end
    end
    refresh()
end
function onClick() cycle(1) end
function onRightClick() cycle(-1) end
function onIpc(event)
    if event == "left" then onClick() elseif event == "right" then onRightClick() end
end
function update()
    if pending then
        if noctalia.nowMs() >= deadline then fail()
        elseif noctalia.nowMs() > deadline - 4000 then refresh() end
    end
end
function onResume() refresh() end
noctalia.setUpdateInterval(500)
draw()
noctalia.runStream("exec gdbus monitor --system --dest "..iface.." --object-path "..path,function(line)
    local v = line:match("ActiveProfile'?:%s*<'([%w%-]+)'")
    if v then confirm(v) elseif line:find("ActiveProfile") or line:find("owned") then refresh() end
end)
refresh()
