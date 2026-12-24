-- Local Noctalia panel. No background service, state changes or network fetches.
local tabs = {
    {"calendar","Calendar","calendar-event"}, {"media","Media","music"},
    {"weather","Weather","cloud-sun"}, {"wallpapers","Wallpapers","photo"},
}
local months = {"January","February","March","April","May","June","July","August","September","October","November","December"}
local weekdays = {"Mon","Tue","Wed","Thu","Fri","Sat","Sun"}
local white, text, muted, quiet, line = "#f6f6f6", "#dedede", "#ababab", "#919191", "#282828"
local W, H = 476, 394
local rail, cell = 160, W/7
local render, selectPage, mediaView, weatherView, paperView
local page, hover, active = 1, "", false
local year, month, picked, lastTick, today
local function label(s,size,color,weight,limit,font)
    return ui.label({text=s, fontFamily=font or "Inter", fontSize=size, color=color or text,
        fontWeight=weight or "normal",maxWidth=limit,maxLines=1,baseline="textFixedHeight"})
end
local function icon(id,size,color)
    return ui.glyph({name=id,size=size,color=color or text})
end
local function space() return ui.spacer({flexGrow=1}) end
local function row(w,h,kids,gap)
    return ui.row({width=w,height=h,align="center",gap=gap or 0}, kids)
end
local function column(w,h,kids,gap)
    return ui.column({width=w,height=h,align="center",gap=gap or 0}, kids)
end
local function hoverKey(yes,key)
    if not active then return end
    if yes=="true" then hover=key elseif hover==key then hover="" else return end
    render()
end
local function button(key,w,h,kids,fn,tip,fill,rounding)
    return ui.row({key=key,width=w,height=h,align="center",justify="center",gap=7,
        fill=if hover==key then "#323232" else fill,radius=rounding or 9,
        onClick=fn,onHover=hoverKey,tooltip=tip},kids)
end
local function tool(key,glyph,tip,fn)
    return button(key,34,34,{icon(glyph,19,"#c2c2c2")},fn,tip)
end
local function heading(title,items)
    local kids={label(title,25,white,"semibold",312),space()}
    for _,item in ipairs(items or {}) do table.insert(kids,item) end
    return row(W,46,kids,5)
end
local function nav()
    local nodes={}
    for i,t in ipairs(tabs) do
        local chosen = page==i
        local key="nav-"..i
        table.insert(nodes,ui.row({
            key=key,width=rail,height=46,radius=12,align="center",gap=11,paddingH=14,
            fill=if chosen then "#2d2d2d" elseif hover==key then "#202020" else nil,
            onClick=function() selectPage(i) end,onHover=hoverKey,
        },{icon(t[3],19,if chosen then white else muted),
           label(t[2],16,if chosen then white else "#bdbdbd",if chosen then "semibold" else "medium")}))
    end
    table.insert(nodes,space())
    table.insert(nodes,ui.column({width=rail,paddingH=14,paddingV=5,gap=4},{
        label(noctalia.formatTime("{:%H:%M}"),25,"#c5c5c5","medium",130,"JetBrains Mono"),
        label(noctalia.formatTime("{:%a %d %b}"),14,"#999999"),
    }))
    return column(rail,H,nodes,6)
end

local function dateNow()
    local s=noctalia.formatTime("{:%Y-%m-%d}")
    return {year=tonumber(s:sub(1,4)),month=tonumber(s:sub(6,7)),day=tonumber(s:sub(9,10))}
end
local function civil(y,m,d)
    -- Keep arithmetic in UTC at noon, including dates crossing a month or DST boundary.
    return os.date("!*t",os.time({year=y,month=m,day=d,hour=12}))
end
local function resetMonth()
    today=dateNow()
    year,month,picked=today.year,today.month,nil
end
local function stepMonth(n)
    local t=civil(year,month+n,1)
    year,month,picked=t.year,t.month,nil
    render()
