-- The Thing: Outpost 31 Infection
-- Defibrillator Revival System (20s window), Infected-Corpse Hands-Severed 4s Trap,
-- Player 50/50 Thing-Death Outcome, and Die Now / Wait for Revival / Revive-as-Thing Prompts.

THE_THING = THE_THING or {}
THE_THING.RevivableCorpses = THE_THING.RevivableCorpses or {} -- [ragdoll] = record
THE_THING.PlayerDeathStates = THE_THING.PlayerDeathStates or {} -- [ply] = state
THE_THING.HandsSeveredActors = THE_THING.HandsSeveredActors or {} -- [ent] = dieAt

local function GetDefibWindow()
	return (THE_THING.CVars and THE_THING.CVars.DefibWindow) and THE_THING.CVars.DefibWindow:GetFloat() or 20.0
end

function THE_THING.IsCorpseRagdoll(ent)
	if not IsValid(ent) then return false end
	local cls = ent:GetClass()
	return cls == "prop_ragdoll" or cls == "hl2mp_ragdoll"
end

local function FindSafeRevivePos(basePos, fallbackPos, filterEnt)
	local candidates = {
		basePos + Vector(0, 0, 12),
		basePos + Vector(0, 0, 28),
		fallbackPos and (fallbackPos + Vector(0, 0, 12)) or nil,
		fallbackPos and (fallbackPos + Vector(0, 0, 28)) or nil,
	}
	for _, cand in ipairs(candidates) do
		if cand then
			local tr = util.TraceHull({
				start = cand,
				endpos = cand - Vector(0, 0, 40),
				mins = Vector(-16, -16, 0),
				maxs = Vector(16, 16, 72),
				filter = filterEnt,
				mask = MASK_PLAYERSOLID,
			})
			if not tr.StartSolid then
				return tr.Hit and (tr.HitPos + Vector(0, 0, 4)) or cand
			end
		end
	end
	return (fallbackPos or basePos) + Vector(0, 0, 12)
end

local function SavePlayerWeapons(ply)
	local listWeps = {}
	if not IsValid(ply) then return listWeps end
	for _, w in ipairs(ply:GetWeapons()) do
		if IsValid(w) and w:GetClass() ~= "weapon_thing_player" then
			table.insert(listWeps, {
				class = w:GetClass(),
				clip1 = math.max(0, w:Clip1()),
				clip2 = math.max(0, w:Clip2()),
				ammoName = w.Primary and w.Primary.Ammo or nil,
				ammoCount = (w.Primary and w.Primary.Ammo and w.Primary.Ammo ~= "none") and ply:GetAmmoCount(w.Primary.Ammo) or 0,
			})
		end
	end
	return listWeps
end

local function RestorePlayerWeapons(ply, savedWeps)
	if not IsValid(ply) or not istable(savedWeps) then return end
	for _, entry in ipairs(savedWeps) do
		if entry.class then
			local w = ply:Give(entry.class)
			if IsValid(w) then
				if entry.clip1 then w:SetClip1(entry.clip1) end
				if entry.clip2 then w:SetClip2(entry.clip2) end
			end
			if entry.ammoName and entry.ammoName ~= "none" and (entry.ammoCount or 0) > 0 then
				ply:SetAmmo(entry.ammoCount, entry.ammoName)
			end
		end
	end
end

local function SendDeathPrompt(ply, active, mode, timeLeft)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	net.Start("TheThing_DeathPrompt")
		net.WriteBool(active == true)
		net.WriteString(mode or "")
		net.WriteFloat(math.max(0, timeLeft or 0))
	net.Send(ply)
end

-- Check whether a corpse ragdoll is infected (disguised infected, incubating, dormant Thing corpse, or player Thing corpse!)
function THE_THING.IsCorpseInfected(rag, rec)
	if not IsValid(rag) then return false end
	if THE_THING.DormantCorpses and THE_THING.DormantCorpses[rag] then return true end
	if THE_THING.PlayDeadThings and THE_THING.PlayDeadThings[rag] then return true end
	if rec and (rec.wasInfected or rec.isThingCorpse) then return true end
	return false
