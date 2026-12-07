-- AOFuhrparkExportEvent.lua
-- Anstoss vom Server an alle, Anfrage des Clients, Antwort mit den Daten des
-- eigenen Hofs. Welcher Hof, bestimmt der Server aus der Verbindung.
-- OGW

AOFuhrparkExportEvent = {}
local AOFuhrparkExportEvent_mt = Class(AOFuhrparkExportEvent, Event)

InitEventClass(AOFuhrparkExportEvent, "AOFuhrparkExportEvent")

AOFuhrparkExportEvent.ANSTOSS = 0
AOFuhrparkExportEvent.ANFRAGE = 1
AOFuhrparkExportEvent.DATEN   = 2

function AOFuhrparkExportEvent.emptyNew()
    return Event.new(AOFuhrparkExportEvent_mt)
end

function AOFuhrparkExportEvent.new(art, bericht)
    local self = AOFuhrparkExportEvent.emptyNew()
    self.art     = art or AOFuhrparkExportEvent.ANSTOSS
    self.bericht = bericht
    return self
end

function AOFuhrparkExportEvent:writeStream(streamId, connection)
    streamWriteUIntN(streamId, self.art, 2)
    if self.art ~= AOFuhrparkExportEvent.DATEN then
        return
    end

    local b = self.bericht
    streamWriteInt32(streamId, b.farmId)
    streamWriteString(streamId, b.hof or "")
    streamWriteString(streamId, b.spielstand or "")
    streamWriteInt32(streamId, b.jahr or 1)
    streamWriteInt32(streamId, b.monat or 1)
    streamWriteInt32(streamId, b.tag or 0)
    streamWriteString(streamId, b.uhrzeit or "")

    streamWriteUInt8(streamId, #AOFuhrparkExport.FZ_TEXT)
    streamWriteUInt8(streamId, #AOFuhrparkExport.FZ_ZAHL)
    streamWriteUInt8(streamId, #AOFuhrparkExport.KOSTEN_ZAHL)
    streamWriteInt32(streamId, #b.fahrzeuge)
    for _, zeile in ipairs(b.fahrzeuge) do
        for n = 1, #AOFuhrparkExport.FZ_TEXT do
            streamWriteString(streamId, zeile.t[n] or "")
        end
        for n = 1, #AOFuhrparkExport.FZ_ZAHL do
            streamWriteFloat32(streamId, zeile.z[n] or 0)
        end
        streamWriteUIntN(streamId, #zeile.kosten, 2)
        for _, kosten in ipairs(zeile.kosten) do
            streamWriteUIntN(streamId, kosten.zeitraum, 2)
            for n = 1, #AOFuhrparkExport.KOSTEN_ZAHL do
                streamWriteFloat32(streamId, kosten.z[n] or 0)
            end
        end
    end
end

function AOFuhrparkExportEvent:readStream(streamId, connection)
    self.art = streamReadUIntN(streamId, 2)

    if self.art == AOFuhrparkExportEvent.DATEN then
        local b = { fahrzeuge = {} }
        b.farmId     = streamReadInt32(streamId)
        b.hof        = streamReadString(streamId)
        b.spielstand = streamReadString(streamId)
        b.jahr       = streamReadInt32(streamId)
        b.monat      = streamReadInt32(streamId)
        b.tag        = streamReadInt32(streamId)
        b.uhrzeit    = streamReadString(streamId)

        local nText   = streamReadUInt8(streamId)
        local nZahl   = streamReadUInt8(streamId)
        local nKosten = streamReadUInt8(streamId)
        local anzahl  = streamReadInt32(streamId)
        if anzahl < 0 or anzahl > AOFuhrparkExport.MAX_FAHRZEUGE then
            Logging.warning("[AgrarOekonomie] Fuhrpark-Datei verworfen: Der Server meldet %d Fahrzeuge, erlaubt sind hoechstens %d.",
                anzahl, AOFuhrparkExport.MAX_FAHRZEUGE)
            return
        end
        for i = 1, anzahl do
            local zeile = { t = {}, z = {}, kosten = {} }
            for n = 1, nText do
                zeile.t[n] = streamReadString(streamId)
            end
            for n = 1, nZahl do
                zeile.z[n] = streamReadFloat32(streamId)
            end
            local konten = streamReadUIntN(streamId, 2)
            for j = 1, konten do
                local kosten = { zeitraum = streamReadUIntN(streamId, 2), z = {} }
                for n = 1, nKosten do
                    kosten.z[n] = streamReadFloat32(streamId)
                end
                zeile.kosten[j] = kosten
            end
            b.fahrzeuge[i] = zeile
        end

        if nText == #AOFuhrparkExport.FZ_TEXT and nZahl == #AOFuhrparkExport.FZ_ZAHL
                and nKosten == #AOFuhrparkExport.KOSTEN_ZAHL then
            self.bericht = b
        else
            Logging.warning("[AgrarOekonomie] Fuhrpark-Datei verworfen: Server und Client haben verschiedene Mod-Versionen.")
        end
    end

    self:run(connection)
end

function AOFuhrparkExportEvent:run(connection)
    -- getIsServer() == true heisst: wir sind der Client
    local empfaengerIstClient = connection:getIsServer()

    if self.art == AOFuhrparkExportEvent.ANSTOSS then
        if empfaengerIstClient then
            AOFuhrparkExport.anfordern()
        end
    elseif self.art == AOFuhrparkExportEvent.ANFRAGE then
        if not empfaengerIstClient then
            local farmId = AOFuhrparkExport.hofDerVerbindung(connection)
            if farmId ~= nil then
                connection:sendEvent(AOFuhrparkExportEvent.new(AOFuhrparkExportEvent.DATEN,
                    AOFuhrparkExport.sammeln(farmId)))
            end
        end
    elseif empfaengerIstClient and self.bericht ~= nil then
        AOFuhrparkExport.empfange(self.bericht)
    end
end
