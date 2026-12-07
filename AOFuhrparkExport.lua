-- AOFuhrparkExport.lua
-- Fuhrpark je Hof als XML-Momentaufnahme. Der Server legt alle Hoefe in
-- seinem modSettings-Ordner ab und schickt jedem Spieler die Daten seines
-- eigenen Hofs, der sie in seinen modSettings-Ordner schreibt.
-- Takt ueber die Einstellung fpExport.
-- OGW

AOFuhrparkExport = {}

AOFuhrparkExport.LOG     = "[AgrarOekonomie] "
AOFuhrparkExport.TAKT_MS = 5000
AOFuhrparkExport.ORDNER  = "Fuhrpark"
AOFuhrparkExport.CLIENT_ORDNER = "Mehrspieler"
AOFuhrparkExport.WURZEL  = "farmEconomyFuhrpark"
AOFuhrparkExport.MAX_FAHRZEUGE = 5000

AOFuhrparkExport.MINUTEN = { [1] = 0, [2] = 5, [3] = 15, [4] = 60 }

AOFuhrparkExport.ZEITRAEUME = { "jahr", "vorjahr", "gesamt" }
AOFuhrparkExport.FZ_TEXT = { "name", "kategorie", "datei", "id", "status", "marke", "nutzung", "angehaengtAn" }
AOFuhrparkExport.FZ_ZAHL = {
    { "alterMonate", 0 }, { "betriebsstunden", 1 }, { "kaufpreis", 0 }, { "zeitwert", 0 },
    { "zustand", 0 }, { "lackschaden", 0 }, { "reparaturen", 0 }, { "reparaturKosten", 0 },
    { "leistungPS", 0, true }, { "hoechstKmh", 0, true }, { "gewichtT", 2, true },
    { "verschmutzung", 0 },
    { "diesel", 1, true }, { "dieselProzent", 0, true }, { "adblue", 1, true }, { "adblueProzent", 0, true },
    { "strom", 1, true }, { "stromProzent", 0, true }, { "methan", 1, true }, { "methanProzent", 0, true },
    { "posX", 1 }, { "posZ", 1 },
}
AOFuhrparkExport.KOSTEN_ZAHL = {
    { "betriebsstunden", 1 }, { "tage", 0 }, { "wertverlust", 0 }, { "reparatur", 0 },
    { "kraftstoff", 0 }, { "liter", 0 }, { "fuhrparkKosten", 0 },
    { "leasing", 0 }, { "summe", 0 }, { "hektar", 2 }, { "jeStunde", 2, true }, { "jeHektar", 2, true },
    { "literJeStunde", 1, true }, { "hektarJeStunde", 2, true },
}
AOFuhrparkExport.TANKS = {
    { "diesel", "DIESEL" }, { "adblue", "DEF" }, { "strom", "ELECTRICCHARGE" }, { "methan", "METHANE" },
}
AOFuhrparkExport.MIN_STUNDEN_SCHNITT = 0.1

AOFuhrparkExport.basisOrdner  = g_currentModSettingsDirectory
AOFuhrparkExport.bereit       = false
AOFuhrparkExport.takt         = 0
AOFuhrparkExport.seitExport   = 0
AOFuhrparkExport.speicherHook = false

local function modus()
    if AgrarOekonomie == nil or AgrarOekonomie.CFG == nil then
        return 0
    end
    return math.floor(tonumber(AgrarOekonomie.CFG.fpExport) or 0)
end

local function runde(wert, stellen)
    local f = 10 ^ (stellen or 0)
    return math.floor((wert or 0) * f + 0.5) / f
end

local function spielstandName()
    local mi = g_currentMission ~= nil and g_currentMission.missionInfo or nil
    local dir = mi ~= nil and mi.savegameDirectory or nil
    if type(dir) ~= "string" or dir == "" then
        return nil
    end
    return string.match(dir, "([^/\\]+)[/\\]*$")
end

local function ordnerAnlegen(unterordner)
    local basis = AOFuhrparkExport.basisOrdner
    if basis == nil or unterordner == nil then
        return nil
    end
    if string.sub(basis, -1) ~= "/" then
        basis = basis .. "/"
    end
    local dir = basis .. AOFuhrparkExport.ORDNER
    local voll = dir .. "/" .. unterordner
    if createFolder ~= nil then
        createFolder(basis)
        createFolder(dir)
        createFolder(voll)
    end
    return voll