end

-- 1982 Dr. Copper Defibrillator Trap: Hands severed violently, weapon disabled, dies after 4s & becomes a Thing Corpse!
function THE_THING.TriggerDefibHandsSevered(reviver, rag)
	if not SERVER or not IsValid(reviver) then return false end
	if THE_THING.HandsSeveredActors[reviver] then return false end

	local ragPos = IsValid(rag) and rag:WorldSpaceCenter() or reviver:WorldSpaceCenter()
	THE_THING.SpawnBloodBurst(ragPos, 16, 1.6)
	local roar = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	if roar then reviver:EmitSound(roar, 102, math.random(84, 104), 1.0) end
	local tear = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if tear then reviver:EmitSound(tear, 98, math.random(76, 98), 1.0) end

	-- Erupt the shocked infected corpse straight into a live Thing!
	if IsValid(rag) then
		local rec = THE_THING.RevivableCorpses[rag]
		THE_THING.RevivableCorpses[rag] = nil
		if THE_THING.DormantCorpses then THE_THING.DormantCorpses[rag] = nil end
		local spawnPos = rag:GetPos() + Vector(0, 0, 4)
		local mdl = rec and rec.model or rag:GetModel()
		rag:Remove()

		local erupted = ents.Create(THE_THING.RandomFrom({ "npc_thing_palmer", "npc_thing_norris", "npc_thing_splitface" }) or "npc_thing_palmer")
		if IsValid(erupted) then
			erupted:SetPos(spawnPos)
			erupted:SetAngles(Angle(0, math.random(0, 359), 0))
			erupted.InitialVictimModel = mdl
			erupted.StartTransforming = true
			erupted.TransformDuration = 0.9
			erupted.InitialEnemy = reviver
			erupted:Spawn()
			erupted:Activate()
		end
	end

	-- Visually sever both hands & spawn bloody flying hand gib props!
	for _, bName in ipairs({ "ValveBiped.Bip01_L_Hand", "ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_L_Forearm", "ValveBiped.Bip01_R_Forearm" }) do
		local b = reviver:LookupBone(bName)
		if b and b >= 0 then
			reviver:ManipulateBoneScale(b, Vector(0.01, 0.01, 0.01))
		end
	end
	for side = -1, 1, 2 do
		local gib = ents.Create("prop_physics")
		if IsValid(gib) then
			gib:SetModel("models/Gibs/HGIBS_rib.mdl")
			gib:SetMaterial(THE_THING.Config.Models.FleshMaterial)
			gib:SetColor(Color(168, 28, 32))
			gib:SetPos(reviver:WorldSpaceCenter() + reviver:GetRight() * (side * 12) + reviver:GetForward() * 14)
			gib:Spawn()
			gib:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
			local phys = gib:GetPhysicsObject()
			if IsValid(phys) then
				phys:SetVelocity(reviver:GetForward() * 180 + reviver:GetRight() * (side * 110) + Vector(0, 0, 140))
			end
			SafeRemoveEntityDelayed(gib, 14)
		end
	end

	THE_THING.HandsSeveredActors[reviver] = CurTime() + 4.0

	if reviver:IsPlayer() then
		reviver:SetWalkSpeed(85)
		reviver:SetRunSpeed(115)
		reviver:ViewPunch(Angle(24, math.Rand(-16, 16), 12))
		reviver:ChatPrint("[CRITICAL] THE CORPSE WAS INFECTED! YOUR HANDS WERE SEVERED — BLEEDING OUT (4s)!")
		net.Start("TheThing_HandsSeveredFX")
			net.WriteBool(true)
			net.WriteFloat(4.0)
		net.Send(reviver)
	elseif reviver:IsNPC() then
		reviver:EmitSound("vo/npc/male01/pain0" .. math.random(1, 9) .. ".wav", 94, math.random(92, 110), 1.0)
		if reviver.SetSchedule then reviver:SetSchedule(SCHED_COWER) end
		if reviver.DropWeapon and IsValid(reviver:GetActiveWeapon()) then
			reviver:DropWeapon(reviver:GetActiveWeapon())
		end
	end

	-- Die after exactly 4.0 seconds and become a Thing Corpse!
	timer.Simple(4.0, function()
		if not IsValid(reviver) then return end
		THE_THING.HandsSeveredActors[reviver] = nil
		if reviver:IsPlayer() then
			net.Start("TheThing_HandsSeveredFX")
				net.WriteBool(false)
				net.WriteFloat(0)
			net.Send(reviver)
			if reviver:Alive() then
				reviver._ForceThingCorpseOnDeath = true
				local kd = DamageInfo()
				kd:SetDamage(9999)
				kd:SetDamageType(DMG_SLASH)
				kd:SetAttacker(game.GetWorld())
				kd:SetInflictor(game.GetWorld())
				reviver:TakeDamageInfo(kd)
			end
		elseif reviver:IsNPC() and reviver:Health() > 0 then
			reviver._ForceThingCorpseOnDeath = true
			local kd = DamageInfo()
			kd:SetDamage(9999)
			kd:SetDamageType(DMG_SLASH)
			kd:SetAttacker(game.GetWorld())
			kd:SetInflictor(game.GetWorld())
			reviver:TakeDamageInfo(kd)
		end
	end)
	return true