end
local function calendarView()
    local first=(civil(year,month,1).wday+5)%7
    local weeks=math.ceil((first+civil(year,month+1,0).day)/7)
    -- Keep the heading, weekday labels and outer frame fixed for 4–6 week months.
    local rowHeight=math.floor((H-100)/weeks)
    local tileHeight=math.min(rowHeight-5,cell-5)
    local title=ui.row({gap=8,align="center"},{
        label(months[month],25,white,"semibold"),label(tostring(year),25,"#a8a8a8","medium")})
    local header=row(W,46,{
        title,space(),
        button("today",62,30,{label("Today",14,text,"medium")},function() resetMonth(); render() end,nil,"#262626",10),
        tool("prev","chevron-left",nil,function() stepMonth(-1) end),
        tool("next","chevron-right",nil,function() stepMonth(1) end),
    },6)
    local names={}
    for i,s in ipairs(weekdays) do
        table.insert(names,ui.row({width=cell,height=30,align="center",justify="center"},{
            label(s,15,if i>5 then "#989898" else "#b2b2b2","medium")}))
    end
    local nodes={header,ui.box({height=13}),row(W,30,names),ui.box({height=11})}
    for y=0,weeks-1 do
        local cells={}
        for x=1,7 do
            local date=civil(year,month,y*7+x-first)
            local current=month==date.month
            local now=current and year==today.year and month==today.month and date.day==today.day
            local selected=current and picked==date.day
            local key="day-"..y.."-"..x
            local color=if now then "#141414" elseif selected or hover==key then white elseif not current then "#777777" elseif x>5 then "#bdbdbd" else text
            local fill=if now then "#efefef" elseif selected then "#454545" elseif hover==key then "#303030" else nil
            local function pick()
                year,month,picked=date.year,date.month,date.day
                render()
            end
            local disk=ui.row({width=38,height=38,align="center",justify="center",radius=19,fill=fill},
                {label(tostring(date.day),19,color,if now or selected then "semibold" else "normal")})
            local tile=ui.row({width=cell-5,height=tileHeight,align="center",justify="center",radius=10,
                fill=if current then "#1e1e1e" else nil},{disk})
            table.insert(cells,ui.row({key=key,width=cell,height=rowHeight,align="center",justify="center",
                onHover=hoverKey,onClick=pick},{tile}))
        end
        table.insert(nodes,row(W,rowHeight,cells))
    end
    return column(W,H,nodes)
end

local function send(...)
    local args={"noctalia","msg",...}
    noctalia.runAsync(args)
end
local function details(ctx)
    return tool("details","arrows-maximize","Show details",function()
        send("panel-open","control-center",ctx)
    end)
end
local function placeholder(title,glyph,message,actions)
    return column(W,H,{heading(title,actions),space(),icon(glyph,56,quiet),label(message,19,muted),space(),ui.box({height=28})},12)
end
local function elapsed(ms)
    local s=math.floor(math.max(ms,0)/1000)
    return string.format("%d:%02d",math.floor(s/60),s%60)
end
local function has(s) return type(s)=="string" and #s>0 end
local artSize=160
local preview
local function clearPreview()
    if preview and preview.path then noctalia.removeFile(preview.path) end
    preview=nil