end

function AOFuhrparkExport.dateiPfad(dir, farmId)
    return string.format("%s/Hof_%02d.xml", dir, farmId)
end

local function hofName(farmId)
    if g_farmManager ~= nil and g_farmManager.getFarmById ~= nil then
        local farm = g_farmManager:getFarmById(farmId)
        if type(farm) == "table" and type(farm.name) == "string" then
            return farm.name
        end
    end
    return ""
end

local function spielerHoefe()
    local ids = {}
    if g_farmManager == nil or g_farmManager.getFarms == nil then
        return ids
    end
    local farms = g_farmManager:getFarms()
    if type(farms) ~= "table" then
        return ids
    end
    for _, farm in pairs(farms) do
        local id = type(farm) == "table" and farm.farmId or nil
        if type(id) == "number" and AgrarOekonomie.istSpielerFarm(id) then
            table.insert(ids, id)
        end
    end
    table.sort(ids)
    return ids
end

local function dateiName(vehicle)
    local name = vehicle.configFileName
    if type(name) ~= "string" then
        return ""
    end
    if NetworkUtil ~= nil and NetworkUtil.convertToNetworkFilename ~= nil then
        return NetworkUtil.convertToNetworkFilename(name)
    end
    return name
end

local function kategorie(vehicle)
    local item = AOMaschinen.getStoreItem(vehicle)
    if item ~= nil and type(item.categoryName) == "string" then
        return item.categoryName
    end
    return ""
end

local function zeitwert(vehicle)
    if AOMaschinen.istGeleast(vehicle) then
        return 0
    end
    if vehicle.getSellPrice ~= nil and AOMaschinen.getStoreItem(vehicle) ~= nil then
        local wert = vehicle:getSellPrice()
        if type(wert) == "number" then
            return wert
        end
    end
    return AOMaschinen.getZeitwert(vehicle)
end

local function anteil(vehicle, funktion)
    if vehicle[funktion] ~= nil then
        local wert = vehicle[funktion](vehicle)
        if type(wert) == "number" then
            return math.max(0, math.min(1, wert))
        end
    end
    return 0
end

local function zahlOder(wert)
    if type(wert) == "number" and wert == wert and wert ~= math.huge and wert ~= -math.huge then
        return wert
    end
    return nil
end

local function marke(vehicle)
    local item = AOMaschinen.getStoreItem(vehicle)
    if item == nil or item.brandIndex == nil or g_brandManager == nil or g_brandManager.getBrandByIndex == nil then
        return ""
    end
    local brand = g_brandManager:getBrandByIndex(item.brandIndex)
    if type(brand) == "table" then
        if type(brand.title) == "string" then
            return brand.title
        end
        if type(brand.name) == "string" then
            return brand.name
        end
    end
    return ""
end

local function nutzung(vehicle)
    local wurzel = vehicle.rootVehicle or vehicle
    if wurzel.getIsAIActive ~= nil and wurzel:getIsAIActive() then
        return "helfer"
    end
    if wurzel.getIsControlled ~= nil and wurzel:getIsControlled() then
        return "spieler"
    end
    return "frei"
end

local function angehaengtAn(vehicle)
    if vehicle.getAttacherVehicle == nil then
        return ""
    end
    local zug = vehicle:getAttacherVehicle()
    if type(zug) == "table" and type(zug.uniqueId) == "string" then
        return zug.uniqueId
    end
    return ""
end

