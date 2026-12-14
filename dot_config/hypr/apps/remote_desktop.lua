-- ============================================
-- 远程桌面：xfreerdp rustdesk Moonlight
-- ============================================

-- 远程桌面窗口类列表（方便后续添加）
local REMOTE_DESKTOP_CLASSES = {
    "xfreerdp",
    "rustdesk",
    "com.moonlight_stream.Moonlight",
    -- 后续可以继续添加，例如：
    -- "remmina",
    -- "vncviewer",
    -- "mstsc",
}

-- 状态标志：是否处于屏蔽模式
local blocked = false

-- 定义 submap（确保非空，至少包含一个占位绑定）
hl.define_submap("remote_desktop_block", function()
    -- Win + 数字切换工作区，Win + Shift + 数字移动窗口并跟随（0 对应 10）
    for workspace = 1, 10 do
        local key = "code:" .. tostring(workspace + 9)
        hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = tostring(workspace) }))
        hl.bind("SUPER + SHIFT + " .. key, o.workspaces.move_window(workspace))
    end
    -- Win + 滚轮按 Omarchy 默认方向切换工作区
    hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "m+1" }))
    hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "m-1" }))
    -- 允许切换全屏
    hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen" })
)
    
    -- SUPER + TAB 交回 Hyprland：开工作区总览（hyprexpo）。
    -- 原来这里没绑，submap 会把 SUPER+TAB 静默吞掉，表现就像「被 RDP 抢走」。
    -- hyprexpo 关闭时会把进总览前的 submap 恢复回来（OverviewInteraction.cpp 的
    -- g_previousSubmap），所以开完总览仍在屏蔽模式里，不会把屏蔽状态弄丢。
    --
    -- 坑：这里必须写 "SUPER + code:23"，不能写 "SUPER + TAB"。
    -- 用名字 TAB 时 hl.bind() 会返回 Keybind 对象却不会真正进 submap 的绑定表
    -- （hyprctl binds 里看不到，按键也没反应），换成键码 23（evdev 15 + 8）才生效。
    -- 插件是否加载在按键触发时才判断，不依赖 apps/ 下文件的加载顺序。
    hl.bind("SUPER + code:23", function()
        if hl.plugin.hyprexpo then
            -- 注意：expo() 是立即执行、返回 nil，不能再套 hl.dispatch()，
            -- 否则总览会打开但每次都弹「Runtime error: hl.dispatch: expected a dispatcher」。
            hl.plugin.hyprexpo.expo("toggle")
        else
            -- 插件没加载时退回 Omarchy 默认的「下一个工作区」
            hl.dispatch(hl.dsp.focus({ workspace = "m+1" }))
        end
    end)

    -- 可选：允许其他必要的系统快捷键
    -- hl.bind("SUPER + SPACE", function() hl.dispatch(hl.dsp.spotlight) end)
    
    -- 注意：所有未在这里定义的快捷键都会被拦截并丢弃
    -- 这意味着 SUPER+H, SUPER+M, SUPER+Q 等系统快捷键在远程桌面中不会触发
end)

-- 判断是否为远程桌面窗口
local function is_remote_desktop_window(win)
    if not win then
        return false
    end
    for _, class in ipairs(REMOTE_DESKTOP_CLASSES) do
        if win.class == class then
            return true
        end
    end
    return false
end

-- 监听窗口激活事件
local function on_active_window_changed()
    local win = hl.get_active_window()
    if is_remote_desktop_window(win) then
        if not blocked then
            hl.dispatch(hl.dsp.submap("remote_desktop_block"))
            blocked = true
        end
    else
        blocked = false
        hl.dispatch(hl.dsp.submap("reset"))
    end
end

hl.on("window.active", on_active_window_changed)
on_active_window_changed()

-- 在所有 submap 下都生效
hl.bind("CTRL + ESCAPE", function()
    local win = hl.get_active_window()
    if is_remote_desktop_window(win) then
        if blocked then
            -- 当前是屏蔽状态 → 退出
            hl.dispatch(hl.dsp.submap("reset"))
            blocked = false
        else
            -- 当前是非屏蔽状态 → 进入
            hl.dispatch(hl.dsp.submap("remote_desktop_block"))
            blocked = true
        end
    end
end, { submap_universal = true })