end
local function artwork(p)
    local art=p and (p.artUrl or ""):match("^file://(/.*)$")
    if art then art=art:gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end) end
    local info=art and noctalia.fileInfo(art)
    if not info or info.isDir then
        clearPreview()
        return ui.row({width=artSize,height=artSize,align="center",justify="center",fill="#242424",radius=11},{icon("music",54,muted)})
    end
    -- fileInfo converts filesystem times to floating-point Unix seconds.
    -- Ignore sub-millisecond drift on repeated reads of the same file.
    if not preview or art~=preview.source or info.size~=preview.size
        or math.abs(info.mtime-preview.mtime)>=0.001 then
        clearPreview()
        local current={source=art,mtime=info.mtime,size=info.size}
        preview=current
        local dir,runtime=noctalia.pluginDir(),noctalia.getenv("XDG_RUNTIME_DIR")
        if has(dir) and has(runtime) and info.size<=512*1024 and (p.busName or ""):find("chromium",1,true) then
            local prefix=runtime.."/quiet-center-"
            local pixels=math.round(artSize*1.25) -- eDP-1 display scale
            current.pending=noctalia.runAsync({"/usr/bin/bash",dir.."/preview.sh",art,tostring(pixels)},function(r)
                current.pending=false
                local path,w,h=(r.stdout or ""):match("^([^\n]+)\n(%d+) (%d+)\n?$")
                local valid=r.exitCode==0 and path and path:sub(1,#prefix)==prefix
                    and path:sub(#prefix+1):match("^%w+%.png$")
                if current~=preview or not active or page~=2 then
                    if valid then noctalia.removeFile(path) end
                    return
                end
                if valid then
                    current.path=path
                    current.w=math.max(1,math.round(artSize*tonumber(w)/pixels))
                    current.h=math.max(1,math.round(artSize*tonumber(h)/pixels))
                end
                render()
            end,2500)
        end
    end
    -- Reserve the slot and show one image, with its final aspect ratio and corners.
    if preview.pending then return ui.box({width=artSize,height=artSize}) end
    local image=ui.image({width=preview.w or artSize,height=preview.h or artSize,
        path=preview.path or art,fit="contain",radius=11})
    return ui.row({width=artSize,height=artSize,align="center",justify="center"},{image})
end
function mediaView()
    if not noctalia.mediaPlayer then
        return placeholder("Media","music","Open media controls in Control Center",{details("media")})
    end
    local p=noctalia.mediaPlayer()
    if not p then clearPreview();return placeholder("Media","music","No active player",{details("media")}) end
    local playing=p.status=="Playing"
    local cover=artwork(p)
    local track=if has(p.title) then p.title else p.identity
    local artist=table.concat(p.artists or {},", ")
    local meta={ui.label({text=track,fontFamily="Inter",fontSize=22,fontWeight="semibold",color=white,maxWidth=291,maxLines=2}),
        label(if has(artist) then artist else p.identity,18,muted,"normal",291)}
    if has(p.album) and p.album~=track then table.insert(meta,label(p.album,16,quiet,"normal",291)) end
    local fraction=if p.lengthMs>0 then math.clamp(p.positionMs/p.lengthMs,0,1) else 0
    local controls={}
    for i,item in ipairs({{"player-skip-back-filled","previous","Previous"},
        {if playing then "player-pause-filled" else "player-play-filled","toggle",if playing then "Pause" else "Play"},
        {"player-skip-forward-filled","next","Next"}}) do
        table.insert(controls,button("play"..i,56,56,{icon(item[1],if i==2 then 28 else 23,white)},
            function() send("media",item[2]) end,item[3],if i==2 then "#333333" else nil,28))
    end
    return column(W,H,{
        heading("Media",{tool("player","arrows-shuffle","Next player",function() send("media","next-player") end),details("media")}),
        space(),row(W,160,{cover,ui.column({width=293,gap=9,justify="center"},meta)},23),space(),
        ui.progress({width=W,height=5,fill="#dcdcdc",track="#393939",radius=2,progress=fraction}),
        row(W,28,{label(elapsed(p.positionMs),15,muted),space(),label(p.status,15,quiet),space(),
            label(if p.lengthMs>0 then elapsed(p.lengthMs) else "Live",15,muted)}),
        ui.row({width=W,height=61,align="center",justify="center",gap=21},controls),
    },6)
end

local weather
local function loadWeather()
    weather=nil
    local cache=noctalia.getenv("XDG_CACHE_HOME")
    local raw=noctalia.readFile((if has(cache) then cache else noctalia.expandPath("~/.cache")).."/noctalia/weather.json")
    if not raw then return end
    local ok,data=pcall(noctalia.json.decode,raw)
    if ok and type(data)=="table" and data.snapshot and data.snapshot.valid then weather=data.snapshot end
end
local function condition(code,day)
    if code==0 then return if day then "sun" else "moon","Clear"
    elseif code==1 or code==2 then return if day then "cloud-sun" else "cloud","Partly cloudy"
    elseif code==3 then return "cloud","Overcast"
    elseif code==45 or code==48 then return "mist","Fog"
    elseif code>=95 then return "cloud-storm","Thunderstorm"
    elseif (code>=71 and code<=77) or code==85 or code==86 then return "cloud-snow","Snow"
    elseif code>=51 and code<=57 then return "cloud-rain","Drizzle"
    elseif code>=61 then return "cloud-rain","Rain" end
    return "cloud","Cloudy"
end
local function temp(v) return if type(v)=="number" then tostring(math.round(v)).."°" else "–" end
function weatherView()
    if not weather or not weather.current then
        return placeholder("Weather","cloud-off","No forecast available",{details("weather")})
    end
    local c=weather.current
    local glyph,summary=condition(c.weather_code,c.is_day)
    local days={}
    for i,d in ipairs(weather.forecast_days or {}) do
        if i>7 then break end
        local y,m,n=d.date_iso:match("^(%d+)%-(%d+)%-(%d+)")
        local dow=(civil(tonumber(y),tonumber(m),tonumber(n)).wday+5)%7+1
        local g=condition(d.weather_code,true)
        local current=d.date_iso==noctalia.formatTime("{:%Y-%m-%d}")
        table.insert(days,ui.column({width=cell,height=152,align="center",justify="center",gap=12},{
            label(if current then "Today" else weekdays[dow],16,if current then white else muted),
            icon(g,28,text),label(temp(d.temperature_max_c),19,white,"medium"),label(temp(d.temperature_min_c),18,muted),
        }))
    end
    local stamp=noctalia.formatTime("{:%H:%M}",weather.fetched_at)
    if os.time()-weather.fetched_at>10800 then stamp=noctalia.formatTime("{:%d %b %H:%M}",weather.fetched_at) end
    local feel="Feels like "..temp(c.apparent_temperature_c)
    local hero=row(W,110,{icon(glyph,59,white),label(temp(c.temperature_c),51,white,"medium"),space(),
        ui.column({gap=5,align="end"},{label(summary,20,text,"medium"),label(feel,16,muted)})},14)
    local extra=row(W,33,{icon("droplet",20,muted),label(tostring(math.round(c.relative_humidity_percent)).."%",16,muted),
        space(),icon("wind",20,muted),label(tostring(math.round(c.wind_speed_kmh)).." km/h",16,muted),
        space(),label("Updated "..stamp,15,quiet)},6)
    return column(W,H,{heading("Weather",{details("weather")}),hero,extra,space(),
        ui.box({width=W,height=1,fill=line}),row(W,152,days)},6)
end

local papers,wall,wallDir,offset,loading,errorMsg={},nil,nil,0,false,nil
local function scanPapers()
    local base=wall and wall:match("^(.+)/[^/]+$")
    wallDir=base or noctalia.expandPath("~/Pictures/background")
    papers={}
    for _,name in ipairs(noctalia.listDir(wallDir) or {}) do
        local ext=name:lower():match("%.([^%.]+)$")
        if name:sub(1,1)~="." and (ext=="png" or ext=="jpg" or ext=="jpeg" or ext=="webp" or ext=="avif") then
            table.insert(papers,wallDir.."/"..name)
        end
    end
    table.sort(papers)
    offset=0
    for i,path in ipairs(papers) do if path==wall then offset=4*math.floor((i-1)/4) end end
end
local function getWall()
    loading=true;errorMsg=nil
    local ok=noctalia.runAsync({"noctalia","msg","wallpaper-get"},function(r)
        loading=false
        local path=(r.stdout or ""):gsub("[\r\n]+$","")
        wall=if r.exitCode==0 and has(path) then path else nil
        scanPapers()
        if active and page==4 then render() end
    end)
    if not ok then loading=false;scanPapers() end
end
local function setWall(path)
    if loading or wall==path then return end
    loading=true;errorMsg=nil
    local ok=noctalia.runAsync({"noctalia","msg","wallpaper-set",path},function(r)
        loading=false
        if r.exitCode==0 then wall=path else errorMsg="Could not set wallpaper" end
        if active and page==4 then render() end
    end)
    if not ok then loading=false;errorMsg="Could not set wallpaper";render() end
end
local function wallPage(n)
    offset=math.clamp(offset+n*4,0,math.max(0,math.floor((#papers-1)/4)*4))
    render()
end
function paperView()
    local actions={}
    if #papers>4 then
        table.insert(actions,tool("back","chevron-left","Previous page",function() wallPage(-1) end))
        table.insert(actions,tool("forward","chevron-right","Next page",function() wallPage(1) end))
    end
    table.insert(actions,tool("open","folder-open","Open wallpaper picker",function() send("panel-open","launcher","/wall") end))
    if #papers==0 then return placeholder("Wallpapers","photo",if loading then "Loading…" else "No wallpapers in this folder",actions) end
    local nodes={heading("Wallpapers",actions)}
    for i=1,4,2 do
        local tiles={}
        for j=i,i+1 do
            local path=papers[offset+j]
            if path then
                local name=path:match("([^/]+)$")
                local caption=name:gsub("%.[^%.]+$","")
                local pickedWall=wall==path
                local key="paper"..j
                local w=if #papers==1 then W else (W-16)/2
                local h=if #papers==1 then 253 else 118
                local labels={label(caption,16,if pickedWall then white else muted,"medium",w-33),space()}
                if pickedWall then table.insert(labels,icon("circle-check-filled",20,white)) end
                table.insert(tiles,ui.column({key=key,width=w,gap=7,tooltip=name,
                    onHover=hoverKey,onClick=function() setWall(path) end},{
                    ui.image({path=path,width=w,height=h,fit="cover",radius=9,
                        border=if hover==key then white elseif pickedWall then "#a0a0a0" else line,borderWidth=1}),
                    row(w,23,labels),
                }))
            end
        end
        if #tiles>0 then table.insert(nodes,row(W,if #papers==1 then 283 else 149,tiles,16)) end
    end
    if #papers==2 then
        table.insert(nodes,space())
        table.insert(nodes,row(W,30,{icon("folder",20,quiet),label(errorMsg or (wallDir or ""):gsub("^.*/",""),16,muted,"normal",310),space(),label("2 images",16,quiet)},8))
    elseif errorMsg then table.insert(nodes,label(errorMsg,14,muted)) end
    return column(W,H,nodes,15)
end
function render()
    if not active then return end
    local pageView=({calendarView,mediaView,weatherView,paperView})[page]
    local content=pageView and pageView() or calendarView()
    panel.render(ui.row({width=712,height=431,align="center",gap=24,justify="center"},{
        nav(),ui.box({width=1,height=H,fill=line}),content}))
end
function selectPage(i)
    page=i
    if page~=2 then clearPreview() end
    hover=""
    if page==1 then resetMonth() elseif page==3 then loadWeather() elseif page==4 then getWall() end
    panel.setWantsSecondTicks(true)
    render()
end
function onOpen(context)
    active=true
    lastTick=noctalia.formatTime("{:%Y-%m-%d %H:%M}")
    resetMonth()
    for i,t in ipairs(tabs) do if context==t[1] then selectPage(i); return end end
    selectPage(1)
end
function onClose()
    active=false
    clearPreview()
    panel.setWantsSecondTicks(false)
end
function update()
    if not active then return end
    local now=noctalia.formatTime("{:%Y-%m-%d %H:%M}")
    if lastTick~=now then
        if lastTick:sub(1,10)~=now:sub(1,10) then resetMonth() end
        lastTick=now
        if page==3 then loadWeather() end
        render()
    elseif page==2 then render() end
end
function onKey(key,pressed,repeated)
    if not pressed then return end
    local idx=tonumber(key:match("^alt%+([1-4])$"))
    if idx then selectPage(idx)
    elseif key=="ctrl+tab" then selectPage(page%4+1)
    elseif key=="ctrl+shift+tab" then selectPage((page+2)%4+1)
    elseif page==4 then
        if key=="left" then wallPage(-1) elseif key=="right" then wallPage(1) end
    elseif page==1 then
        if key=="left" then stepMonth(-1) elseif key=="right" then stepMonth(1)
        elseif key=="home" then resetMonth();render() end
    end
end
