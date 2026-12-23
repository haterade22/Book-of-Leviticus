--[[mudlet
type: script
name: Box Echo
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Misc Scripts
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

function ataxia_boxEcho(msg, color)
	deselect()
	local colTbl = {}
	if color then
		colTbl = string.split(color, ":")
		for k = 1,2 do
			if colTbl[k] == "" then
				colTbl[k] = nil
			end
		end
		if colTbl[2] then
			bg(colTbl[2])
		end
    end
	colTbl[1] = colTbl[1] or "red"
	fg(colTbl[1])
	local mes = string.upper(msg)
	-- Twice on one row while that row (2 x length + 15) fits 110 columns, else once: at a window of 120 the doubled
	-- LEAVE alarm broke over two rows (2026-12-18, 147 and 155 columns).
	local text = mes .. " | " .. mes
	if 2*string.len(msg) + 15 > 110 then text = mes end
	local leng = string.len(text) + 8
	echo("\n ")
	echo( string.rep("-", leng+2) )
	echo(" \n|     " .. text .. "     |\n ")
	echo( string.rep("-", leng+2) )
	echo(" \n")
	resetFormat()
end