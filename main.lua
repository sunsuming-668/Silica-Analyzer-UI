--定义用户出厂密码：123456
local pass_word= "123456"
--定义厂家的密码：123456
local admin_pass_word="123456"

local time_data=0;
local history_cnt=0;


-- ===== 新增：页面68 -> 页面20 数据记录相关全局变量 =====
local p68_ctrl55_prev = -1      -- 上一次55号控件值，用于检测变化
local row_open = false          -- 当前是否已开启新轮(由0触发)
local flag_A = false            -- 值1是否已记录
local flag_B = false            -- 值2是否已记录
local flag_C = false            -- 值3是否已记录
local flag_meas = false         -- 值4是否已记录
local cur_row = nil             -- 当前轮各字段缓存
--====================================================================
-- SD卡自动导出：数据记录控件每累计10条自动导出到SD卡(追加)
--====================================================================
local SD_RECORD_SCREEN = 18        -- 历史数据页(数据记录控件所在画面ID)
local SD_RECORD_CTRL   = 2         -- 数据记录控件ID
local SD_EXPORT_BATCH  = 10        -- 每累计多少条自动导出一次
local SD_FILE_NAME     = "history.csv"  -- 导出文件名(SD卡根目录)
local sd_dir = ""                  -- SD卡盘符(由on_sd_inserted设置)
local sd_inserted = 0              -- 1=已插入 0=未插入
local export_buf = {}              -- 待导出记录缓冲
local export_buf_cnt = 0           -- 缓冲条数

-- 规范化盘符，去掉结尾的 '/'
function norm_dir(dir)
	if dir == nil or dir == "" then
		return ""
	end
	if string.sub(dir, string.len(dir)) == "/" then
		return string.sub(dir, 1, string.len(dir) - 1)
	end
	return dir
end

-- 字符串写入SD卡文件(追加或新建)，返回 true/false
function sd_write_file(path, str, is_append)
	local mode = 0x0A      -- FA_CREATE_ALWAYS|FA_WRITE 新建/覆盖
	if is_append == true then
		mode = 0x03        -- FA_READ|FA_WRITE 追加(文件需已存在)
	end
	local ok = file_open(path, mode)
	if ok == false and is_append == true then
		is_append = false
		ok = file_open(path, 0x0A)   -- 文件不存在则新建
	end
	if ok == false then
		return false
	end
	if is_append == true then
		file_seek(file_size())      -- 追加：定位到文件末尾
	else
		file_seek(0)
	end
	local bytes = {}
	local n = string.len(str)
	for i = 1, n do
		bytes[i - 1] = string.byte(str, i)   -- 转字节数组(下标从0开始)
	end
	if n > 0 then
		file_write(bytes)
	end
	file_close()
	return true
end

-- 把缓冲里的记录批量追加导出到SD卡
function sd_export_records()
	if sd_inserted ~= 1 or sd_dir == "" then
		return false
	end
	local text = table.concat(export_buf)
	local path = norm_dir(sd_dir) .. "/" .. SD_FILE_NAME
	if sd_write_file(path, text, true) == false then
		return false
	end
	export_buf = {}
	export_buf_cnt = 0
	--set_text(1, 14, "导出成功")    -- 文本控件14提示导出成功
	return true
end

-- SD卡插入回调(dir为SD卡盘符)
function on_sd_inserted(dir)
	sd_dir = dir
	sd_inserted = 1
	--set_text(1, 12, "内存卡已插入")   -- 文本控件12提示
	--set_text(1, 13, dir)              -- 文本控件13显示SD卡路径
end

-- SD卡拔出回调
function on_sd_removed()
	sd_dir = ""
	sd_inserted = 0
	--set_text(1, 12, "未插入内存卡")
	--set_text(1, 13, "")
end

-- ===== 新增：把当前轮的缓存整行写入表格（保证只有一行） =====
-- 表格列顺序： 时间 ; 初始 ; A ; B ; C ; 测量 ; 温度
function write_cur_row()
    if cur_row == nil then return end
    local line = (cur_row.time or "") .. ";" ..
                 (cur_row.v44 or "") .. ";" ..
                 (cur_row.A or "") .. ";" ..
                 (cur_row.B or "") .. ";" ..
                 (cur_row.C or "") .. ";" ..
                 (cur_row.meas or "") .. ";" ..
                 (cur_row.temp or "")
    record_add(20, 2, line)