local function technik(vehicle, werte)
    local item = AOMaschinen.getStoreItem(vehicle)
    werte.leistungPS = -1
    werte.hoechstKmh = -1
    local specs = item ~= nil and type(item.specs) == "table" and item.specs or nil
    if specs ~= nil and vehicle.spec_motorized ~= nil and type(vehicle.configurations) == "table"
            and Motorized ~= nil and Motorized.getSpecValuePower ~= nil then
        werte.leistungPS = zahlOder(Motorized.getSpecValuePower(item, vehicle, nil, nil, true)) or -1
    end
    if specs ~= nil then
        werte.hoechstKmh = zahlOder(specs.maxSpeed) or -1
    end
    werte.gewichtT = -1
    if vehicle.getTotalMass ~= nil then
        werte.gewichtT = zahlOder(vehicle:getTotalMass(true)) or -1
    end
    werte.verschmutzung = anteil(vehicle, "getDirtAmount") * 100

    for _, tank in ipairs(AOFuhrparkExport.TANKS) do
        werte[tank[1]] = -1
        werte[tank[1] .. "Prozent"] = -1
        local typ = FillType ~= nil and FillType[tank[2]] or nil
        if typ ~= nil and vehicle.getConsumerFillUnitIndex ~= nil and vehicle.spec_motorized ~= nil then
            local einheit = vehicle:getConsumerFillUnitIndex(typ)
            if einheit ~= nil then
                local stand = zahlOder(vehicle:getFillUnitFillLevel(einheit)) or 0
                local groesse = zahlOder(vehicle:getFillUnitCapacity(einheit)) or 0
                werte[tank[1]] = stand
                if groesse > 0 then
                    werte[tank[1] .. "Prozent"] = stand / groesse * 100
                end
            end
        end
    end

    werte.posX, werte.posZ = 0, 0
    if vehicle.rootNode ~= nil and getWorldTranslation ~= nil then
        local x, _, z = getWorldTranslation(vehicle.rootNode)
        werte.posX, werte.posZ = x or 0, z or 0
    end
end

local function kostenZeile(zeitraum, e)
    local stunden = tonumber(e.stunden) or 0
    local schnitt = AOFuhrparkExport.ZEITRAEUME[zeitraum] ~= "gesamt" and stunden >= AOFuhrparkExport.MIN_STUNDEN_SCHNITT
    local liter = tonumber(e.liter) or 0
    local flaeche = tonumber(e.flaeche) or 0
    local werte = {
        betriebsstunden = e.stunden, tage = e.tage, wertverlust = e.wertverlust,
        reparatur = e.reparatur, kraftstoff = e.sprit, liter = e.liter,
        fuhrparkKosten = e.fuhrpark, leasing = e.leasing, summe = e.summe, hektar = e.flaeche,
        jeStunde = e.proStunde or -1, jeHektar = e.proHa or -1,
        literJeStunde = (schnitt and liter > 0) and liter / stunden or -1,
        hektarJeStunde = (schnitt and flaeche > 0) and flaeche / stunden or -1,
    }
    local z = {}
    for i, feld in ipairs(AOFuhrparkExport.KOSTEN_ZAHL) do
        z[i] = tonumber(werte[feld[1]]) or 0
    end
    return { zeitraum = zeitraum, z = z }
end

function AOFuhrparkExport.fahrzeugZeile(vehicle)
    local ro = type(vehicle.roDaten) == "table" and vehicle.roDaten or {}
    local geleast = AOMaschinen.istGeleast(vehicle)
    local t = {
        name      = AOMaschinen.getName(vehicle),
        kategorie = kategorie(vehicle),
        datei     = dateiName(vehicle),
        id        = type(vehicle.uniqueId) == "string" and vehicle.uniqueId or "",
        status    = geleast and "geleast" or "eigen",
        marke     = marke(vehicle),
        nutzung   = nutzung(vehicle),
        angehaengtAn = angehaengtAn(vehicle),
    }
    local werte = {
        alterMonate     = math.floor(tonumber(vehicle.age) or 0),
        betriebsstunden = AOMaschinen.getMs(vehicle) / AOMaschinen.MS_JE_STUNDE,
        kaufpreis       = AOMaschinen.getPreis(vehicle),
        zeitwert        = zeitwert(vehicle),
        zustand         = (1 - anteil(vehicle, "getDamageAmount")) * 100,
        lackschaden     = anteil(vehicle, "getWearTotalAmount") * 100,
        reparaturen     = tonumber(ro.anzahlReparaturen) or 0,
        reparaturKosten = tonumber(ro.kostenGesamt) or 0,
    }
    technik(vehicle, werte)
    local zeile = { t = {}, z = {}, kosten = {} }
    for i, feld in ipairs(AOFuhrparkExport.FZ_TEXT) do
        zeile.t[i] = t[feld] or ""
    end
    for i, feld in ipairs(AOFuhrparkExport.FZ_ZAHL) do
        zeile.z[i] = tonumber(werte[feld[1]]) or 0
    end

    if AOMaschinen.erfassenAktiv() then
        AOMaschinen.getJahresKonto(vehicle, AOMaschinen.aktuellesJahr())
        for nr, wahl in ipairs(AOFuhrparkExport.ZEITRAEUME) do
            local e = AOMaschinen.auswerten(vehicle, wahl)
            if e ~= nil then
                table.insert(zeile.kosten, kostenZeile(nr, e))
            end
        end
    end
    return zeile
