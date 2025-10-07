-- Majestic RP Fishing Bot
-- Автор: AI Assistant
-- Версия: 1.0
-- Описание: Автоматический бот для рыбалки в Majestic RP

local imgui = require 'imgui'
local encoding = require 'encoding'
local inicfg = require 'inicfg'
local memory = require 'memory'
local vkeys = require 'vkeys'
local samp = require 'samp'

encoding.default = 'CP1251'
u8 = encoding.UTF8

local script_name = "MajesticRP_FishingBot"
local script_version = "1.0"
local script_authors = "AI Assistant"

-- Настройки бота
local config = {
    enabled = false,
    auto_fish = false,
    auto_sell = false,
    auto_bait = false,
    fishing_delay = {2000, 5000}, -- Минимальная и максимальная задержка между действиями
    sell_delay = {3000, 8000},
    bait_delay = {1000, 3000},
    max_fish = 10, -- Максимальное количество рыбы перед продажей
    current_fish = 0,
    total_fish = 0,
    total_money = 0,
    fishing_spot = 1, -- 1 = Pier, 2 = Beach, 3 = Lake
    use_expensive_bait = false,
    anti_detect = true,
    random_delay = true,
    show_stats = true
}

-- Координаты мест для рыбалки
local fishing_spots = {
    {name = "Пирс", x = 2000.0, y = -1538.0, z = 13.0},
    {name = "Пляж", x = 2500.0, y = -1669.0, z = 13.0},
    {name = "Озеро", x = 2200.0, y = -1400.0, z = 13.0}
}

-- Команды для рыбалки
local fishing_commands = {
    "/fish", -- Начать рыбалку
    "/stopfish", -- Остановить рыбалку
    "/bait", -- Наживка
    "/sellfish", -- Продать рыбу
    "/fishstats" -- Статистика
}

-- Переменные состояния
local is_fishing = false
local last_action_time = 0
local fish_caught = 0
local session_start_time = 0
local last_position = {x = 0, y = 0, z = 0}

-- Функция для получения случайной задержки
local function getRandomDelay(min, max)
    if not config.random_delay then
        return min
    end
    return math.random(min, max)
end

-- Функция для проверки безопасности
local function isSafeToAct()
    if not config.anti_detect then
        return true
    end
    
    -- Проверяем, не открыты ли диалоги
    if sampIsDialogActive() then
        return false
    end
    
    -- Проверяем, не активен ли чат
    if sampIsChatInputActive() then
        return false
    end
    
    -- Проверяем, не в консоли ли мы
    if isSampfuncsConsoleActive() then
        return false
    end
    
    return true
end

-- Функция для отправки команды с задержкой
local function sendCommandWithDelay(command, delay)
    if not isSafeToAct() then
        return false
    end
    
    local current_time = os.clock() * 1000
    if current_time - last_action_time < delay then
        return false
    end
    
    sampSendChat(command)
    last_action_time = current_time
    return true
end

-- Функция для начала рыбалки
local function startFishing()
    if not config.enabled or not config.auto_fish then
        return
    end
    
    if not isSafeToAct() then
        return
    end
    
    local spot = fishing_spots[config.fishing_spot]
    if not spot then
        return
    end
    
    -- Телепортируемся к месту рыбалки (если нужно)
    local player_pos = getCharCoordinates(PLAYER_PED)
    local distance = math.sqrt((player_pos.x - spot.x)^2 + (player_pos.y - spot.y)^2)
    
    if distance > 50.0 then
        setCharCoordinates(PLAYER_PED, spot.x, spot.y, spot.z)
        sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Телепортация к месту рыбалки...", -1)
    end
    
    -- Начинаем рыбалку
    sendCommandWithDelay("/fish", getRandomDelay(config.fishing_delay[1], config.fishing_delay[2]))
    is_fishing = true
    session_start_time = os.clock()
end

-- Функция для остановки рыбалки
local function stopFishing()
    if is_fishing then
        sendCommandWithDelay("/stopfish", 1000)
        is_fishing = false
        sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Рыбалка остановлена", -1)
    end
end

-- Функция для продажи рыбы
local function sellFish()
    if not config.auto_sell or config.current_fish < config.max_fish then
        return
    end
    
    sendCommandWithDelay("/sellfish", getRandomDelay(config.sell_delay[1], config.sell_delay[2]))
    config.total_money = config.total_money + (config.current_fish * 50) -- Примерная цена за рыбу
    config.current_fish = 0
    config.total_fish = config.total_fish + config.max_fish
    sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Рыба продана! Заработано: $" .. (config.max_fish * 50), -1)
end

-- Функция для покупки наживки
local function buyBait()
    if not config.auto_bait then
        return
    end
    
    local bait_command = config.use_expensive_bait and "/buybait expensive" or "/buybait"
    sendCommandWithDelay(bait_command, getRandomDelay(config.bait_delay[1], config.bait_delay[2]))
end

-- Основная логика бота
local function mainLogic()
    if not config.enabled then
        return
    end
    
    local current_time = os.clock() * 1000
    
    -- Проверяем, нужно ли начать рыбалку
    if config.auto_fish and not is_fishing and current_time - last_action_time > 5000 then
        startFishing()
    end
    
    -- Проверяем, нужно ли продать рыбу
    if config.auto_sell and config.current_fish >= config.max_fish then
        sellFish()
    end
    
    -- Проверяем, нужно ли купить наживку
    if config.auto_bait and current_time - last_action_time > 30000 then -- Каждые 30 секунд
        buyBait()
    end
end

