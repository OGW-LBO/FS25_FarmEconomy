-- Parts shared by the pages the mod writes for the browser.

HtmlPage = {}

--- Width of the charts in units of the drawing.
HtmlPage.WIDTH = 980

local STYLE = [==[
:root{color-scheme:light;
 --plane:#f9f9f7;--surface:#fcfcfb;--ink:#0b0b0b;--ink2:#52514e;--muted:#898781;
 --grid:#e1e0d9;--axis:#c3c2b7;--frame:rgba(11,11,11,.10);
 --c-1:#2a78d6;--c-2:#eb6834;--c-3:#1baf7a;--c-4:#eda100;--c-5:#e87ba4;--c-6:#6250d6;--c-negative:#e34948;}
@media (prefers-color-scheme:dark){:root{color-scheme:dark;
 --plane:#0d0d0d;--surface:#1a1a19;--ink:#f0efec;--ink2:#c3c2b7;--muted:#898781;
 --grid:#2c2c2a;--axis:#383835;--frame:rgba(255,255,255,.10);
 --c-1:#3987e5;--c-2:#d95926;--c-3:#199e70;--c-4:#c98500;--c-5:#d55181;--c-6:#9085e9;--c-negative:#e66767;}}
*{box-sizing:border-box}
body{margin:0;padding:32px 16px 64px;background:var(--plane);color:var(--ink);
 font:15px/1.55 system-ui,-apple-system,"Segoe UI",sans-serif;}
main{max-width:1060px;margin:0 auto}
h1{font-size:24px;font-weight:600;margin:0 0 4px}
.subtitle{color:var(--ink2);margin:0 0 28px}
.card{background:var(--surface);border:1px solid var(--frame);border-radius:12px;
 padding:20px 22px 22px;margin:0 0 20px}
.card h2{font-size:15px;font-weight:600;margin:0 0 2px}
p.hint{color:var(--ink2);margin:0 0 14px;font-size:13px}
.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(168px,1fr));gap:12px;margin:0 0 20px}
.tile{background:var(--surface);border:1px solid var(--frame);border-radius:12px;padding:16px 18px}
.tile .label{color:var(--ink2);font-size:13px;display:flex;align-items:center;gap:7px}
.tile .number{font-size:26px;font-weight:600;margin-top:6px}
.tile.main{grid-column:span 2}
.tile.main .number{font-size:clamp(30px,4.2vw,48px);line-height:1.1;white-space:nowrap}
.dot{width:9px;height:9px;border-radius:50%;display:inline-block;flex:none}
.scroll{overflow-x:auto}
svg{display:block;width:100%;min-width:620px;height:auto;overflow:visible}
.grid{stroke:var(--grid);stroke-width:1}
.axis{stroke:var(--axis);stroke-width:1}
.tick{fill:var(--muted);font-size:11.5px;font-variant-numeric:tabular-nums}
.name{fill:var(--ink2);font-size:13px;text-anchor:end}
.value{fill:var(--ink);font-size:12.5px;font-variant-numeric:tabular-nums}
.end{text-anchor:end}.middle{text-anchor:middle}
.line{fill:none;stroke:var(--c-1);stroke-width:2;stroke-linejoin:round;stroke-linecap:round}
.point{fill:var(--c-1);stroke:var(--surface);stroke-width:2}
.legend{display:flex;flex-wrap:wrap;gap:16px;margin:12px 0 14px;color:var(--ink2);font-size:13px}
.legend span{display:flex;align-items:center;gap:7px}
table{border-collapse:collapse;width:100%;font-size:13.5px}
th,td{text-align:right;padding:7px 10px;border-bottom:1px solid var(--grid);
 font-variant-numeric:tabular-nums;white-space:nowrap}
th.text,td.text{text-align:left}
th{color:var(--ink2);font-weight:600;font-size:12.5px}
tr.sum td{font-weight:600;border-top:1px solid var(--axis)}
.negative{color:var(--c-negative)}
details{margin:0 0 20px}
summary{cursor:pointer;color:var(--ink2);font-size:14px;padding:6px 0}
footer{color:var(--muted);font-size:12.5px;margin-top:28px}
]==]

local ENTITIES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;" }

function HtmlPage.escape(text)
    return (string.gsub(tostring(text), '[&<>"]', ENTITIES))
end

local escape = HtmlPage.escape

function HtmlPage.text(key, ...)
    return escape(Formatter.format(key, ...))
end

function HtmlPage.monthAndYear(month, year)
    return Formatter.monthName(month) .. " " .. Formatter.format("ao_buch_jahr", year)
end

local function dot(color)
    return color ~= nil and string.format('<span class="dot" style="background:var(--c-%s)"></span>', color) or ""
end

function HtmlPage.tile(label, value, color, isMain)
    return string.format('<div class="tile%s"><div class="label">%s%s</div><div class="number">%s</div></div>',
        isMain and " main" or "", dot(color), escape(label), escape(value))
end

--- entries is a list of { color, text }.
function HtmlPage.legend(entries)
    local parts = {}
    for _, entry in ipairs(entries) do
        table.insert(parts, "<span>" .. dot(entry[1]) .. escape(entry[2]) .. "</span>")
    end
    return '<div class="legend">' .. table.concat(parts) .. "</div>"
end

--- Returns a titled box, or nothing without content.
function HtmlPage.card(title, hint, content)
    if content == "" then
        return ""
    end
    return string.format('<div class="card"><h2>%s</h2><p class="hint">%s</p><div class="scroll">%s</div></div>',
        escape(title), escape(hint), content)
end

--- Builds a table. numTextColumns columns on the left hold text, a row with isSum is the last.
function HtmlPage.table(headers, rows, numTextColumns)
    local function buildRow(tag, cells, class)
        local parts = {}
        for i, cell in ipairs(cells) do
            parts[i] = string.format('<%s%s>%s</%s>', tag, i <= numTextColumns and ' class="text"' or "", escape(cell), tag)
        end
        return string.format("<tr%s>%s</tr>", class, table.concat(parts))
    end
    local body = {}
    for i, row in ipairs(rows) do
        body[i] = buildRow("td", row, row.isSum and ' class="sum"' or "")
    end
    return "<table><thead>" .. buildRow("th", headers, "") .. "</thead><tbody>" .. table.concat(body) .. "</tbody></table>"
end

function HtmlPage.chart(height, parts)
    return string.format('<svg viewBox="0 0 %d %d" role="img">%s</svg>', HtmlPage.WIDTH, Formatter.round(height), table.concat(parts))
end

function HtmlPage.label(x, y, class, text)
    return string.format('<text x="%.1f" y="%.1f" class="%s">%s</text>', x, y, class, escape(text))
end

function HtmlPage.horizontalLine(x1, x2, y, class)
    return string.format('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" class="%s"/>', x1, y, x2, y, class)
end

--- Draws a bar from left to right. Only the last part of a stacked bar is round.
function HtmlPage.bar(x, y, width, height, color, title, isRound)
    local radius = isRound and math.min(4, width, height / 2) or 0
    return string.format('<path d="M%.1f %.1fh%.1fa%.1f %.1f 0 0 1 %.1f %.1fv%.1fa%.1f %.1f 0 0 1 %.1f %.1fh%.1fz" fill="var(--c-%s)">'
        .. "<title>%s</title></path>",
        x, y, width - radius, radius, radius, radius, radius, height - 2 * radius, radius, radius, -radius, radius,
        radius - width, color, escape(title))
end

--- Puts the page together. blocks is a list of finished parts.
function HtmlPage.build(title, subtitle, blocks, footer)
    return table.concat({
        '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
        "<title>", escape(title), "</title><style>", STYLE, "</style></head><body><main><h1>", escape(title), "</h1>",
        '<p class="subtitle">', escape(subtitle), "</p>", table.concat(blocks),
        "<footer>", escape(footer), "</footer></main></body></html>",
    })
end