end

function AOFuhrparkExport.sammeln(farmId)
    local jahr, monat, tag, uhrzeit = AOKassenbuch.zeitstempel()
    local bericht = {
        farmId = farmId, hof = hofName(farmId), spielstand = spielstandName() or "",
        jahr = jahr or 1, monat = monat or 1, tag = tag or 0, uhrzeit = uhrzeit or "",
        fahrzeuge = {},
    }
    local vehicles = g_currentMission ~= nil and g_currentMission.vehicleSystem ~= nil
        and g_currentMission.vehicleSystem.vehicles or {}
    for _, vehicle in ipairs(vehicles) do
        if AOMaschinenMain.istErfasst(vehicle) and vehicle.ownerFarmId == farmId then
            table.insert(bericht.fahrzeuge, AOFuhrparkExport.fahrzeugZeile(vehicle))
        end
    end
    table.sort(bericht.fahrzeuge, function(a, b)
        if a.t[2] ~= b.t[2] then
            return a.t[2] < b.t[2]
        end
        return a.t[1] < b.t[1]
    end)
    local max = AOFuhrparkExport.MAX_FAHRZEUGE
    if #bericht.fahrzeuge > max then
        Logging.warning(AOFuhrparkExport.LOG .. "Fuhrpark-Datei Hof %d: %d Fahrzeuge, nur die ersten %d kommen hinein.",
            farmId, #bericht.fahrzeuge, max)
        for i = #bericht.fahrzeuge, max + 1, -1 do
            bericht.fahrzeuge[i] = nil
        end
    end
    return bericht
end

local function setzeZahl(xml, key, wert, stellen)
    if stellen == 0 then
        xml:setInt(key, math.floor(wert + 0.5))
    else
        xml:setFloat(key, runde(wert, stellen))
    end
end

function AOFuhrparkExport.schreibeDatei(pfad, bericht)
    if XMLFile == nil then
        return false
    end
    local w = AOFuhrparkExport.WURZEL
    local xml = XMLFile.create("aoFuhrparkXML", pfad, w)
    if xml == nil then
        return false
    end

    xml:setInt(w .. "#version", 1)
    xml:setInt(w .. ".hof#id", bericht.farmId)
    xml:setString(w .. ".hof#name", bericht.hof or "")
    xml:setString(w .. ".hof#spielstand", bericht.spielstand or "")
    xml:setInt(w .. ".stand#spieljahr", bericht.jahr)
    xml:setInt(w .. ".stand#monat", bericht.monat)
    xml:setInt(w .. ".stand#tag", bericht.tag)
    xml:setString(w .. ".stand#uhrzeit", bericht.uhrzeit or "")
    if getDate ~= nil then
        xml:setString(w .. ".stand#geschrieben", getDate("%Y-%m-%d %H:%M:%S"))
    end

    local summe = { eigen = 0, geleast = 0, kaufpreis = 0, zeitwert = 0, stunden = 0 }
    for i, zeile in ipairs(bericht.fahrzeuge) do
        local k = string.format("%s.fahrzeuge.fahrzeug(%d)", w, i - 1)
        for n, feld in ipairs(AOFuhrparkExport.FZ_TEXT) do
            xml:setString(k .. "#" .. feld, zeile.t[n] or "")
        end
        for n, feld in ipairs(AOFuhrparkExport.FZ_ZAHL) do
            local wert = zeile.z[n] or 0
            if not (feld[3] and wert < 0) then
                setzeZahl(xml, k .. "#" .. feld[1], wert, feld[2])
            end
        end
        for j, kosten in ipairs(zeile.kosten) do
            local kk = string.format("%s.kosten(%d)", k, j - 1)
            xml:setString(kk .. "#zeitraum", AOFuhrparkExport.ZEITRAEUME[kosten.zeitraum] or "")
            for n, feld in ipairs(AOFuhrparkExport.KOSTEN_ZAHL) do
                local wert = kosten.z[n] or 0
                if not (feld[3] and wert < 0) then
                    setzeZahl(xml, kk .. "#" .. feld[1], wert, feld[2])
                end
            end
        end

        if zeile.t[5] == "geleast" then
            summe.geleast = summe.geleast + 1
        else
            summe.eigen = summe.eigen + 1
        end
        summe.kaufpreis = summe.kaufpreis + (zeile.z[3] or 0)
        summe.zeitwert  = summe.zeitwert + (zeile.z[4] or 0)
        summe.stunden   = summe.stunden + (zeile.z[2] or 0)
    end

    xml:setInt(w .. ".fahrzeuge#anzahl", #bericht.fahrzeuge)
    xml:setInt(w .. ".fahrzeuge#eigen", summe.eigen)
    xml:setInt(w .. ".fahrzeuge#geleast", summe.geleast)
    setzeZahl(xml, w .. ".fahrzeuge#kaufpreis", summe.kaufpreis, 0)
    setzeZahl(xml, w .. ".fahrzeuge#zeitwert", summe.zeitwert, 0)
    setzeZahl(xml, w .. ".fahrzeuge#betriebsstunden", summe.stunden, 1)

    xml:save()
    xml:delete()

    if AOFuhrparkSeite ~= nil and AOFuhrparkSeite.schreiben ~= nil then
        AOFuhrparkSeite.schreiben((string.gsub(pfad, "%.xml$", ".html")), bericht)
    end
    return true
end

-- Server: alle Hoefe ablegen, dann die Spieler anstossen
function AOFuhrparkExport.schreiben()
    if not AgrarOekonomie.istServer() or g_currentMission == nil
            or g_currentMission.vehicleSystem == nil then
        return nil
    end
    local dir = ordnerAnlegen(spielstandName())
    if dir == nil then
        return nil
    end

    local ergebnis = {}
    for _, farmId in ipairs(spielerHoefe()) do
        local bericht = AOFuhrparkExport.sammeln(farmId)
        if AOFuhrparkExport.schreibeDatei(AOFuhrparkExport.dateiPfad(dir, farmId), bericht) then
            table.insert(ergebnis, { farmId = farmId, anzahl = #bericht.fahrzeuge })
        end
    end
    AOFuhrparkExport.seitExport = 0

    if g_server ~= nil and g_server.broadcastEvent ~= nil and AOFuhrparkExportEvent ~= nil then
        g_server:broadcastEvent(AOFuhrparkExportEvent.new(AOFuhrparkExportEvent.ANSTOSS))
    end
    if AgrarOekonomie.CFG.debug then
        Logging.info(AOFuhrparkExport.LOG .. "Fuhrpark-Export: %d Hoefe nach %s", #ergebnis, dir)
    end
    return ergebnis, dir
end

-- Server: welcher Hof gehoert zu dieser Verbindung
function AOFuhrparkExport.hofDerVerbindung(connection)
    if g_currentMission == nil or g_currentMission.userManager == nil
            or g_currentMission.userManager.getUserIdByConnection == nil
            or g_farmManager == nil or g_farmManager.getFarmByUserId == nil then
        return nil
    end
    local userId = g_currentMission.userManager:getUserIdByConnection(connection)
    if userId == nil then
        return nil
    end
    local farm = g_farmManager:getFarmByUserId(userId)
    if type(farm) ~= "table" or type(farm.farmId) ~= "number"
            or not AgrarOekonomie.istSpielerFarm(farm.farmId) then
        return nil
    end
    return farm.farmId
end

local function eigeneFarm()
    if g_currentMission ~= nil and g_currentMission.getFarmId ~= nil then
        local farmId = g_currentMission:getFarmId()
        if type(farmId) == "number" and AgrarOekonomie.istSpielerFarm(farmId) then
            return farmId
        end
    end
    return nil
end

-- Client: Daten des eigenen Hofs beim Server holen
function AOFuhrparkExport.anfordern()
    if AgrarOekonomie.istServer() or eigeneFarm() == nil or AOFuhrparkExportEvent == nil
            or g_client == nil or g_client.getServerConnection == nil then
        return false
    end
    local conn = g_client:getServerConnection()
    if conn == nil or conn.sendEvent == nil then
        return false
    end
    conn:sendEvent(AOFuhrparkExportEvent.new(AOFuhrparkExportEvent.ANFRAGE))
    return true
end

function AOFuhrparkExport.clientPfad(farmId)
    local dir = ordnerAnlegen(AOFuhrparkExport.CLIENT_ORDNER)
    if dir == nil then
        return nil
    end
    return AOFuhrparkExport.dateiPfad(dir, farmId)
end

-- Client: Antwort des Servers ablegen
function AOFuhrparkExport.empfange(bericht)
    if bericht == nil or bericht.farmId ~= eigeneFarm() then
        return
    end
    local pfad = AOFuhrparkExport.clientPfad(bericht.farmId)
    if pfad ~= nil and AOFuhrparkExport.schreibeDatei(pfad, bericht) then
        Logging.info(AOFuhrparkExport.LOG .. "Fuhrpark-Datei geschrieben: %s (%d Fahrzeuge und Geraete)",
            pfad, #bericht.fahrzeuge)
    end
end

function AOFuhrparkExport.beimSpeichern()
    if AOFuhrparkExport.bereit and modus() > 0 then
        AOFuhrparkExport.schreiben()
    end
end

function AOFuhrparkExport.befehl(_)
    if AgrarOekonomie ~= nil and not AgrarOekonomie.istServer() then
        if AOFuhrparkExport.anfordern() then
            return string.format("Fuhrpark angefordert, die Datei kommt nach %s",
                tostring(AOFuhrparkExport.clientPfad(eigeneFarm())))
        end
        return "Fuhrpark-Export nicht moeglich: kein eigener Hof oder keine Verbindung zum Server."
    end
    local ergebnis, dir = AOFuhrparkExport.schreiben()
    if ergebnis == nil then
        return "Fuhrpark-Export nicht moeglich: Der Spielstand wurde noch nie gespeichert."
    end
    local zeilen = { string.format("Fuhrpark-Export nach %s", dir) }
    for _, e in ipairs(ergebnis) do
        table.insert(zeilen, string.format("  Hof %d: %d Fahrzeuge und Geraete", e.farmId, e.anzahl))
    end
    if modus() == 0 then
        table.insert(zeilen, "Automatisch ist der Export aus (Einstellung Fuhrpark-Datei je Hof).")
    end
    return table.concat(zeilen, "\n")
end

function AOFuhrparkExport:loadMap(name)
    if addConsoleCommand ~= nil then
        addConsoleCommand("aoFuhrparkExport", "Schreibt den Fuhrpark des Hofs sofort als XML nach modSettings",
            "befehl", AOFuhrparkExport)
    end
    if not AgrarOekonomie.istServer() then
        return
    end

    if not AOFuhrparkExport.speicherHook and FSCareerMissionInfo ~= nil
            and FSCareerMissionInfo.saveToXMLFile ~= nil then
        FSCareerMissionInfo.saveToXMLFile = Utils.appendedFunction(
            FSCareerMissionInfo.saveToXMLFile,
            function() AOFuhrparkExport.beimSpeichern() end)
        AOFuhrparkExport.speicherHook = true
    end
    AOFuhrparkExport.bereit = true
end

function AOFuhrparkExport:update(dt)
    if not AOFuhrparkExport.bereit then
        return
    end
    AOFuhrparkExport.takt = AOFuhrparkExport.takt + dt
    if AOFuhrparkExport.takt < AOFuhrparkExport.TAKT_MS then
        return
    end
    AOFuhrparkExport.seitExport = AOFuhrparkExport.seitExport + AOFuhrparkExport.takt
    AOFuhrparkExport.takt = 0

    local minuten = AOFuhrparkExport.MINUTEN[modus()]
    if minuten == nil or minuten <= 0 then
        return
    end
    if AOFuhrparkExport.seitExport >= minuten * 60000 then
        AOFuhrparkExport.schreiben()
    end
end

function AOFuhrparkExport:deleteMap()
    AOFuhrparkExport.bereit     = false
    AOFuhrparkExport.takt       = 0
    AOFuhrparkExport.seitExport = 0
end

addModEventListener(AOFuhrparkExport)