end

-- ===== 新增：每秒轮询页面68的55号控件，按状态记录到页面20的2号表格 =====
function poll_p68_record()
    local v55 = tonumber(get_text(68, 55))
    if v55 == nil then return end

    -- 只在值发生变化时处理
    if v55 == p68_ctrl55_prev then return end
    p68_ctrl55_prev = v55

    local y, mu, d, h, m, s, w = get_date_time()
    local now_str = string.format("%04d-%02d-%02d %02d:%02d:%02d", y, mu, d, h, m, s)

    -- ===== 值0：开启新一轮，仅缓存，不写表格 =====
    if v55 == 0 then
        cur_row = {}
        cur_row.time = now_str
        cur_row.v44  = get_text(68, 44)   -- 初始值
        cur_row.A    = ""
        cur_row.B    = ""
        cur_row.C    = ""
        cur_row.meas = ""
        cur_row.temp = ""
        flag_A = false
        flag_B = false
        flag_C = false
        flag_meas = false
		flag_end = false
        row_open = true

    -- ===== 值1：记录 A（仅缓存） =====
    elseif v55 == 1 and row_open and not flag_A then
        flag_A = true
        cur_row.A = get_text(68, 48)

    -- ===== 值2：记录 B（仅缓存） =====
    elseif v55 == 2 and row_open and not flag_B then
        flag_B = true
        cur_row.B = get_text(68, 48)

    -- ===== 值3：记录 C（仅缓存） =====
    elseif v55 == 3 and row_open and not flag_C then
        flag_C = true
        cur_row.C = get_text(68, 48)

    -- ===== 值4：记录测量 + 温度，并一次性写入整行 =====
    elseif v55 == 4 and row_open and not flag_meas then
        flag_meas = true
        cur_row.meas = get_text(68, 46)
        cur_row.temp = get_text(68, 58)
	
	elseif v55 == 5 and row_open and not flag_end then
        flag_end = true
        write_cur_row()          -- 0~4 合并在同一行写入
        row_open = false	

    end 
end



local display_settings_screen = 11
local operation_screen = 1
local settings_screen = 4
local display_settings_return = settings_screen
local active_screen
local temperature_screen = 56
local english_keyboard_flag = 0x80
local current_language = 0

local alarm_labels = {
    {"流量", "Flow"}, {"SC温度", "SC Temp"}, {"CC温度", "CC Temp"},
    {"DCC温度", "DCC Temp"}, {"高", "High"}, {"低", "Low"},
}
local temperature_modes = {{"自动", "Auto"}, {"手动", "Manual"}}
-- Hold both layouts' original input IDs for serial protocol compatibility.
local temperature_controls = {
    {mode = 6, chinese = 5, english = 10},
    {mode = 11, chinese = 19, english = 13},
    {mode = 16, chinese = 21, english = 20},
}
local temperature_mode_cache = {}
local status_controls = {
    [19] = {initial = {4}},
    [20] = {initial = {4}},
    [55] = {on = {27}, off = {50}},
    [57] = {on = {42, 44, 46, 48}, off = {43, 45, 47, 49}},
    [58] = {on = {42}, off = {43}},
}

local function localized(chinese, english)
    return current_language == 1 and english or chinese
end

local function translate_option(value, options)
    for _, pair in ipairs(options) do
        if value == pair[1] or value == pair[2] then
            return localized(pair[1], pair[2])
        end
    end
    return value
end

local function translate_control(screen, control, options)
    local value = get_text(screen, control)
    local translated = translate_option(value, options)
    if translated ~= value then
        set_text(screen, control, translated)
    end
end

local function refresh_temperature()
    for _, row in ipairs(temperature_controls) do
        local mode = get_text(temperature_screen, row.mode)
        local manual = mode == "手动" or mode == "Manual" or mode == "Man"
        local translated = manual and localized("手动", "Manual") or translate_option(mode, temperature_modes)
        if mode ~= translated then
            set_text(temperature_screen, row.mode, translated)
        end

        local active = manual and localized(row.chinese, row.english) or row.mode
        local previous = temperature_mode_cache[row.mode]
        if previous ~= active then
            if previous and previous ~= row.mode and active ~= row.mode then
                local input = get_text(temperature_screen, previous)
                if input then set_text(temperature_screen, active, input) end
            end
            set_visiable(temperature_screen, row.mode, active == row.mode and 1 or 0)
            set_visiable(temperature_screen, row.chinese, active == row.chinese and 1 or 0)
            set_visiable(temperature_screen, row.english, active == row.english and 1 or 0)
            temperature_mode_cache[row.mode] = active
        end
    end