end

-- Block firing/switching weapons while hands are severed!
hook.Add("PlayerSwitchWeapon", "TheThing_BlockSwitchHandsSevered", function(ply)
	if THE_THING.HandsSeveredActors[ply] then return true end
end)
hook.Add("StartCommand", "TheThing_BlockFireHandsSevered", function(ply, cmd)
	if THE_THING.HandsSeveredActors[ply] then
		cmd:RemoveKey(IN_ATTACK)
		cmd:RemoveKey(IN_ATTACK2)
	end
end)

-- Attempt to defibrillate any target ragdoll corpse (called by weapon_thing_defib & Doctor NPCs!)
function THE_THING.AttemptDefibCorpse(reviver, rag)
	if not SERVER or not IsValid(reviver) or not IsValid(rag) then return false, "invalid" end
	if not THE_THING.IsCorpseRagdoll(rag) then return false, "not_corpse" end

	local rec = THE_THING.RevivableCorpses[rag]
	local isInfected = THE_THING.IsCorpseInfected(rag, rec)

	-- Fire chars & neutralizes Infected/Thing corpses (and non-player corpses), while Medics can extinguish & revive clean fallen players!
	if (rag:IsOnFire() or (rec and rec.burned)) then
		if isInfected or not (rec and rec.isPlayer) then
			return false, "burned"
		else
			rag:Extinguish()
			if rec then rec.burned = false end
		end
	end

	if isInfected then
		-- Authentic 1982 shock horror: infected corpses bite off the reviver's hands!
		THE_THING.TriggerDefibHandsSevered(reviver, rag)
		return false, "infected_trap"
	end

	if not rec then return false, "expired" end
	if rec.isPlayer and (not IsValid(rec.ply) or rec.ply:Alive()) then
		THE_THING.RevivableCorpses[rag] = nil
		return false, "already_alive"
	end
	if CurTime() > (rec.expiresAt or 0) then
		THE_THING.RevivableCorpses[rag] = nil
		return false, "expired"
	end

	local rawPos = rag:GetPos()
	local pos = FindSafeRevivePos(rawPos, rec.deathPos, { rag, reviver })
	local ang = Angle(0, rag:GetAngles().y, 0)
	THE_THING.RevivableCorpses[rag] = nil
	if THE_THING.EdibleCorpses then THE_THING.EdibleCorpses[rag] = nil end

	-- Crisp electric shock spark burst right at the defibrillated chest!
	local ed = EffectData()
	ed:SetOrigin(rawPos + Vector(0, 0, 14))
	ed:SetNormal(Vector(0, 0, 1))
	ed:SetMagnitude(2)
	ed:SetScale(1.4)
	util.Effect("StunstickImpact", ed, true, true)

	rag:Remove()

	if rec.isPlayer and IsValid(rec.ply) then
		local ply = rec.ply
		THE_THING.PlayerDeathStates[ply] = nil
		SendDeathPrompt(ply, false, "", 0)
		ply:Spawn()
		ply:SetPos(pos)
		ply:SetEyeAngles(ang)
		ply:SetHealth(45)
		RestorePlayerWeapons(ply, rec.savedWeapons)
		ply:EmitSound("ambient/energy/zap" .. math.random(5, 7) .. ".wav", 86, 108, 0.9)
		local revName = (reviver:IsNPC() and THE_THING.GetSubjectName and THE_THING.GetSubjectName(reviver)) or (reviver:IsPlayer() and reviver:Nick()) or "a Medic"
		ply:ChatPrint("[REVIVED] " .. revName .. " defibrillated you back to life!")
		if THE_THING.BroadcastWitnessedTrust then
			THE_THING.BroadcastWitnessedTrust(reviver, pos, 700, 20, "Defibrillated a fallen ally", true)
		end
		return true, "revived_player"
	end

	-- Revive dead NPC right where they fell!
	local npc
	if rec.specialistRole and THE_THING.SpawnSpecialistNPC then
		npc = THE_THING.SpawnSpecialistNPC(rec.specialistRole, pos, ang)
	else
		npc = ents.Create(rec.class or "npc_citizen")
		if IsValid(npc) then
			npc:SetPos(pos)
			npc:SetAngles(ang)
			if rec.model and rec.model ~= "" then npc:SetModel(rec.model) end
			if rec.weaponClass and rec.weaponClass ~= "" then
				npc:SetKeyValue("additionalequipment", rec.weaponClass)
			end
			npc:Spawn()
			npc:Activate()
		end
	end
	if IsValid(npc) then
		npc:SetHealth(math.max(25, math.floor(npc:GetMaxHealth() * 0.45)))
		if rec.skin then npc:SetSkin(rec.skin) end
		if rec.color then npc:SetColor(rec.color) end
		npc:EmitSound("ambient/energy/zap" .. math.random(5, 7) .. ".wav", 84, 108, 0.9)
		if THE_THING.BroadcastWitnessedTrust then
			THE_THING.BroadcastWitnessedTrust(reviver, pos, 700, 20, "Defibrillated a fallen ally", true)
		end
		return true, "revived_npc"
	end
	return false, "spawn_failed"
