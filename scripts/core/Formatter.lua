-- Texts and numbers the way the game shows them.

Formatter = {}

function Formatter.money(value)
    return g_i18n:formatMoney(value or 0, 0, true, true)
end

function Formatter.signedMoney(value)
    return (value > 0 and "+" or "") .. Formatter.money(value)
end

function Formatter.number(value, precision)
    return g_i18n:formatNumber(value or 0, precision or 0)
end

function Formatter.percent(value, precision)
    return Formatter.number(value * 100, precision) .. " %"
end

--- Returns the translated text, or the key if there is none.
function Formatter.text(key)
    return g_i18n:hasText(key) and g_i18n:getText(key) or key
end

--- Fills the placeholders of a translated text.
function Formatter.format(key, ...)
    return string.format(Formatter.text(key), ...)
end

function Formatter.monthName(period)
    return g_i18n:formatPeriod(period)
end

function Formatter.round(value, step)
    step = step or 1
    return math.floor(value / step + 0.5) * step
end