end

local sequence_screen = 69
local sequence_table = 2
local sequence_duration = 7
local sequence_duration_placeholder = 28
local sequence_notice = 20
local sequence_notice_timer = 4
local sequence_selected = -1
local sequence_fields = {3, 4, 5, 6}
local sequence_placeholder = {{"请输入", "Enter"}}
local sequence_parameters = {{"启动", "Start"}, {"关闭", "Stop"}}
local sequence_types = {
    {"排污", "Drain"},
    {"加样", "Add Sample"},
    {"搅拌", "Stir"},
    {"试剂1", "Reagent 1"},
    {"试剂2", "Reagent 2"},
    {"试剂3", "Reagent 3"},
    {"试剂4", "Reagent 4"},
    {"样水阀1", "Sample Valve 1"},
    {"样水阀2", "Sample Valve 2"},
    {"样水阀4", "Sample Valve 4"},
    {"样水阀5", "Sample Valve 5"},
    {"样水阀6", "Sample Valve 6"},
    {"样水阀7", "Sample Valve 7"},
    {"样水阀8", "Sample Valve 8"},
    {"样水加热", "Sample Heat"},
    {"光度计加热", "Photom. Heat"},
    {"空白光度值", "Blank Abs."},
    {"参比光度值", "Ref. Abs."},
    {"显色光度值", "Color Abs."},
}
local sequence_notice_text

local function sequence_field_text(index, value)
    value = translate_option(value, sequence_placeholder)
    if index == 1 then return translate_option(value, sequence_types) end
    if index == 2 then
        if value == "Open" or value == "开启" then value = "启动" end
        if value == "Close" then value = "关闭" end
        return translate_option(value, sequence_parameters)
    end
    return value
end

local function sequence_message(chinese, english)
    sequence_notice_text = {chinese, english}
    stop_timer(sequence_notice_timer)
    set_text(sequence_screen, sequence_notice, localized(chinese, english))
    start_timer(sequence_notice_timer, 2000, 0, 1)
end

local function refresh_duration_placeholder()
    local value = get_text(sequence_screen, sequence_duration)
    local hint = (not value or value == "") and localized("请输入", "Enter") or ""
    if get_text(sequence_screen, sequence_duration_placeholder) ~= hint then
        set_text(sequence_screen, sequence_duration_placeholder, hint)
    end
end

local function sequence_init()
    sequence_selected = -1
    record_clear(sequence_screen, sequence_table)
    for i, id in ipairs(sequence_fields) do
        set_text(sequence_screen, id, i <= 2 and localized("请输入", "Enter") or "0")
    end
    set_text(sequence_screen, sequence_duration, "")
    refresh_duration_placeholder()
    set_text(sequence_screen, sequence_notice, "")
end

local function sequence_load_row(position)
    local row = record_read(sequence_screen, sequence_table, position)
    if type(row) ~= "string" then return end

    local kind, parameter, start, finish = string.match(row, "^([^;]*);([^;]*);([^;]*);([^;]*)")
    if not kind then return end

    local fields = {kind, parameter, start, finish}
    for i, id in ipairs(sequence_fields) do
        set_text(sequence_screen, id, sequence_field_text(i, fields[i]))
    end
end