end

-- Record non-Thing NPC corpses for the 20s defibrillator revival window
hook.Add("CreateEntityRagdoll", "TheThing_TrackRevivableNPCCorpses", function(owner, rag)
	if not IsValid(owner) or not IsValid(rag) or rag:GetClass() ~= "prop_ragdoll" then return end
	if THE_THING.IsThingMonster(owner) then return end
	if owner:IsOnFire() then return end

	local wasInf = (THE_THING.InfectedNPCs and THE_THING.InfectedNPCs[owner] ~= nil)
		or (THE_THING.DelayedInfections and THE_THING.DelayedInfections[owner] ~= nil)
		or (owner._ForceThingCorpseOnDeath == true)
	owner._ForceThingCorpseOnDeath = nil

	local wepCls = nil
	if IsValid(owner:GetActiveWeapon()) then wepCls = owner:GetActiveWeapon():GetClass() end

	THE_THING.RevivableCorpses[rag] = {
		isPlayer = false,
		class = owner:GetClass(),
		model = owner:GetModel(),
		skin = owner:GetSkin() or 0,
		color = owner:GetColor(),
		weaponClass = wepCls,
		specialistRole = owner.ThingSpecialistRole,
		wasInfected = wasInf,
		isThingCorpse = wasInf,
		deadAt = CurTime(),
		expiresAt = CurTime() + GetDefibWindow(),
		burned = false,
	}

	if wasInf and THE_THING.DormantCorpses and not THE_THING.DormantCorpses[rag] then
		THE_THING.DormantCorpses[rag] = {
			class = THE_THING.RandomFrom({ "npc_thing_assimilator", "npc_thing_palmer", "npc_thing_splitface", "npc_thing_norris" }) or "npc_thing_assimilator",
			model = owner:GetModel(),
			skin = owner:GetSkin() or 0,
			biomass = 0,
			reviveAt = CurTime() + 14.0,
			burned = false,
			warned = false,
			reviveFXSent = false,
		}
	end
end)

