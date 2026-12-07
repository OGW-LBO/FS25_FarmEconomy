-- AOFuhrparkSeite.lua
-- HTML-Seite zur Fuhrpark-Datei eines Hofs: Kacheln, Kosten je Maschine als
-- Balken und die Tabelle aller Fahrzeuge. Liegt neben der XML.
-- OGW

AOFuhrparkSeite = {}

AOFuhrparkSeite.TOP = 15
AOFuhrparkSeite.MIN_STUNDEN = 1

local BREITE = 980

local function ganz(wert)
    return math.floor((wert or 0) + 0.5)
end

local function t(schluessel)
    if AOSettingsPage ~= nil and AOSettingsPage.getText ~= nil then
        return AOSettingsPage.getText(schluessel)
    end
    return schluessel
end

local function tf(schluessel, ...)
    local vorlage = t(schluessel)
    local anzahl = select(2, string.gsub(vorlage, "%%s", ""))
    if anzahl == select("#", ...) then
        return string.format(vorlage, ...)
    end
    return vorlage .. " " .. table.concat({ ... }, " ")
end

local function esc(text)
    local s = tostring(text or "")
    s = string.gsub(s, "&", "&amp;")
    s = string.gsub(s, "<", "&lt;")
    s = string.gsub(s, ">", "&gt;")
    s = string.gsub(s, '"', "&quot;")
    return s
end

local function geld(wert)
    if wert == nil then
        return "-"
    end
    return AgrarOekonomie.formatGeld(wert)
end

local function zahl(wert, stellen)
    if g_i18n ~= nil and g_i18n.formatNumber ~= nil then
        local txt = g_i18n:formatNumber(wert, stellen or 0)
        if type(txt) == "string" then
            return txt
        end
    end
    return string.format("%." .. tostring(stellen or 0) .. "f", wert)
end

local function index(liste)
    local i = {}
    for n, feld in ipairs(liste) do
        i[type(feld) == "table" and feld[1] or feld] = n
    end
    return i
end

local function kategorieTitel(name)
    if name == nil or name == "" then
        return "-"
    end
    if g_storeManager ~= nil and g_storeManager.getCategoryByName ~= nil then
        local kat = g_storeManager:getCategoryByName(name)
        if type(kat) == "table" and type(kat.title) == "string" and kat.title ~= "" then
            return kat.title
        end
    end
    return name
end

local function monatsName(nr)
    if AOBericht ~= nil and AOBericht.monatsName ~= nil then
        return AOBericht.monatsName(nr)
    end
    return tostring(nr)
end

function AOFuhrparkSeite.aufbereiten(bericht)
    local iT = index(AOFuhrparkExport.FZ_TEXT)
    local iZ = index(AOFuhrparkExport.FZ_ZAHL)
    local iK = index(AOFuhrparkExport.KOSTEN_ZAHL)

    local liste = {}
    local mitKosten = false
    for _, zeile in ipairs(bericht.fahrzeuge or {}) do
        local f = {
            name        = zeile.t[iT.name] or "?",
            kategorie   = kategorieTitel(zeile.t[iT.kategorie]),
            geleast     = zeile.t[iT.status] == "geleast",
            alter       = zeile.z[iZ.alterMonate] or 0,
            stunden     = zeile.z[iZ.betriebsstunden] or 0,
            kaufpreis   = zeile.z[iZ.kaufpreis] or 0,
            zeitwert    = zeile.z[iZ.zeitwert] or 0,
            zustand     = zeile.z[iZ.zustand] or 0,
            reparaturen = zeile.z[iZ.reparaturen] or 0,
            konten      = {},
        }
        for _, k in ipairs(zeile.kosten or {}) do
            local wahl = AOFuhrparkExport.ZEITRAEUME[k.zeitraum]
            if wahl ~= nil then
                local jeStunde = k.z[iK.jeStunde]
                if (k.z[iK.betriebsstunden] or 0) < AOFuhrparkSeite.MIN_STUNDEN then
                    jeStunde = nil
                end
                f.konten[wahl] = {
                    wertverlust = k.z[iK.wertverlust] or 0,
                    reparatur   = k.z[iK.reparatur] or 0,
                    kraftstoff  = k.z[iK.kraftstoff] or 0,
                    unterhalt   = k.z[iK.fuhrparkKosten] or 0,
                    leasing     = k.z[iK.leasing] or 0,
                    summe       = k.z[iK.summe] or 0,
                    jeStunde    = (jeStunde ~= nil and jeStunde >= 0) and jeStunde or nil,
                }
                mitKosten = true
            end
        end
        table.insert(liste, f)
    end
    table.sort(liste, function(a, b)
        local ka, kb = string.lower(a.kategorie), string.lower(b.kategorie)
        if ka ~= kb then
            return ka < kb
        end
        return string.lower(a.name) < string.lower(b.name)
    end)
    return liste, mitKosten