local function sequence_event(control, value)
    if control == sequence_duration then
        refresh_duration_placeholder()
        return
    end

    if control == sequence_table then
        if value >= 0 and value < record_get_count(sequence_screen, sequence_table) then
            sequence_selected = value
            sequence_load_row(value)
        end
        return
    end

    if value ~= 1 then return end

    if control == 8 then
        local row_count = record_get_count(sequence_screen, sequence_table)
        if row_count > 0 and (sequence_selected < 0 or sequence_selected >= row_count) then
            sequence_message("请选择点击一行", "Select a row first")
            return
        end

        local fields = {}
        for i, id in ipairs(sequence_fields) do
            local field = get_text(sequence_screen, id) or ""
            if field == "" or field == "请输入" or field == "Enter" or string.find(field, "[;\r\n]") or #field > 16 then
                sequence_message("请检查输入", "Check the inputs")
                return
            end
            fields[i] = field
        end
        local start, finish = tonumber(fields[3]), tonumber(fields[4])
        local duration = tonumber(get_text(sequence_screen, sequence_duration))
        if not start or not finish or not duration or start < 0 or finish < start or finish > duration then
            sequence_message("时间范围无效", "Invalid time range")
            return
        end
        if row_count >= 64 then
            sequence_message("列表已满", "The table is full")
            return
        end

        local row = table.concat(fields, ";") .. ";"
        local position = math.min(sequence_selected + 1, row_count)
        if position < row_count then
            record_insert(sequence_screen, sequence_table, position, row)
        else
            record_add(sequence_screen, sequence_table, row)
            record_setoffset(sequence_screen, sequence_table, math.max(0, position - 4))
        end

        sequence_selected = position
        record_select(sequence_screen, sequence_table, position)
        if position < row_count then
            sequence_message("已插入", "Inserted")
        else
            sequence_message("已添加", "Added")
        end
    elseif control == 9 then
        local row_count = record_get_count(sequence_screen, sequence_table)
        local position = sequence_selected
        if position < 0 or position >= row_count then return end

        record_delete(sequence_screen, sequence_table, position)
        row_count = record_get_count(sequence_screen, sequence_table)
        if position < row_count then
            -- 删除后，下一行补到同一位置，可以继续删除。
            record_select(sequence_screen, sequence_table, position)
            sequence_load_row(position)
        else
            sequence_selected = -1
        end
        sequence_message("已删除", "Deleted")
    elseif control == 21 or control == 22 then
        local row_count = record_get_count(sequence_screen, sequence_table)
        local selected = sequence_selected
        if selected < 0 or selected >= row_count then
            sequence_message("请先选中一行", "Select a row first")
            return
        end

        local offset = control == 21 and -1 or 1
        local destination = selected + offset
        if destination < 0 or destination >= row_count then
            sequence_message(control == 21 and "已在第一行" or "已在最后一行",
                control == 21 and "Already at the first row" or "Already at the last row")
            return
        end

        local row = record_read(sequence_screen, sequence_table, selected)
        local neighbor = record_read(sequence_screen, sequence_table, destination)
        if type(row) ~= "string" or type(neighbor) ~= "string" then
            sequence_message("读取记录失败", "Could not read the record")
            return
        end
        record_modify(sequence_screen, sequence_table, selected, neighbor)
        record_modify(sequence_screen, sequence_table, destination, row)
        sequence_selected = destination
        record_setoffset(sequence_screen, sequence_table, math.max(0, destination - 4))
        record_select(sequence_screen, sequence_table, destination)
        sequence_message("已移动", "Moved")
    end
end

local function translate_sequence()
    for i = 1, 2 do
        local id = sequence_fields[i]
        local value = get_text(sequence_screen, id)
        local translated = sequence_field_text(i, value)
        if translated ~= value then set_text(sequence_screen, id, translated) end
    end
    refresh_duration_placeholder()
    if sequence_notice_text then
        set_text(sequence_screen, sequence_notice, localized(sequence_notice_text[1], sequence_notice_text[2]))
    end

    for position = 0, record_get_count(sequence_screen, sequence_table) - 1 do
        local row = record_read(sequence_screen, sequence_table, position)
        if type(row) == "string" then
            local kind, parameter, times = string.match(row, "^([^;]*);([^;]*);(.*)$")
            if kind then
                local translated = sequence_field_text(1, kind) .. ";" ..
                    sequence_field_text(2, parameter) .. ";" .. times
                if translated ~= row then
                    record_modify(sequence_screen, sequence_table, position, translated)
                end
            end
        end
    end
end

local function refresh_screen_language(screen)
    local controls = status_controls[screen]
    if controls then
        for _, id in ipairs(controls.initial or {}) do
            translate_control(screen, id, {{"初始", "Init"}})
        end
        for _, id in ipairs(controls.on or {}) do
            translate_control(screen, id, {{"开", "On"}})
        end
        for _, id in ipairs(controls.off or {}) do
            translate_control(screen, id, {{"关", "Off"}})
        end
    end

    if screen == 33 or screen == 34 then
        for _, id in ipairs({2, 5, 10, 13}) do
            translate_control(screen, id, alarm_labels)
        end
    elseif screen == temperature_screen then
        refresh_temperature()
    elseif screen == sequence_screen then
        refresh_duration_placeholder()
    end
