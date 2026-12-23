--[[mudlet
type: script
name: Save/Load functions
hierarchy:
- Levi_Ataxia
- LEVI
- Ataxia
- Ataxia
- Shaman System
attributes:
  isActive: 'yes'
  isFolder: 'no'
packageName: ''
]]--

function shaman.save()
	local temp_shaman = deepcopy(shaman)
	temp_shaman.spiritlore.attunements = {}
	temp_shaman.spiritlore.bindings = {}
	temp_shaman.spiritlore.tether = ""
	if string.char(getMudletHomeDir():byte()) == "/" then _sep = "/" else  _sep = "\\" end
	local saveFile = getMudletHomeDir() ..  _sep .. "shaman_profile.lua"

	table.save(saveFile, temp_shaman)

	-- Profile backup (re-read from file to avoid circular ref issues)
	_ataxia_backup = _ataxia_backup or {}
	_ataxia_backup.shaman = {}
	table.load(saveFile, _ataxia_backup.shaman)

	shecho("Settings saved.")
end

function shaman.load()
	if string.char(getMudletHomeDir():byte()) == "/" then _sep = "/" else  _sep = "\\" end
	local loadFile = getMudletHomeDir() ..  _sep .. "shaman_profile.lua"

	if io.exists(loadFile) then
		table.load(loadFile, shaman)
	elseif _ataxia_backup and _ataxia_backup.shaman then
		-- The main settings' merge (issue #177): the backup is data only, and a table copied whole takes our functions away.
		ataxia_mergeBackup(_ataxia_backup.shaman, shaman)
		-- shaman.save empties these two: SPIRIT BINDINGS gives them new.
		if shaman.spiritlore then shaman.spiritlore.attunements, shaman.spiritlore.bindings = {}, {} end
		shecho("Settings restored from profile backup.")
	end
	shecho("Settings loaded.")
end