-- Spiewnik 1.1.0 | Arkadia / Mudlet 4.11+ (notatnik: 4.21+)
-- Zapisz jako skrypt Mudleta. Nie wymaga osobnego aliasu.
-- Opcjonalnie przed instalacja: SpiewnikConfig = { folder = "/sciezka/do/piesni" }

if Spiewnik and Spiewnik.shutdown then pcall(Spiewnik.shutdown) end
local config = SpiewnikConfig or {}
local S = { version = "1.1.0", timer = nil, playing = nil }
Spiewnik = S
local fs = lfs or require("lfs")
S.folder = (config.folder or (getMudletHomeDir() .. "/spiewnik")):gsub("[/\\]+$", "")
S.maxBytes = 128 * 1024
S.maxCommands = 300

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local pl = {
    ["\196\133"]="a", ["a\204\168"]="a", ["\196\135"]="c", ["c\204\129"]="c", ["\196\153"]="e",
    ["e\204\168"]="e", ["\197\130"]="l", ["\197\132"]="n", ["n\204\129"]="n", ["\195\179"]="o",
    ["o\204\129"]="o", ["\197\155"]="s", ["s\204\129"]="s", ["\197\186"]="z", ["z\204\129"]="z",
    ["\197\188"]="z", ["z\204\135"]="z", ["\196\132"]="A", ["A\204\168"]="A", ["\196\134"]="C",
    ["C\204\129"]="C", ["\196\152"]="E", ["E\204\168"]="E", ["\197\129"]="L", ["\197\131"]="N",
    ["N\204\129"]="N", ["\195\147"]="O", ["O\204\129"]="O", ["\197\154"]="S", ["S\204\129"]="S",
    ["\197\185"]="Z", ["Z\204\129"]="Z", ["\197\187"]="Z", ["Z\204\135"]="Z"
}
local function ascii(s)
    for k,v in pairs(pl) do s = s:gsub(k, v) end
    return s
end
local function norm(s) return ascii(trim(s)):lower() end
local function slug(s)
    return (norm(s):gsub("[^a-z0-9_-]+", "-"):gsub("^[-_]+", ""):gsub("[-_]+$", "")):sub(1, 80)
end
local function clean(s)
    return (s:gsub("^\239\187\191", ""):gsub("\r\n", "\n"):gsub("\r", "\n"))