end

AOFuhrparkSeite.ARTEN = {
    { id = "wertverlust", text = "ao_fp_sWert" },
    { id = "reparatur",   text = "ao_fp_sRep" },
    { id = "kraftstoff",  text = "ao_fp_sSprit" },
    { id = "unterhalt",   text = "ao_fp_sUnterhalt" },
    { id = "leasing",     text = "ao_fp_sLeasing" },
}

local function balkenPfad(x, y, b, h, rund)
    if b <= 0 then
        return ""
    end
    local r = math.min(4, b, h / 2)
    if not rund or r <= 0 then
        return string.format('M%.1f %.1fh%.1fv%.1fh%.1fz', x, y, b, h, -b)
    end
    return string.format('M%.1f %.1fh%.1fa%.1f %.1f 0 0 1 %.1f %.1fv%.1fa%.1f %.1f 0 0 1 %.1f %.1fh%.1fz',
        x, y, b - r, r, r, r, r, h - 2 * r, r, r, -r, r, -(b - r))
end

function AOFuhrparkSeite.kostenDiagramm(liste)
    local mit = {}
    for _, f in ipairs(liste) do
        local k = f.konten.jahr
        if k ~= nil and k.summe > 0.5 then
            table.insert(mit, f)
        end
    end
    if #mit == 0 then
        return "", 0
    end
    table.sort(mit, function(a, b) return a.konten.jahr.summe > b.konten.jahr.summe end)
    local anzahl = math.min(AOFuhrparkSeite.TOP, #mit)

    local zeilenhoehe, dicke = 30, 16
    local labelBreite, wertBreite = 230, 170
    local pw = BREITE - labelBreite - wertBreite
    local maxwert = mit[1].konten.jahr.summe
    local teile = {}

    for i = 1, anzahl do
        local f = mit[i]
        local k = f.konten.jahr
        local y = 4 + (i - 1) * zeilenhoehe
        local name = f.name
        if utf8Strlen ~= nil and utf8Substr ~= nil and utf8Strlen(name) > 30 then
            name = utf8Substr(name, 0, 29) .. "…"
        end
        table.insert(teile, string.format('<text x="%d" y="%.1f" class="kat"><title>%s</title>%s</text>',
            labelBreite - 12, y + dicke / 2 + 4, esc(f.name), esc(name)))

        local letzte = nil
        for n, art in ipairs(AOFuhrparkSeite.ARTEN) do
            if (k[art.id] or 0) > 0 then
                letzte = n
            end
        end
        local x = labelBreite
        for n, art in ipairs(AOFuhrparkSeite.ARTEN) do
            local wert = k[art.id] or 0
            if wert > 0 then
                local b = math.max(wert / maxwert * pw, 4)
                local sichtbar = b
                if n ~= letzte and b > 3 then
                    sichtbar = b - 2
                end
                table.insert(teile, string.format('<path d="%s" style="fill:var(--c-%d)"><title>%s</title></path>',
                    balkenPfad(x, y, sichtbar, dicke, n == letzte), n,
                    esc(f.name .. ": " .. t(art.text) .. " " .. geld(wert))))
                x = x + b
            end
        end

        local wert = geld(k.summe)
        if k.jeStunde ~= nil then
            wert = wert .. "  ·  " .. geld(k.jeStunde) .. t("ao_fp_proStunde")
        end
        table.insert(teile, string.format('<text x="%.1f" y="%.1f" class="wert">%s</text>',
            x + 10, y + dicke / 2 + 4, esc(wert)))
    end

    local hoehe = 8 + anzahl * zeilenhoehe
    return string.format('<svg viewBox="0 0 %d %d" role="img">%s</svg>', BREITE, ganz(hoehe), table.concat(teile)), anzahl
end

local function legende()
    local teile = {}
    for n, art in ipairs(AOFuhrparkSeite.ARTEN) do
        table.insert(teile, string.format(
            '<span><span class="punktfarbe" style="background:var(--c-%d)"></span>%s</span>', n, esc(t(art.text))))
    end
    return '<div class="legende">' .. table.concat(teile) .. "</div>"
end

local function kachel(label, wert, held)
    return string.format('<div class="kachel%s"><div class="lab">%s</div><div class="val">%s</div></div>',
        held and " held" or "", esc(label), esc(wert))
end

function AOFuhrparkSeite.tabelle(liste, mitKosten)
    local kopf = { "ao_fp_spName", "ao_fp_spKat", "ao_fp_spStatus", "ao_fp_spAlter", "ao_fp_spStunden",
        "ao_fp_spKauf", "ao_fp_spZeit", "ao_fp_spZustand", "ao_fp_spRep" }
    if mitKosten then
        table.insert(kopf, "ao_fp_spKostenJahr")
        table.insert(kopf, "ao_fp_spJeStunde")
        table.insert(kopf, "ao_fp_spKostenGesamt")
    end
    local th = {}
    for _, k in ipairs(kopf) do
        table.insert(th, "<th>" .. esc(t(k)) .. "</th>")
    end

    local reihen = {}
    local summe = { stunden = 0, kauf = 0, zeit = 0, jahr = 0, gesamt = 0 }
    for _, f in ipairs(liste) do
        local zellen = {
            esc(f.name), esc(f.kategorie),
            esc(t(f.geleast and "ao_fp_geleast" or "ao_fp_eigen")),
            esc(tf("ao_fp_monate", tostring(ganz(f.alter)))),
            esc(zahl(f.stunden, 1)), esc(geld(f.kaufpreis)),
            esc(f.geleast and "-" or geld(f.zeitwert)),
            esc(tostring(ganz(f.zustand)) .. " %"), esc(tostring(ganz(f.reparaturen))),
        }
        if mitKosten then
            local j, g = f.konten.jahr, f.konten.gesamt
            table.insert(zellen, esc(j ~= nil and geld(j.summe) or "-"))
            table.insert(zellen, esc(j ~= nil and j.jeStunde ~= nil and geld(j.jeStunde) or "-"))
            table.insert(zellen, esc(g ~= nil and geld(g.summe) or "-"))
            summe.jahr = summe.jahr + (j ~= nil and j.summe or 0)
            summe.gesamt = summe.gesamt + (g ~= nil and g.summe or 0)
        end
        summe.stunden = summe.stunden + f.stunden
        summe.kauf = summe.kauf + f.kaufpreis
        if not f.geleast then
            summe.zeit = summe.zeit + f.zeitwert
        end
        table.insert(reihen, "<tr><td>" .. table.concat(zellen, "</td><td>") .. "</td></tr>")
    end

    local fuss = { esc(t("ao_fp_summe")), "", "", "", esc(zahl(summe.stunden, 1)), esc(geld(summe.kauf)),
        esc(geld(summe.zeit)), "", "" }
    if mitKosten then
        table.insert(fuss, esc(geld(summe.jahr)))
        table.insert(fuss, "")
        table.insert(fuss, esc(geld(summe.gesamt)))
    end
    table.insert(reihen, '<tr class="sum"><td>' .. table.concat(fuss, "</td><td>") .. "</td></tr>")

    return '<div class="rollen"><table><thead><tr>' .. table.concat(th) .. "</tr></thead><tbody>"
        .. table.concat(reihen) .. "</tbody></table></div>", summe
end

local CSS = [==[
:root{color-scheme:light;
 --plane:#f9f9f7;--surface:#fcfcfb;--ink:#0b0b0b;--ink2:#52514e;--muted:#898781;
 --grid:#e1e0d9;--basis:#c3c2b7;--rahmen:rgba(11,11,11,.10);
 --c-1:#2a78d6;--c-2:#eb6834;--c-3:#1baf7a;--c-4:#eda100;--c-5:#e87ba4;}
@media (prefers-color-scheme:dark){:root:where(:not([data-theme="light"])){color-scheme:dark;
 --plane:#0d0d0d;--surface:#1a1a19;--ink:#f0efec;--ink2:#c3c2b7;--muted:#898781;
 --grid:#2c2c2a;--basis:#383835;--rahmen:rgba(255,255,255,.10);
 --c-1:#3987e5;--c-2:#d95926;--c-3:#199e70;--c-4:#c98500;--c-5:#d55181;}}
*{box-sizing:border-box}
body{margin:0;padding:32px 16px 64px;background:var(--plane);color:var(--ink);
 font:15px/1.55 system-ui,-apple-system,"Segoe UI",sans-serif;}
.huelle{max-width:1060px;margin:0 auto}
h1{font-size:24px;font-weight:600;margin:0 0 4px}
.unter{color:var(--ink2);margin:0 0 28px}
.karte{background:var(--surface);border:1px solid var(--rahmen);border-radius:12px;
 padding:20px 22px 22px;margin:0 0 20px}
.karte h2{font-size:15px;font-weight:600;margin:0 0 2px}
.karte p.hin{color:var(--ink2);margin:0 0 14px;font-size:13px}
.kacheln{display:grid;grid-template-columns:repeat(auto-fit,minmax(168px,1fr));gap:12px;margin:0 0 20px}
.kachel{background:var(--surface);border:1px solid var(--rahmen);border-radius:12px;padding:16px 18px}
.kachel .lab{color:var(--ink2);font-size:13px}
.kachel .val{font-size:26px;font-weight:600;margin-top:6px;font-variant-numeric:tabular-nums}
.kachel.held{margin:0 0 12px}
.kachel.held .val{font-size:clamp(30px,4.2vw,48px);line-height:1.1;white-space:nowrap}
.punktfarbe{width:9px;height:9px;border-radius:50%;display:inline-block;flex:none}
svg{display:block;width:100%;min-width:620px;height:auto;overflow:visible}
svg path:hover{opacity:.8}
.kat{fill:var(--ink2);font-size:13px;text-anchor:end}
.wert{fill:var(--ink);font-size:12.5px;font-variant-numeric:tabular-nums}
.legende{display:flex;flex-wrap:wrap;gap:16px;margin:0 0 14px;color:var(--ink2);font-size:13px}
.legende span{display:flex;align-items:center;gap:7px}
table{border-collapse:collapse;width:100%;font-size:13.5px}
th,td{text-align:right;padding:7px 10px;border-bottom:1px solid var(--grid);
 font-variant-numeric:tabular-nums;white-space:nowrap}
th:nth-child(-n+3),td:nth-child(-n+3){text-align:left;font-variant-numeric:normal}
th{color:var(--ink2);font-weight:600;font-size:12.5px}
tbody tr:last-child td{border-bottom:none}
tr.sum td{font-weight:600;border-top:1px solid var(--basis)}
.rollen{overflow-x:auto}
footer{color:var(--muted);font-size:12.5px;margin-top:28px}
]==]

function AOFuhrparkSeite.bauen(bericht)
    local liste, mitKosten = AOFuhrparkSeite.aufbereiten(bericht)
    local tabelle, summe = AOFuhrparkSeite.tabelle(liste, mitKosten)

    local geleast = 0
    for _, f in ipairs(liste) do
        if f.geleast then
            geleast = geleast + 1
        end
    end

    local stand = string.format("%s %s, %s",
        monatsName(bericht.monat or 1), tf("ao_buch_jahr", tostring(bericht.jahr or 1)),
        tf("ao_fp_tagZeit", tostring(bericht.tag or 0), bericht.uhrzeit or ""))
    local hof = bericht.hof
    if hof == nil or hof == "" then
        hof = tf("ao_fp_hofNr", tostring(bericht.farmId or 0))
    end

    local held = kachel(t("ao_fp_kZeitwert"), geld(summe.zeit), true)
    local kacheln = {
        kachel(t("ao_fp_kKauf"), geld(summe.kauf)),
        kachel(t("ao_fp_kAnzahl"), tostring(#liste) .. (geleast > 0 and ("  (" .. tf("ao_fp_kGeleast", tostring(geleast)) .. ")") or "")),
        kachel(t("ao_fp_kStunden"), zahl(summe.stunden, 0) .. " h"),
    }
    if mitKosten then
        table.insert(kacheln, kachel(t("ao_fp_kKostenJahr"), geld(summe.jahr)))
    end

    local diagramm, anzahl = AOFuhrparkSeite.kostenDiagramm(liste)
    local karteKosten = ""
    if diagramm ~= "" then
        karteKosten = string.format('<div class="karte"><h2>%s</h2><p class="hin">%s</p>%s<div class="rollen">%s</div></div>',
            esc(t("ao_fp_kosten")), esc(tf("ao_fp_kostenHin", tostring(anzahl))), legende(), diagramm)
    end

    local inhaltTabelle = tabelle
    if #liste == 0 then
        inhaltTabelle = '<p class="hin">' .. esc(t("ao_fp_leer")) .. "</p>"
    end

    local erstellt = ""
    if getDate ~= nil then
        erstellt = getDate("%d.%m.%Y %H:%M")
    end

    local teile = {
        "<!doctype html><html><head><meta charset=\"utf-8\">",
        '<meta name="viewport" content="width=device-width,initial-scale=1">',
        "<title>", esc(t("ao_fp_titel") .. " " .. hof), "</title><style>", CSS, "</style></head><body>",
        '<div class="huelle"><h1>', esc(t("ao_fp_titel")), "</h1>",
        '<p class="unter">', esc(hof .. ", " .. stand), "</p>",
        held, '<div class="kacheln">', table.concat(kacheln), "</div>",
        karteKosten,
        '<div class="karte"><h2>', esc(t("ao_fp_alle")), '</h2><p class="hin">',
        esc(t(mitKosten and "ao_fp_alleHin" or "ao_fp_alleHinOhne")), "</p>", inhaltTabelle, "</div>",
        "<footer>", esc(tf("ao_fp_fuss", erstellt)), "</footer></div></body></html>",
    }
    return table.concat(teile)
end

function AOFuhrparkSeite.schreiben(pfad, bericht)
    if pfad == nil or bericht == nil then
        return false
    end
    if type(io) ~= "table" or type(io.open) ~= "function" then
        return false
    end
    local datei = io.open(pfad, "w")
    if datei == nil then
        return false
    end
    datei:write(AOFuhrparkSeite.bauen(bericht))
    datei:close()
    return true
end
