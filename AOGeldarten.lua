-- AOGeldarten.lua
-- Geldarten anderer Mods, die Farm Economy uebergehen soll. Die Liste steht in
-- modSettings/FS25_FarmEconomy/geldarten.xml; beim Speichern schreibt der
-- Server dort auch hinein, welche Geldarten er seit dem Start gesehen hat.
-- OGW

AOGeldarten = {}

AOGeldarten.LOG    = "[AgrarOekonomie] "
AOGeldarten.DATEI  = "geldarten.xml"
AOGeldarten.WURZEL = "geldarten"
AOGeldarten.MODI   = { kassenbuch = true, alles = true }

AOGeldarten.basisOrdner   = g_currentModSettingsDirectory
AOGeldarten.eintraege     = {}
AOGeldarten.ausnahmen     = {}
AOGeldarten.paare         = {}
AOGeldarten.anzahl        = 0
AOGeldarten.unlesbar      = false
AOGeldarten.gesehen       = {}
AOGeldarten.reihenfolge   = {}
AOGeldarten.speicherHook  = false
AOGeldarten.initialisiert = false

function AOGeldarten.name(moneyType)
    if moneyType == nil then
        return nil
    end
    if type(moneyType) ~= "table" then
        return tostring(moneyType)
    end
    if type(moneyType.title) == "string" and moneyType.title ~= "" then
        return moneyType.title
    end
    if type(moneyType.statistic) == "string" and moneyType.statistic ~= "" then
        return moneyType.statistic
    end
    return nil
end

local function paarSchluessel(name, statistik)
    return name .. "|" .. statistik
end

function AOGeldarten.modus(name, statistik)
    if statistik == "" then
        statistik = nil
    end
    if name ~= nil and statistik ~= nil then
        local paar = AOGeldarten.paare[paarSchluessel(name, statistik)]
        if paar ~= nil then
            return paar
        end
    end
    if name ~= nil and AOGeldarten.ausnahmen[name] ~= nil then
        return AOGeldarten.ausnahmen[name]
    end
    if statistik ~= nil then
        return AOGeldarten.ausnahmen[statistik]
    end
    return nil
end

function AOGeldarten.ausnahme(moneyType)
    if moneyType == nil or AOGeldarten.anzahl == 0 then
        return nil
    end
    return AOGeldarten.modus(AOGeldarten.name(moneyType), AgrarOekonomie.getStatistik(moneyType))
end

local function felderText(moneyType)
    if type(moneyType) ~= "table" then
        return tostring(moneyType)
    end
    local teile = {}
    for k, v in pairs(moneyType) do
        local art = type(v)
        if type(k) == "string" and (art == "string" or art == "number" or art == "boolean") then
            table.insert(teile, k .. "=" .. tostring(v))
        end
    end
    table.sort(teile)
    return table.concat(teile, ", ")
end

function AOGeldarten.merke(moneyType, betrag)
    if moneyType == nil then
        return
    end
    local e = AOGeldarten.gesehen[moneyType]
    if e == nil then
        e = {
            name      = AOGeldarten.name(moneyType) or "?",
            statistik = AgrarOekonomie.getStatistik(moneyType) or "",
            felder    = felderText(moneyType),
            buchungen = 0,
            summe     = 0,
        }
        AOGeldarten.gesehen[moneyType] = e
        table.insert(AOGeldarten.reihenfolge, e)
    end
    e.buchungen = e.buchungen + 1
    e.summe = e.summe + (tonumber(betrag) or 0)
end

local function sortierteListe()
    local liste = {}
    for _, e in ipairs(AOGeldarten.reihenfolge) do
        table.insert(liste, e)
    end
    table.sort(liste, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        end
        return a.statistik < b.statistik
    end)
    return liste
end

function AOGeldarten.pfad()
    local basis = AOGeldarten.basisOrdner
    if basis == nil then
        return nil
    end
    if string.sub(basis, -1) ~= "/" then
        basis = basis .. "/"
    end
    if createFolder ~= nil then
        createFolder(basis)
    end
    return basis .. AOGeldarten.DATEI
end

-- Datei -----------------------------------------------------------------------

function AOGeldarten.laden()
    local eintraege, ausnahmen, paare, anzahl = {}, {}, {}, 0
    local unlesbar = false
    local pfad = AOGeldarten.pfad()
    if pfad ~= nil and XMLFile ~= nil and XMLFile.loadIfExists ~= nil then
        local xml = XMLFile.loadIfExists("aoGeldartenXML", pfad)
        if xml == nil then
            if fileExists ~= nil and fileExists(pfad) then
                unlesbar = true
                Logging.warning(AOGeldarten.LOG ..
                    "geldarten.xml laesst sich nicht lesen (Tippfehler im XML?). Die Datei bleibt unveraendert, bis sie wieder lesbar ist: %s",
                    pfad)
            end
        else
            local i = 0
            while true do
                local k = string.format("%s.ausnahme(%d)", AOGeldarten.WURZEL, i)
                local name = xml:getString(k .. "#name")
                local statistik = xml:getString(k .. "#statistik")
                local aus = xml:getString(k .. "#aus")
                if name == nil and aus == nil and statistik == nil then
                    break
                end
                name = name or ""
                statistik = statistik or ""
                aus = string.lower(aus or "")
                table.insert(eintraege, { name = name, statistik = statistik, aus = aus })
                if name ~= "" and AOGeldarten.MODI[aus] then
                    if statistik ~= "" then
                        paare[paarSchluessel(name, statistik)] = aus
                    else
                        ausnahmen[name] = aus
                    end
                    anzahl = anzahl + 1
                else
                    Logging.warning(AOGeldarten.LOG ..
                        "geldarten.xml: Eintrag %d (name=\"%s\", aus=\"%s\") wird uebergangen, aus muss kassenbuch oder alles sein.",
                        i + 1, name, aus)
                end
                i = i + 1
            end
            xml:delete()
        end
    end
    AOGeldarten.unlesbar = unlesbar
    if not unlesbar then
        AOGeldarten.eintraege = eintraege
        AOGeldarten.ausnahmen = ausnahmen
        AOGeldarten.paare     = paare
        AOGeldarten.anzahl    = anzahl
    end
    return AOGeldarten.eintraege