-- Player Death Handler: 50/50 Thing-kill outcome + Die Now / Wait for Revival / Revive-as-Thing (10s)!
hook.Add("PlayerDeath", "TheThing_RevivalAndThingCorpseDeath", function(victim, inflictor, attacker)
	if not IsValid(victim) or not victim:IsPlayer() then return end

	local forcedTC = victim._ForceThingCorpseOnDeath == true
	victim._ForceThingCorpseOnDeath = nil
	local wasInfected = forcedTC or (THE_THING.InfectedPlayers and THE_THING.InfectedPlayers[victim] ~= nil)
		or (THE_THING.DelayedInfections and THE_THING.DelayedInfections[victim] ~= nil)
	local killedByThing = forcedTC or (IsValid(attacker) and (THE_THING.IsThingMonster(attacker) or (attacker:IsPlayer() and attacker ~= victim and attacker:GetNWBool("TheThing_PlayerTransformed", false))))
	local savedWeps = SavePlayerWeapons(victim)
	local deathPos = victim:GetPos()
	local deathAng = victim:EyeAngles()
	local rag = victim:GetRagdollEntity()

	-- 50/50 Thing-kill outcome (mirrors NPCs!)
	if killedByThing and not victim:IsOnFire() and not forcedTC then
		if math.Rand(0, 1) < 0.50 then
			-- 50% CONSUMED: remove corpse, grant killer Thing +1 Biomass, allow normal respawn!
			if IsValid(rag) then rag:Remove() end
			THE_THING.SpawnBloodBurst(deathPos + Vector(0, 0, 24), 10, 1.3)
			if IsValid(attacker) and attacker.GrantConsumedBiomass then
				attacker:GrantConsumedBiomass(1)
			end
			THE_THING.PlayerDeathStates[victim] = nil
			SendDeathPrompt(victim, false, "", 0)
			victim:ChatPrint("[CONSUMED] The Thing devoured your body (+1 Biomass).")
			return
		end
		wasInfected = true
	end

	-- Replace GMod's non-interactive hl2mp_ragdoll with a real physics server prop_ragdoll so Medics, Defib SWEP & Fire work reliably!
	local oldRag = victim:GetRagdollEntity()
	if IsValid(oldRag) then oldRag:Remove() end
	-- Also clean up any hl2mp_ragdoll created right after this hook by GAMEMODE:PlayerDeath!
	timer.Simple(0, function()
		if IsValid(victim) and not victim:Alive() then
			local defaultRag = victim:GetRagdollEntity()
			if IsValid(defaultRag) and defaultRag:GetClass() == "hl2mp_ragdoll" then
				defaultRag:Remove()
			end
		end
	end)

	local rag = ents.Create("prop_ragdoll")
	if IsValid(rag) then
		rag:SetModel(victim:GetModel())
		rag:SetSkin(victim:GetSkin() or 0)
		rag:SetPos(deathPos + Vector(0, 0, 6))
		rag:SetAngles(Angle(0, deathAng.y, 0))
		rag:Spawn()
		rag:Activate()
		rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS_TRIGGER)
		local vel = victim:GetVelocity()
		for i = 0, rag:GetPhysicsObjectCount() - 1 do
			local phys = rag:GetPhysicsObjectNum(i)
			if IsValid(phys) then
				phys:SetVelocity(vel * 0.65)
			end
		end
		SafeRemoveEntityDelayed(rag, 90)
	end

	local allowPlayerReviveAsThing = (THE_THING.CVars.PlayerCorpseRevive == nil) or THE_THING.CVars.PlayerCorpseRevive:GetBool()
	local isTC = (killedByThing or forcedTC) and not victim:IsOnFire()

	if IsValid(rag) then
		THE_THING.RevivableCorpses[rag] = {
			isPlayer = true,
			ply = victim,
			deathPos = deathPos,
			savedWeapons = savedWeps,
			model = victim:GetModel(),
			wasInfected = wasInfected,
			isThingCorpse = isTC,
			deadAt = CurTime(),
			expiresAt = CurTime() + GetDefibWindow(),
			burned = false,
		}
	end

	if isTC then
		if allowPlayerReviveAsThing then
			THE_THING.PlayerDeathStates[victim] = {
				mode = "thing_corpse",
				rag = rag,
				pos = deathPos,
				ang = deathAng,
				savedWeapons = savedWeps,
				endTime = CurTime() + 10.0,
				canSkipAfter = CurTime() + 0.35,
			}
			SendDeathPrompt(victim, true, "thing_corpse", 10.0)
		elseif IsValid(rag) and THE_THING.DormantCorpses then
			-- ConVar disabled: fall back to AI Thing Corpse & normal human respawn
			THE_THING.DormantCorpses[rag] = {
				class = "npc_thing_assimilator",
				model = victim:GetModel(),
				skin = 0,
				biomass = 0,
				reviveAt = CurTime() + 10.0,
				burned = false,
				warned = false,
				reviveFXSent = false,
			}
			THE_THING.PlayerDeathStates[victim] = nil
			SendDeathPrompt(victim, false, "", 0)
		end
	else
		-- Normal death -> 20s Wait for Revival prompt!
		local win = GetDefibWindow()
		THE_THING.PlayerDeathStates[victim] = {
			mode = "revivable",
			rag = rag,
			pos = deathPos,
			ang = deathAng,
			savedWeapons = savedWeps,
			endTime = CurTime() + win,
			canSkipAfter = CurTime() + 0.35,
		}
		SendDeathPrompt(victim, true, "revivable", win)
	end
