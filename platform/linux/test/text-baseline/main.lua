display.setDefault("background", 0)

local cases = {}
local function add(name, font, text, x, y, width, height, align, size)
    local group = display.newGroup()
    group.x, group.y = x, y
    local backdrop = display.newRect(group, 0, 0, 200, 140)
    backdrop:setFillColor(0)
    local options = {
        parent = group, text = text, x = 0, y = 0,
        font = font, fontSize = size or 32, align = align or "left",
        width = width, height = height,
    }
    local label = display.newText(options)
    label:setFillColor(1)
    cases[#cases + 1] = {name = name, group = group, label = label}
end

-- Same outlines, different leading. Fixed-size black backgrounds make
-- the pixel coordinates in each saved group independent of text bounds.
local sample = "Ägj"
add("normal", "Normal.ttf", sample, 110, 80)
add("leading", "Leading.ttf", sample, 320, 80)
add("accent", "Leading.ttf", "ÅÉgj", 530, 80)
add("newline", "Leading.ttf", sample .. "\n" .. sample, 110, 230)
add("wrapped", "Leading.ttf", sample .. " " .. sample, 320, 230, 80)
add("left", "Leading.ttf", sample, 110, 380, 160, 110, "left")
add("center", "Leading.ttf", sample, 320, 380, 160, 110, "center")
add("right", "Leading.ttf", sample, 530, 380, 160, 110, "right")
-- Rounded ascender + descent can exceed the zero-leading line height.
add("normal26", "Normal.ttf", "Hgj", 110, 530, nil, nil, nil, 26)

timer.performWithDelay(1000, function()
    for _, case in ipairs(cases) do
        local t = case.label
        print(string.format("[TEXT] %s %.3f %.3f %.3f", case.name, t.width, t.height, t.baselineOffset))
        display.save(case.group, {
            filename = case.name .. ".png", baseDir = system.DocumentsDirectory,
            captureOffscreenArea = false, isFullResolution = false,
        })
    end
    print("[TEXT] done")
    io.stdout:flush()
    timer.performWithDelay(100, function() os.exit(0) end)
end)
