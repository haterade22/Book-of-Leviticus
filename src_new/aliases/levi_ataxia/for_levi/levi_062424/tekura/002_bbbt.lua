--[[mudlet
type: alias
name: bbbt
hierarchy:
- Levi_Ataxia
- Classes
- Monk
- Tekura
attributes:
  isActive: 'yes'
  isFolder: 'no'
regex: ^bb$
command: ''
packageName: ''
]]--

-- `bb`: one BACKBREAKER (BBT <t>; record 868, kb/raw/abadmin/tekura_backbreaker_868.txt: a prone target only; four in quick
-- succession kill, three on bruised ribs). Not in Bear stance and the target prone: KAI TRANSITION BEAR first (record 2354,
-- kb/raw/abadmin/kaido_transition_2354.txt: 10 kai, no balance or equilibrium; Tekura only).
-- ONE QUEUE ENTRY (wave B3, build rule 2): this sent `queue addclear free kai transition bear;bbt <t>` on every path, and
-- Mudlet splits the `;`, so on the raw path only the transition was queued and the BBT went at once, before it. With round
-- aliases (the Monk default since wave B3, ataxia/003) the same line becomes one server alias; on the raw path
-- (`aconfig rounds raw`, or the basher on) the throw is its own entry queued after the transition, in order.
-- The kai is read with ataxia_kaiAfford (monk/004); until v4.7.725 this read ataxia.vitals.class, which held kai only
-- before v4.7.419. Unknown or short kai: the BBT alone, and the reason said.
-- Any round of ours replaces a group truelock round still queued: its engine pieces are no longer charged (monk/005).
if monkGroupLock and monkGroupLock.expect then monkGroupLock.expect(nil) end
if type(target) ~= "string" or target == "" then
  ataxiaEcho("bb: no target set.")
  return
end
local stance = ataxia.vitals and ataxia.vitals.stance
local prone = tAffs and tAffs.prone
if stance ~= "Bear" and prone then
  local ok, have = false, nil
  if ataxia_kaiAfford then ok, have = ataxia_kaiAfford("transition") end
  if ok then
    if ataxia_roundMode and ataxia_roundMode() == "alias" then
      send("queue addclear free kai transition bear;bbt " .. target)
    else
      send("queue addclear free kai transition bear")
      send("queue add free bbt " .. target)
    end
    return
  end
  ataxiaEcho("bb: not in Bear stance, and KAI TRANSITION needs 10 kai (" .. (have and ("have " .. tostring(have))
    or "kai not read this session") .. "): BBT alone.")
end
send("queue addclear free bbt " .. target)