end)

-- Hold respawn while the Death Prompt timer is active unless player presses SPACE (Die Now) or timer finishes!
hook.Add("PlayerDeathThink", "TheThing_HoldDeathPromptRespawn", function(ply)
	local st = THE_THING.PlayerDeathStates[ply]
	if not st then return end
	if CurTime() < (st.endTime or 0) then
		-- Reliable server-side SPACE (IN_JUMP) "Die Now" check (works even if client button hook doesn't fire while dead!)
		if CurTime() >= (st.canSkipAfter or 0) and (ply:KeyPressed(IN_JUMP) or ply:KeyDown(IN_JUMP)) then
			if st.mode == "thing_corpse" and IsValid(st.rag) and not st.rag:IsOnFire() and THE_THING.DormantCorpses then
				THE_THING.DormantCorpses[st.rag] = {
					class = "npc_thing_assimilator",
					model = st.rag:GetModel(),
					skin = 0,
					biomass = 0,
					reviveAt = CurTime() + 10.0,
					burned = false,
					warned = false,
					reviveFXSent = false,
				}
			end
			THE_THING.PlayerDeathStates[ply] = nil
			SendDeathPrompt(ply, false, "", 0)
			ply:Spawn()
			return true
		end
		return false -- Block default click-to-respawn until player explicitly chooses Die Now or timer finishes!
	end
	if st.mode == "thing_corpse" then
		-- Check if corpse was burned before revival!
		if IsValid(st.rag) and st.rag:IsOnFire() then
			THE_THING.PlayerDeathStates[ply] = nil
			SendDeathPrompt(ply, false, "", 0)
			ply:ChatPrint("[BURNED] Your Thing Corpse was incinerated — respawning as human.")
			return
		end
		-- Revive player AS A THING right at their corpse with their held weapons!
		local rPos = IsValid(st.rag) and (st.rag:GetPos() + Vector(0, 0, 8)) or st.pos
		if IsValid(st.rag) then
			THE_THING.RevivableCorpses[st.rag] = nil
			st.rag:Remove()
		end
		THE_THING.PlayerDeathStates[ply] = nil
		SendDeathPrompt(ply, false, "", 0)
		ply:Spawn()
		ply:SetPos(rPos)
		ply:SetEyeAngles(st.ang)
		RestorePlayerWeapons(ply, st.savedWeapons)
		if THE_THING.InfectPlayer then
			THE_THING.InfectPlayer(ply, nil, true, true)
		end
		ply:ChatPrint("[REANIMATED] You revived from your Thing Corpse — with your held weapons!")
		return true
	end
	-- Normal 20s wait window expired -> allow respawn
	THE_THING.PlayerDeathStates[ply] = nil
	SendDeathPrompt(ply, false, "", 0)
end)

-- Client choice handler ("die_now")
net.Receive("TheThing_DeathPromptChoice", function(len, ply)
	if not IsValid(ply) or ply:Alive() then return end
	local choice = net.ReadString()
	local st = THE_THING.PlayerDeathStates[ply]
	if not st then return end
	if choice == "die_now" then
		if st.mode == "thing_corpse" and IsValid(st.rag) and not st.rag:IsOnFire() and THE_THING.DormantCorpses then
			-- Leave an AI Thing Corpse behind if unburned!
			THE_THING.DormantCorpses[st.rag] = {
				class = "npc_thing_assimilator",
				model = st.rag:GetModel(),
				skin = 0,
				biomass = 0,
				reviveAt = CurTime() + 10.0,
				burned = false,
				warned = false,
				reviveFXSent = false,
			}
		end
		THE_THING.PlayerDeathStates[ply] = nil
		SendDeathPrompt(ply, false, "", 0)
		ply:Spawn()
	end
end)

-- Periodic cleanup of expired / burned revivable corpses
timer.Create("TheThing_RevivableCorpseSweep", 1.0, 0, function()
	local now = CurTime()
	for rag, rec in pairs(THE_THING.RevivableCorpses) do
		if not IsValid(rag) then
			THE_THING.RevivableCorpses[rag] = nil
		elseif rag:IsOnFire() and (rec.isThingCorpse or rec.wasInfected or not rec.isPlayer) then
			rec.burned = true
		elseif not rec.isThingCorpse and now > (rec.expiresAt or 0) then
			THE_THING.RevivableCorpses[rag] = nil
		end
	end
end)

hook.Add("PlayerSpawn", "TheThing_ClearHandsSeveredOnSpawn", function(ply)
	THE_THING.HandsSeveredActors[ply] = nil
	THE_THING.PlayerDeathStates[ply] = nil
	-- Remove any stale revivable corpse record belonging to this now-living player!
	for rag, rec in pairs(THE_THING.RevivableCorpses) do
		if rec.isPlayer and rec.ply == ply then
			THE_THING.RevivableCorpses[rag] = nil
		end
	end
	SendDeathPrompt(ply, false, "", 0)
	net.Start("TheThing_HandsSeveredFX")
		net.WriteBool(false)
		net.WriteFloat(0)
	net.Send(ply)
	for i = 0, ply:GetBoneCount() - 1 do
		ply:ManipulateBoneScale(i, Vector(1, 1, 1))
	end
end)