end

function AOGeldarten.speichern()
    if not AgrarOekonomie.istServer() or XMLFile == nil then
        return false
    end
    AOGeldarten.laden()
    if AOGeldarten.unlesbar then
        return false
    end
    local pfad = AOGeldarten.pfad()
    if pfad == nil then
        return false
    end
    local w = AOGeldarten.WURZEL
    local xml = XMLFile.create("aoGeldartenXML", pfad, w)
    if xml == nil then
        return false
    end

    for i, e in ipairs(AOGeldarten.eintraege) do
        local k = string.format("%s.ausnahme(%d)", w, i - 1)
        xml:setString(k .. "#name", e.name)
        if e.statistik ~= "" then
            xml:setString(k .. "#statistik", e.statistik)
        end
        xml:setString(k .. "#aus", e.aus)
    end

    for i, e in ipairs(sortierteListe()) do
        local k = string.format("%s.gesehen.geldart(%d)", w, i - 1)
        xml:setString(k .. "#name", e.name)
        xml:setString(k .. "#statistik", e.statistik)
        xml:setInt(k .. "#buchungen", e.buchungen)
        xml:setInt(k .. "#summe", math.floor(e.summe + 0.5))
        xml:setString(k .. "#ausgenommen", AOGeldarten.modus(e.name, e.statistik) or "")
        xml:setString(k .. "#felder", e.felder)
    end
    if getDate ~= nil then
        xml:setString(w .. ".gesehen#stand", getDate("%Y-%m-%d %H:%M:%S"))
    end

    xml:save()
    xml:delete()
    return true
end

-- Konsole ---------------------------------------------------------------------

function AOGeldarten.befehl(_)
    if AgrarOekonomie ~= nil and not AgrarOekonomie.istServer() then
        return "aoGeldarten geht nur im Einzelspieler oder beim Host. Auf dem Dedicated Server steht die Liste in modSettings/FS25_FarmEconomy/geldarten.xml."
    end
    AOGeldarten.speichern()
    local zeilen = { "Geldarten seit dem Start (name | statistik | Buchungen | Summe | ausgenommen):" }
    local liste = sortierteListe()
    for _, e in ipairs(liste) do
        table.insert(zeilen, string.format("  %s | %s | %d | %.0f | %s", e.name, e.statistik, e.buchungen, e.summe,
            AOGeldarten.modus(e.name, e.statistik) or "-"))
    end
    if #liste == 0 then
        table.insert(zeilen, "  (noch keine Buchung)")
    end
    if AOGeldarten.unlesbar then
        table.insert(zeilen, "geldarten.xml laesst sich nicht lesen, es gilt der zuletzt gelesene Stand.")
    end
    table.insert(zeilen, string.format("%d Ausnahmen aktiv, Liste neu geladen aus %s", AOGeldarten.anzahl,
        tostring(AOGeldarten.pfad())))
    return table.concat(zeilen, "\n")
end

function AOGeldarten:loadMap(name)
    if AOGeldarten.initialisiert then
        return
    end
    AOGeldarten.initialisiert = true

    if addConsoleCommand ~= nil then
        addConsoleCommand("aoGeldarten", "Listet die gebuchten Geldarten und laedt geldarten.xml neu",
            "befehl", AOGeldarten)
    end
    if not AgrarOekonomie.istServer() then
        return
    end

    AOGeldarten.laden()
    if AOGeldarten.anzahl > 0 then
        Logging.info(AOGeldarten.LOG .. "geldarten.xml: %d Geldarten ausgenommen.", AOGeldarten.anzahl)
    end

    if not AOGeldarten.speicherHook and FSCareerMissionInfo ~= nil
            and FSCareerMissionInfo.saveToXMLFile ~= nil then
        FSCareerMissionInfo.saveToXMLFile = Utils.appendedFunction(
            FSCareerMissionInfo.saveToXMLFile,
            function() AOGeldarten.speichern() end)
        AOGeldarten.speicherHook = true
    end
end

function AOGeldarten:deleteMap()
    if removeConsoleCommand ~= nil then
        removeConsoleCommand("aoGeldarten")
    end
end

addModEventListener(AOGeldarten)