end
local function lines(s)
    local result = {}
    s = ascii(clean(s))
    if s:sub(-1) == "\n" then s = s:sub(1, -2) end
    for line in (s .. "\n"):gmatch("(.-)\n") do result[#result+1] = line end
    return result
end
local function message(text)
    echo("\n[SPIEWNIK] " .. ascii(tostring(text)) .. "\n")
end
local function path(name) return S.folder .. "/" .. name end
local function attr(p)
    if fs.symlinkattributes then return fs.symlinkattributes(p) end
    return fs.attributes(p)
end
local function ensureFolder()
    local a = fs.attributes(S.folder)
    if a then
        if a.mode == "directory" then return true end
        return nil, "Sciezka nie jest folderem: " .. S.folder
    end
    local ok, err = fs.mkdir(S.folder)
    if not ok then return nil, "Nie mozna utworzyc folderu: " .. tostring(err) end
    return true
end
local function readFile(file)
    local a = attr(file)
    if not a or a.mode ~= "file" then return nil, "Nie jest zwyklym plikiem: " .. file end
    if a.size and a.size > S.maxBytes then return nil, "Plik przekracza 128 KB." end
    local f, err = io.open(file, "rb")
    if not f then return nil, err end
    local content = f:read(S.maxBytes + 1)
    f:close()
    content = content or ""
    if #content > S.maxBytes then return nil, "Plik przekracza 128 KB." end
    return content
end
local function titleOf(text, fallback)
    for _,line in ipairs(lines(text)) do
        local title = trim(line):match("^#%s+(.+)$")
        if title then return trim(title) end
    end
    return ascii(fallback or "")
end

-- Parser: zwykle linie sa tekstem; nie wykonuje Lua ani aliasow.
-- delay jest czasem PRZED danym poleceniem, w sekundach.
function S.parse(content, fallback)
    if type(content) ~= "string" then return nil, "Brak tekstu piesni." end
    if #content > S.maxBytes then return nil, "Plik przekracza 128 KB." end
    if content:find("[%z\1-\8\11\12\14-\31\127]") then return nil, "Niedozwolony znak sterujacy w pliku." end
    local result = { title = ascii(fallback or "Bez tytulu"), events = {}, duration = 0 }
    local tempo, stanza = 1.4, 2.4
    local explicit, separator, hasTitle = nil, false, false
    local allowed = {zanuc=true, zagwizdz=true, powiedz=true, krzyknij=true}
    local function fail(n, why) return nil, "Linia " .. n .. ": " .. why end
    for n, raw in ipairs(lines(content)) do
        local line = trim(raw)
        local title = line:match("^#%s+(.+)$")
        if line == "" then
            if #result.events > 0 then separator = true end
        elseif title then
            if not hasTitle then result.title, hasTitle = trim(title), true end
            if #result.events > 0 then separator = true end
        elseif line:match("^##+%s") then
            if #result.events > 0 then separator = true end
        elseif line:match("^<!%-%-.-%-%->$") then
            -- jednoliniowy komentarz
        elseif line:sub(1,1) == "@" then
            local key, value = line:match("^@([a-z]+)%s+(.+)$")
            if not key then return fail(n, "Oczekiwano @tempo, @zwrotka lub @pauza i liczby.") end
            value = tonumber((trim(value):gsub(",", ".")))
            if key ~= "tempo" and key ~= "zwrotka" and key ~= "pauza" then
                return fail(n, "Nieznana dyrektywa @" .. key)
            end
            if not value or value ~= value or value < 0.6 or value > 120 then
                return fail(n, "Opoznienie musi wynosic od 0,6 do 120 sekund.")
            end
            if key == "tempo" then tempo = value
            elseif key == "zwrotka" then stanza = value
            else explicit = value end
        else
            local cmd
            if line:sub(1,1) == "!" then
                local verb, arg = line:match("^!([a-z]+)%s*(.*)$")
                if not verb or not allowed[verb] then
                    return fail(n, "Dozwolone: !zanuc, !zagwizdz, !powiedz, !krzyknij.")
                end
                arg = trim(arg)
                if (verb == "powiedz" or verb == "krzyknij") and arg == "" then
                    return fail(n, "Brak tekstu po !" .. verb)
                end
                cmd = verb .. (arg ~= "" and (" " .. arg) or "")
            else
                cmd = "powiedz " .. line
            end
            cmd = ascii(cmd)
            local wait = explicit or (#result.events == 0 and 0 or (separator and stanza or tempo))
            result.events[#result.events+1] = {command=cmd, delay=wait, line=n}
            result.duration = result.duration + wait
            if #result.events > S.maxCommands then return fail(n, "Maksymalnie 300 polecen w jednej piesni.") end
            explicit, separator = nil, false
        end
    end
    if #result.events == 0 then return nil, "Piesn nie zawiera zadnych wersow ani polecen." end
    return result
end

function S.scan()
    local ok, err = ensureFolder()
    if not ok then return nil, err end
    local songs = {}
    local success, problem = pcall(function()
        for name in fs.dir(S.folder) do
            local ext = name:lower():match("%.([a-z]+)$")
            if ext == "txt" or ext == "md" then
                local a = attr(path(name))
                if a and a.mode == "file" then
                    local text, readErr = readFile(path(name))
                    local id = name:sub(1, -#ext-2)
                    local song = {name=name, id=id, path=path(name), title=id}
                    if text then
                        song.title = titleOf(text, id)
                    else song.error = readErr end
                    songs[#songs+1] = song
                end
            end
        end
    end)
    if not success then return nil, tostring(problem) end
    table.sort(songs, function(a,b)
        local x,y = norm(a.name), norm(b.name)
        if x == y then return a.name < b.name end
        return x < y
    end)
    return songs
end

function S.resolve(query)
    query = trim(query)
    local songs, err = S.scan()
    if not songs then return nil, err end
    if query == "" then return nil, "Podaj numer, nazwe pliku lub tytul piesni." end
    local n = query:match("^%d+$") and tonumber(query)
    if n and songs[n] then return songs[n] end
    local q = norm(query)
    for _,song in ipairs(songs) do if norm(song.name) == q then return song end end
    local hits = {}
    for _,song in ipairs(songs) do
        if norm(song.id) == q or norm(song.title) == q then hits[#hits+1] = song end
    end
    if #hits == 1 then return hits[1] end
    if #hits > 1 then return nil, "Niejednoznaczna nazwa. Wybierz numer z listy." end
    return nil, "Nie znaleziono piesni: " .. query
end

function S.list()
    local songs, err = S.scan()
    if not songs then message(err); return end
    message("Piesni (" .. #songs .. "):")
    if #songs == 0 then
        echo("  Brak piesni. Uzyj /spiewnik stworz\n")
        return
    end
    for i, song in ipairs(songs) do
        echo(string.format("  %2d. %s  [%s]", i, ascii(song.title), ascii(song.name)))
        if song.error then echo(" (blad odczytu)")
        elseif type(echoLink) == "function" then
            local name = song.name
            echo("  ")
            echoLink("[spiewaj]", function() S.play(name) end, "Zaspiewaj piesn")
            echo(" ")
            echoLink("[edytuj]", function() S.edit(name) end, "Edytuj piesn")
        end
        echo("\n")
    end
end

function S.stop(quiet)
    local active = S.playing ~= nil
    S.playing = nil
    if S.timer then pcall(killTimer, S.timer); S.timer = nil end
    if not quiet then message(active and "Spiewanie przerwane." or "Nie spiewasz zadnej piesni.") end
end

function S.play(query)
    if S.playing then message("Juz spiewasz. Uzyj /spiewnik stop."); return end
    local song, err = S.resolve(query)
    if not song then message(err); return end
    local text
    text, err = readFile(song.path)
    if not text then message(err); return end
    local parsed
    parsed, err = S.parse(text, song.id)
    if not parsed then message(err); return end
    local job = {song=parsed, index=1}
    S.playing = job
    message("Spiewasz: " .. parsed.title .. " (" .. #parsed.events .. " wersow/polecen, ok. " .. math.ceil(parsed.duration) .. " s)")
    local function step()
        if S.playing ~= job then return end
        S.timer = nil
        local ev = parsed.events[job.index]
        local ok, sendErr = pcall(send, ev.command, false)
        if not ok then S.stop(true); message("Blad wysylania: " .. tostring(sendErr)); return end
        if S.playing ~= job then return end
        job.index = job.index + 1
        local following = parsed.events[job.index]
        if following then
            local timer, timerErr = tempTimer(following.delay, step)
            S.timer = timer
            if not timer then S.stop(true); message("Blad timera: " .. tostring(timerErr)) end
        else
            S.playing = nil
            message("Piesn zakonczona.")
        end
    end
    local first = parsed.events[1].delay
    if first > 0 then
        local timer, timerErr = tempTimer(first, step)
        S.timer = timer
        if not timer then S.stop(true); message("Blad timera: " .. tostring(timerErr)) end
    else step() end
end

-- Zapisywanie w tym samym katalogu, z kontrola zmian zewnetrznych.
local counter = 0
local function spareFile(suffix)
    local p
    repeat
        counter = counter + 1
        p = path(".spiewnik-" .. os.time() .. "-" .. counter .. suffix)
    until not attr(p)
    return p
end
local function writeSong(name, text, original)
    text = ascii(text)
    local target = path(name)
    local ok, err = ensureFolder()
    if not ok then return nil, err end
    if original ~= nil then
        local current, readErr = readFile(target)
        if not current then return nil, "Plik zniknal lub jest niedostepny: " .. tostring(readErr) end
        if current ~= original then return nil, "Plik zmienil sie na dysku. Skopiuj szkic i otworz go ponownie." end
    elseif attr(target) then return nil, "Plik juz istnieje: " .. name end

    local tmp = spareFile(".tmp")
    local f
    f, err = io.open(tmp, "wb")
    if not f then return nil, err end
    local written, writeErr = f:write(text)
    local closed, closeErr = f:close()
    if not written or not closed then
        os.remove(tmp)
        return nil, tostring(writeErr or closeErr)
    end
    -- Sprawdz jeszcze raz przed zatwierdzeniem zapisu.
    if original ~= nil then
        local current = readFile(target)
        if current ~= original then os.remove(tmp); return nil, "Plik zmienil sie na dysku." end
    elseif attr(target) then os.remove(tmp); return nil, "Plik juz istnieje: " .. name end
    ok, err = os.rename(tmp, target)
    if ok then return true end
    -- Na Windows os.rename moze nie zastapic istniejacego pliku.
    if original ~= nil then
        local backup = spareFile(".bak")
        local moved, why = os.rename(target, backup)
        if not moved then os.remove(tmp); return nil, "Nie mozna zabezpieczyc oryginalu: " .. tostring(why) end
        ok, err = os.rename(tmp, target)
        if not ok then
            local restored = os.rename(backup, target)
            os.remove(tmp)
            return nil, restored and ("Nie zapisano pliku: " .. tostring(err)) or ("Nie zapisano; oryginal zachowano tutaj: " .. backup)
        end
        os.remove(backup)
        return true
    end
    os.remove(tmp)
    return nil, err
end

-- Edytor: natywne pole wielowierszowe Geyser.TextEdit (Mudlet 4.21+).
local ui
local buildingWindow
local draft
local function escapeHtml(s)
    local out = ascii(tostring(s)):gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;"):gsub('"',"&quot;")
    return out
end
local function editorStatus(text)
    if ui then ui.status:echo(escapeHtml(text), "#eef2f4") end
end
local function draftText()
    if not draft or not ui then return nil, "Brak otwartego szkicu." end
    local text, err = ui.input:getText()
    if type(text) ~= "string" then return nil, tostring(err or "Nie mozna odczytac tekstu edytora.") end
    text = ascii(clean(text))
    if text:sub(-1) ~= "\n" then text = text .. "\n" end
    return text
end

function S.cancelDraft()
    draft = nil
    if ui then ui.window:hide() end
    message("Edytor zamkniety bez zapisywania.")
end

local function validateDraft()
    local body, err = draftText()
    if not body then editorStatus(err); message(err); return nil end
    local title = titleOf(body, draft.id or "Nowa piesn")
    local parsed, why = S.parse(body, title)
    if not parsed then editorStatus(why); message(why); return nil end
    return body, parsed
end

local function checkDraft()
    local body, parsed = validateDraft()
    if not body then return end
    editorStatus("OK: " .. #parsed.events .. " wersow/polecen, ok. " .. math.ceil(parsed.duration) .. " s.")
end

local function saveDraft()
    if not draft then return end
    local body, parsed = validateDraft()
    if not body then return end
    local name = draft.name or ((draft.id or slug(parsed.title)) .. ".txt")
    if name == ".txt" then
        editorStatus("Dodaj tytul # zawierajacy litery lub cyfry.")
        return
    end
    local ok, err = writeSong(name, body, draft.original)
    if not ok then editorStatus("Blad: " .. tostring(err)); message(err); return end
    draft = nil
    ui.window:hide()
    message("Zapisano: " .. name .. " - " .. parsed.title)
end

local function buildUI()
    if ui then return end
    assert(config.externalEditor ~= true, "Wybrano edytor systemowy.")
    assert(Geyser and Geyser.UserWindow and Geyser.TextEdit and Geyser.Label,
           "Notatnik wewnetrzny wymaga Mudleta 4.21+ (Geyser.TextEdit).")
    local suffix = tostring(os.time()) .. "_" .. tostring(math.random(10000,99999))
    local prefix = "ArkadiaSpiewnik_" .. suffix
    local w = Geyser.UserWindow:new({name=prefix, titleText="Spiewnik", x=100, y=100, width=780, height=610,
                                     autoDock=false, docked=false, restoreLayout=false})
    buildingWindow = w
    local U = {window=w}
    local function label(id, x,y,width,height, style)
        local l = Geyser.Label:new({name=prefix.."_"..id, x=x,y=y,width=width,height=height}, w)
        l:setStyleSheet(style)
        return l
    end
    local bar = [[QLabel {background:#23282d;color:#eef2f4;padding:5px;font:12px "Sans Serif";}]]
    local button = [[QLabel {background:#33434b;color:#f5f7f8;border:1px solid #53656e;border-radius:4px;padding:4px;}]]
    local accent = [[QLabel {background:#386b57;color:white;border:1px solid #5b9980;border-radius:4px;padding:4px;}]]
    U.head = label("head","1%","1%","98%","7%",bar)
    -- To NIE jest CommandLine; Enter wstawia nowa linie i nie wysyla nic do gry.
    U.input = Geyser.TextEdit:new({name=prefix.."_input",x="1%",y="9%",width="98%",height="71%"},w)
    U.input:setStyleSheet([[QPlainTextEdit, QTextEdit {background:#171d22;color:#eef2f4;border:1px solid #69818b;padding:8px;
        selection-background-color:#477b90;selection-color:#ffffff;} ]])
    U.input:setFont("Monospace")
    U.input:setFontSize(12)
    U.input:setReadOnly(false)
    U.input:setTabMovesFocus(false)
    U.input:setPlaceholder("# Tytul piesni")
    U.status = label("status","1%","81%","98%","8%",bar)
    local function btn(id, caption, x,width, cb, style)
        local b = label(id,x,"91%",width,"8%",style or button)
        b:echo(caption,"#f5f7f8","c")
        b:setClickCallback(function() if draft then cb() end end)
        U[id]=b
    end
    btn("check","Sprawdz","1%","32%",checkDraft)
    btn("save","Zapisz","34%","32%",saveDraft,accent)
    btn("cancel","Anuluj","67%","32%",S.cancelDraft)
    ui=U
    buildingWindow=nil
end

-- Otwiera rzeczywista sciezke pliku, bez polecen powloki.
local function openLocal(filename)
    if type(openWebPage) ~= "function" then return false end
    local uriPath = filename:gsub("\\","/"):gsub("[^%w%-%._~/:]", function(c) return string.format("%%%02X",c:byte()) end)
    if uriPath:sub(1,1) ~= "/" then uriPath = "/" .. uriPath end
    local ok, result = pcall(openWebPage, "file://" .. uriPath)
    return ok and result ~= false
end

function S.folderOpen()
    local ok, err = ensureFolder()
    if not ok then message(err); return end
    message(S.folder)
    openLocal(S.folder)
end

local function openExternal(filename)
    message("Otwieram plik w aplikacji systemowej: " .. filename)
    if not openLocal(filename) then
        message("Nie mozna otworzyc pliku automatycznie. Uzyj /spiewnik folder i otworz go w edytorze tekstu.")
    end
end

local function showDraft(d)
    if draft then
        if ui then ui.window:show() end
        message("Masz otwarta piesn. Zapisz ja lub uzyj /spiewnik anuluj.")
        return false
    end
    local ok, err = pcall(function()
        buildUI()
        draft = d
        ui.window:setTitle("Spiewnik - " .. ascii(d.name or "Nowa piesn"))
        ui.head:echo(escapeHtml(d.name or "Nowa piesn (nazwa z tytulu)"), "#eef2f4")
        ui.input:setText(ascii(clean(d.text or "")))
        ui.window:show()
        editorStatus("Edytuj caly tekst. Enter = nowa linia. Zapisz, aby zachowac piesn.")
    end)
    if not ok then
        local badWindow = buildingWindow or (ui and ui.window)
        if badWindow then
            pcall(function() badWindow:hide() end)
            pcall(function() badWindow:delete() end)
        end
        buildingWindow, ui, draft = nil, nil, nil
        message("Okno edytora niedostepne: " .. tostring(err))
        return false, err
    end
    return true
end
local function template(title)
    return "# " .. title .. "\n@tempo 1.4\n@zwrotka 2.4\n\n## Zwrotka 1\n!zanuc radosnie\nWpisz tutaj tekst piesni.\n\n## Refren\n!zagwizdz melodyjnie\nWpisz tutaj refren.\n"
end

function S.create(arg)
    arg = trim(arg)
    local id = arg ~= "" and slug(arg) or nil
    if arg ~= "" and id == "" then message("Podaj nazwe zawierajaca litery lub cyfry."); return end
    local ok, err = ensureFolder()
    if not ok then message(err); return end
    local name = id and (id .. ".txt") or nil
    if name and attr(path(name)) then message("Piesn juz istnieje. Uzyj /spiewnik edytuj " .. id); return end
    local text = template(arg ~= "" and arg or "Nowa piesn")
    local opened, uiError = showDraft({name=name,id=id,text=text})
    if not opened and uiError then
        -- Opcjonalny edytor zewnetrzny: utworz plik bez nadpisywania.
        name = name or ("piesn-" .. os.date("%Y%m%d-%H%M%S") .. ".txt")
        local saved, why = writeSong(name,text,nil)
        if not saved then message(why); return end
        message("Utworzono szablon: " .. path(name))
        openExternal(path(name))
    end
end
function S.edit(query)
    local song, err = S.resolve(query)
    if not song then message(err); return end
    local body
    body, err = readFile(song.path)
    if not body then message(err); return end
    local opened, uiError = showDraft({name=song.name,id=song.id,original=body,text=body})
    if not opened and uiError then
        openExternal(song.path)
    end
end
function S.help()
    message("Polecenia:")
    echo([[
  /spiewnik lista
  /spiewnik spiewaj <numer | nazwa | tytul>
  /spiewnik stworz [nazwa]
  /spiewnik edytuj <numer | nazwa | tytul>
  /spiewnik stop       - zatrzymaj spiewanie
  /spiewnik status     - aktualna piesn
  /spiewnik folder     - pokaz/otworz katalog piesni
  /spiewnik edytor     - pokaz otwarty szkic
  /spiewnik anuluj     - porzuc otwarty szkic
  /spiewnik pomoc
]])
end
function S.command(arg)
    local op, rest = trim(arg):match("^(%S+)%s*(.*)$")
    op = norm(op)
    rest = trim(rest)
    if op == "" then S.list(); S.help()
    elseif op == "lista" then S.list()
    elseif op == "spiewaj" then if rest == "" then S.list() else S.play(rest) end
    elseif op == "stworz" then S.create(rest)
    elseif op == "edytuj" then if rest == "" then S.list() else S.edit(rest) end
    elseif op == "stop" then S.stop()
    elseif op == "status" then message(S.playing and ("Spiewasz: " .. S.playing.song.title .. " (" .. (S.playing.index-1) .. "/" .. #S.playing.song.events .. ")") or "Nie spiewasz.")
    elseif op == "folder" then S.folderOpen()
    elseif op == "edytor" then if draft and ui then ui.window:show() else message("Nie ma otwartego szkicu.") end
    elseif op == "anuluj" then if draft then S.cancelDraft() else message("Nie ma otwartego szkicu.") end
    elseif op == "pomoc" or op == "help" then S.help()
    else message("Nieznane polecenie: " .. op); S.help() end
end

local sample = [==[# Gdybym byl Straznikiem!
@tempo 1.4
@zwrotka 2.4

## Zwrotka 1
!zanuc radosnie
Gdybym tylko byl Straznikiem,
Szedlbym w tunel z glosnym krzykiem.
Kazdy cios bym sparowal,
Pol druzyny uratowal!

## Zwrotka 2
!zagwizdz melodyjnie
Wytracanie piekna rzecz,
Gdy przeciwnik trzyma miecz.
Lecz kikimor caly roj
Bez oreza rusza w boj!

## Refren
Hej, zaslaniam! Hej, paruje!
Resztki zdrowia inwestuje!
Oni bija, ja obrywam,
Tak to chwale swa zdobywam!

@pauza 2.4
!krzyknij POTEGA STRAZNIKA!
]==]

function S.shutdown()
    S.stop(true)
    if S.alias then pcall(killAlias,S.alias); S.alias=nil end
    if S.disconnectId and type(killAnonymousEventHandler) == "function" then
        pcall(killAnonymousEventHandler,S.disconnectId)
    end
    if S.uninstallId and type(killAnonymousEventHandler) == "function" then
        pcall(killAnonymousEventHandler,S.uninstallId)
    end
    if ui then
        pcall(function() ui.window:hide() end)
        pcall(function() ui.window:delete() end)
    end
end

local ok, err = ensureFolder()
if ok then
    -- Przykladowa piosenka tylko przy pierwszym uruchomieniu, bez nadpisywania.
    local marker = path(".spiewnik-initialized")
    if not attr(marker) then
        if not attr(path("straznik.txt")) then writeSong("straznik.txt",sample,nil) end
        local f = io.open(marker,"wb")
        if f then f:write(S.version.."\n"); f:close() end
    end
else message(err) end
S.alias, err = tempAlias("^/spiewnik(?:[ \\t]+(.*))?$", function() S.command(matches[2] or "") end)
if not S.alias then message("Nie udalo sie zarejestrowac aliasu: " .. tostring(err)) end
if type(registerAnonymousEventHandler) == "function" then
    S.disconnectId = registerAnonymousEventHandler("sysDisconnectionEvent", function() S.stop(true) end)
    S.uninstallId = registerAnonymousEventHandler("sysUninstallPackage", function(_, name)
        if name == "spiewnik" or name == "spiewnik-v1.1.0" then S.shutdown() end
    end)
end
message("v" .. S.version .. " - /spiewnik")