-- Обработка сообщений чата
function sampOnChatMessage(message, color)
    if not config.enabled then
        return
    end
    
    local msg = string.lower(message)
    
    -- Обработка сообщений о пойманной рыбе
    if string.find(msg, "поймал") and string.find(msg, "рыб") then
        config.current_fish = config.current_fish + 1
        fish_caught = fish_caught + 1
    end
    
    -- Обработка сообщений о продаже рыбы
    if string.find(msg, "продал") and string.find(msg, "рыб") then
        config.current_fish = 0
    end
    
    -- Обработка сообщений об ошибках
    if string.find(msg, "нельзя") or string.find(msg, "ошибка") then
        if is_fishing then
            stopFishing()
        end
    end
end

-- Интерфейс ImGui
local function drawInterface()
    if not config.show_stats then
        return
    end
    
    imgui.SetNextWindowSize(imgui.ImVec2(300, 400), imgui.Cond.FirstUseEver)
    imgui.Begin("Majestic RP Fishing Bot", true)
    
    -- Основные настройки
    imgui.Text("=== Основные настройки ===")
    config.enabled = imgui.Checkbox("Включить бота", config.enabled)
    config.auto_fish = imgui.Checkbox("Авто рыбалка", config.auto_fish)
    config.auto_sell = imgui.Checkbox("Авто продажа", config.auto_sell)
    config.auto_bait = imgui.Checkbox("Авто наживка", config.auto_bait)
    
    imgui.Separator()
    
    -- Настройки задержек
    imgui.Text("=== Настройки задержек ===")
    imgui.Text("Задержка рыбалки (мс):")
    imgui.SliderInt("Мин", config.fishing_delay[1], 1000, 10000)
    imgui.SliderInt("Макс", config.fishing_delay[2], 1000, 10000)
    
    imgui.Text("Задержка продажи (мс):")
    imgui.SliderInt("Мин##sell", config.sell_delay[1], 2000, 15000)
    imgui.SliderInt("Макс##sell", config.sell_delay[2], 2000, 15000)
    
    imgui.Separator()
    
    -- Настройки рыбалки
    imgui.Text("=== Настройки рыбалки ===")
    imgui.Text("Место рыбалки:")
    if imgui.BeginCombo("##spot", fishing_spots[config.fishing_spot].name) then
        for i, spot in ipairs(fishing_spots) do
            if imgui.Selectable(spot.name, config.fishing_spot == i) then
                config.fishing_spot = i
            end
        end
        imgui.EndCombo()
    end
    
    imgui.SliderInt("Макс рыбы перед продажей", config.max_fish, 1, 50)
    config.use_expensive_bait = imgui.Checkbox("Дорогая наживка", config.use_expensive_bait)
    
    imgui.Separator()
    
    -- Настройки безопасности
    imgui.Text("=== Безопасность ===")
    config.anti_detect = imgui.Checkbox("Анти-детект", config.anti_detect)
    config.random_delay = imgui.Checkbox("Случайные задержки", config.random_delay)
    
    imgui.Separator()
    
    -- Статистика
    imgui.Text("=== Статистика ===")
    imgui.Text("Рыбы в инвентаре: " .. config.current_fish)
    imgui.Text("Всего поймано: " .. config.total_fish)
    imgui.Text("Заработано: $" .. config.total_money)
    
    if session_start_time > 0 then
        local session_time = os.clock() - session_start_time
        imgui.Text("Время сессии: " .. string.format("%.1f", session_time) .. " сек")
    end
    
    -- Кнопки управления
    imgui.Separator()
    if imgui.Button("Начать рыбалку") then
        startFishing()
    end
    imgui.SameLine()
    if imgui.Button("Остановить рыбалку") then
        stopFishing()
    end
    
    if imgui.Button("Продать рыбу") then
        sellFish()
    end
    imgui.SameLine()
    if imgui.Button("Купить наживку") then
        buyBait()
    end
    
    if imgui.Button("Сбросить статистику") then
        config.current_fish = 0
        config.total_fish = 0
        config.total_money = 0
        fish_caught = 0
    end
    
    imgui.End()
end

-- Основной цикл
function main()
    while true do
        mainLogic()
        wait(100)
    end
end

-- Обработка клавиш
function onWindowMessage(msg, wparam, lparam)
    if msg == 0x100 and wparam == vkeys.VK_F6 then -- F6 для переключения интерфейса
        config.show_stats = not config.show_stats
    end
    if msg == 0x100 and wparam == vkeys.VK_F7 then -- F7 для включения/выключения бота
        config.enabled = not config.enabled
        if config.enabled then
            sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Бот включен!", -1)
        else
            sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Бот выключен!", -1)
            stopFishing()
        end
    end
end

-- Обработка рендера
function onDrawFrame()
    drawInterface()
end

-- Команды чата
function sampOnChatCommand(command)
    if command == "fishbot" then
        config.show_stats = not config.show_stats
        sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Интерфейс переключен", -1)
    elseif command == "fishstart" then
        config.enabled = true
        config.auto_fish = true
        sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Авто-рыбалка запущена!", -1)
    elseif command == "fishstop" then
        config.enabled = false
        stopFishing()
        sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Бот остановлен!", -1)
    elseif command == "fishstats" then
        sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Статистика:", -1)
        sampAddChatMessage("Рыбы в инвентаре: " .. config.current_fish, -1)
        sampAddChatMessage("Всего поймано: " .. config.total_fish, -1)
        sampAddChatMessage("Заработано: $" .. config.total_money, -1)
    end
end

-- Инициализация
function onScriptLoad()
    sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Загружен! Используйте /fishbot для открытия интерфейса", -1)
    sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Команды: /fishstart, /fishstop, /fishstats", -1)
    sampAddChatMessage("{FF0000}[FishingBot] {FFFFFF}Горячие клавиши: F6 - интерфейс, F7 - вкл/выкл", -1)
end

-- Запуск основного потока
createThread(main)