end

local function refresh_language()
    for screen in pairs(status_controls) do
        refresh_screen_language(screen)
    end
    refresh_screen_language(33)
    refresh_screen_language(34)
    refresh_screen_language(temperature_screen)
    translate_sequence()

    local active_color, inactive_color = 0xFEA6, 0xDEFB
    set_back_color(display_settings_screen, 17, localized(active_color, inactive_color))
    set_back_color(display_settings_screen, 18, localized(inactive_color, active_color))
end

local function read_language()
    return (get_language() or 0) % english_keyboard_flag == 1 and 1 or 0
end

local function change_language(language)
    current_language = language
    set_language(language == 1 and (english_keyboard_flag + 1) or 0)
    refresh_language()
end

function on_init()
    current_language = read_language()
    active_screen = get_current_screen()
    sequence_init()
    -- These four alarm text boxes are internal values kept for the serial protocol.
    for _, screen in ipairs({33, 34}) do
        for id = 35, 38 do
            set_visiable(screen, id, 0)
        end
    end
    change_language(current_language)
    start_timer(3, 1000, 0, 0)
end

function on_screen_change(screen)
    if screen == display_settings_screen then
        display_settings_return = active_screen == operation_screen and operation_screen or settings_screen
    end
    active_screen = screen
    refresh_screen_language(screen)
end

--定时器超时回调函数，当设置的定时器超时时，执行此回调函数，timer_id为对应的定时器ID
function on_timer(timer_id)
    if timer_id == sequence_notice_timer then
        sequence_notice_text = nil
        set_text(sequence_screen, sequence_notice, "")
        return
    end

	     -- ===== 新增：轮询页面68的55号控件 =====
    if timer_id == 3 then
        local language = read_language()
        if language ~= current_language then
            change_language(language)
        end
        refresh_screen_language(get_current_screen())
        poll_p68_record()
        return
    end

	if timer_id ==2 then
	    stop_timer(timer_id)
		change_screen(1)
	end
	if timer_id == 0 then
	if time_data <= 0 then
	stop_timer(0)	
	end

	--添加记录值
    --history_cnt = history_cnt +1;
    local y_data,mu_data,d_data,h_data,m_data,s_data,w_data = get_date_time();

	data_time = string.format("%02d", mu_data).."-".. string.format("%02d", d_data) 
	.. " "..string.format("%02d", h_data)..":"..string.format("%02d", m_data)..":"..string.format("%02d",s_data);
    data_value_sc = get_text(1,4)
	data_value_cc = get_text(1,10)
	data_value_dcc = get_text(1,6)
	data_value_ph = get_text(1,23)
	data_value_flow = get_text(1,28)
    temp_value_sc = get_text(1,5)
	temp_value_cc = get_text(1,11)
	temp_value_dcc = get_text(1,7)
	temp_value_flow = get_text(1,24)	
	record_value = data_time..";"..data_value_sc..";"..data_value_cc..";"..data_value_dcc..";"..data_value_ph..";"..data_value_flow..";"..temp_value_sc..";"..temp_value_cc..";"..temp_value_dcc..";"..temp_value_flow..";"
	record_add(SD_RECORD_SCREEN,SD_RECORD_CTRL,record_value)
	export_buf_cnt = export_buf_cnt + 1
	export_buf[export_buf_cnt] = record_value .. "\r\n"
	if export_buf_cnt >= SD_EXPORT_BATCH then
		sd_export_records()
	end	

	end
end

--用户通过触摸修改控件后，执行此回调函数。
--点击按钮控件，修改文本控件、修改滑动条都会触发此事件。
function on_control_notify(screen, control, value)
    if screen == display_settings_screen then
        if value == 1 and (control == 5 or control == 16) then
            change_language(control == 16 and 1 or 0)
        elseif value == 1 and (control == 1 or control == 33) then
            change_screen(display_settings_return)
        end
    elseif screen == sequence_screen then
        sequence_event(control, value)
    elseif screen == temperature_screen then
        refresh_temperature()
    end
end
