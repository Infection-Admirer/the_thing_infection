-- The Thing: Outpost 31 Infection
-- Movie-accurate combat rules: fire weakness, bullet resistance, forced reveals, and Spider-Head splits

THE_THING = THE_THING or {}
THE_THING.DormantCorpses = THE_THING.DormantCorpses or {}
THE_THING.EdibleCorpses = THE_THING.EdibleCorpses or {}
THE_THING.PendingSeveredLimbs = THE_THING.PendingSeveredLimbs or {}

local SEVERABLE_LIMB_CLASSES = {
	["npc_thing_assimilator"] = true,
	["npc_thing_palmer"] = true,
	["npc_thing_splitface"] = true,
	["npc_thing_norris"] = true,
	["npc_thing_spitter"] = true,
	["npc_thing_blair"] = true,
	["npc_thing_amalgam"] = true,
}

local LIMB_DEFS = {
	l_arm = { bit = 1, kind = "arm", anchor = "ValveBiped.Bip01_L_UpperArm", shrink = { "ValveBiped.Bip01_L_Forearm", "ValveBiped.Bip01_L_Hand" } },
	r_arm = { bit = 2, kind = "arm", anchor = "ValveBiped.Bip01_R_UpperArm", shrink = { "ValveBiped.Bip01_R_Forearm", "ValveBiped.Bip01_R_Hand" } },
	l_leg = { bit = 4, kind = "leg", anchor = "ValveBiped.Bip01_L_Thigh", shrink = { "ValveBiped.Bip01_L_Calf", "ValveBiped.Bip01_L_Foot" } },
	r_leg = { bit = 8, kind = "leg", anchor = "ValveBiped.Bip01_R_Thigh", shrink = { "ValveBiped.Bip01_R_Calf", "ValveBiped.Bip01_R_Foot" } },
}

function THE_THING.IncinerateSeveredLimb(prop)
	if not IsValid(prop) then return end
	local rec = THE_THING.PendingSeveredLimbs[prop]
	if not rec then return end
	THE_THING.PendingSeveredLimbs[prop] = nil
	prop:SetMaterial(THE_THING.Config.Models.CharMaterial)
	prop:SetColor(Color(34, 26, 24))
	if not prop:IsOnFire() then prop:Ignite(4) end
	prop:EmitSound(THE_THING.Config.Sounds.WireSizzle, 80, math.random(84, 102), 0.85)
	SafeRemoveEntityDelayed(prop, 12)
end

function THE_THING.SeverThingLimb(target, limbKey, hitPos, dmgForce, attacker)
	if not SERVER or not IsValid(target) or target:Health() <= 0 or target.HasDied then return nil end
	local def = LIMB_DEFS[limbKey]
	if not def then return nil end
	local curMask = target.GetSeveredLimbMask and target:GetSeveredLimbMask() or 0
	if bit.band(curMask, def.bit) ~= 0 then return nil end

	-- Mark limb severed & shrink distal bones
	target:SetSeveredLimbMask(bit.bor(curMask, def.bit))
	for _, bName in ipairs(def.shrink) do
		local b = target:LookupBone(bName)
		if b and b >= 0 then
			target:ManipulateBoneScale(b, Vector(0.01, 0.01, 0.01))
		end
	end

	-- Apply tactical debuff
	if def.kind == "leg" then
		target.RunSpeed = math.max(90, math.Round((target.RunSpeed or 260) * 0.80))
		target.WalkSpeed = math.max(60, math.Round((target.WalkSpeed or 120) * 0.85))
	else
		target.MeleeDamage = math.max(10, math.Round((target.MeleeDamage or 28) * 0.88))
	end

	local spawnPos = hitPos
	local ab = target:LookupBone(def.anchor)
	if ab and ab >= 0 then
		local bp = target:GetBonePosition(ab)
		if bp and bp:DistToSqr(target:GetPos()) > 1 then spawnPos = bp end
	end
	if not spawnPos or spawnPos:LengthSqr() < 1 then
		spawnPos = target:WorldSpaceCenter()
	end

	THE_THING.SpawnBloodBurst(spawnPos, 8, 1.15)
	local tear = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if tear then target:EmitSound(tear, 90, math.random(80, 108), 1.0) end
	target:EmitSound("physics/body/body_medium_break" .. math.random(2, 4) .. ".wav", 86, math.random(92, 112), 0.95)

	local mdl = (def.kind == "leg") and THE_THING.Config.Models.SeveredLimbLeg or THE_THING.Config.Models.SeveredLimbArm
	if not mdl or not util.IsValidModel(mdl) then
		mdl = "models/Gibs/Antlion_gib_medium_1.mdl"
	end

	local prop = ents.Create("prop_physics")
	if not IsValid(prop) then return nil end
	prop:SetModel(mdl)
	prop:SetPos(spawnPos + Vector(0, 0, 8))
	prop:SetAngles(Angle(math.random(-25, 25), math.random(0, 359), math.random(-35, 35)))
	if string.StartWith(string.lower(mdl), "models/gibs/") then
		prop:SetMaterial(THE_THING.Config.Models.FleshMaterial)
		prop:SetColor(Color(168, 42, 46))
	end
	prop:Spawn()
	prop:Activate()
	prop:SetCollisionGroup(COLLISION_GROUP_DEBRIS_TRIGGER)
	prop.IsThingDeadCorpse = true

	local phys = prop:GetPhysicsObject()
	if IsValid(phys) then
		phys:Wake()
		local away = (spawnPos - target:GetPos())
		away.z = 0
		if away:LengthSqr() < 1 then away = VectorRand(); away.z = 0 end
		away:Normalize()
		local push = (dmgForce and dmgForce:LengthSqr() > 1) and (dmgForce:GetNormalized() * 140) or vector_origin
		phys:SetVelocity(away * 220 + push + Vector(0, 0, 185))
		phys:AddAngleVelocity(Vector(math.Rand(-260, 260), math.Rand(-260, 260), math.Rand(-220, 220)))
	end

	THE_THING.PendingSeveredLimbs[prop] = {
		mutateAt = CurTime() + 3.0,
		limbType = def.kind,
		attacker = IsValid(attacker) and attacker or nil,
		fxSent = false,
		twitched = false,
	}
	return prop
end

local function ClampGroundedTwitch(phys, twitchVec, maxXY, maxZ, minZ)
	if not IsValid(phys) then return end
	phys:Wake()
	local v = phys:GetVelocity() * 0.25
	phys:SetVelocity(v)
	phys:ApplyForceCenter(twitchVec * phys:GetMass())
	phys:AddAngleVelocity(Vector(math.Rand(-40, 40), math.Rand(-40, 40), math.Rand(-30, 30)))
	local nv = phys:GetVelocity()
	local hSq = nv.x * nv.x + nv.y * nv.y
	if hSq > (maxXY * maxXY) then
		local s = maxXY / math.sqrt(hSq)
		nv.x = nv.x * s
		nv.y = nv.y * s
	end
	nv.z = math.Clamp(nv.z, minZ or -60, maxZ or 35)
	phys:SetVelocity(nv)
end

local function PickCorpseReviveStyle(cls)
	if cls == "npc_thing_spitter" or cls == "npc_thing_norris" or cls == "npc_thing_splitface"
		or cls == "npc_thing_spiderhead" or cls == "npc_thing_bloodcrawler" or cls == "npc_thing_severed_limb" then
		return 0 -- grounded bone-crack & blood spasm (no tentacles)
	elseif cls == "npc_thing_blair" or cls == "npc_thing_amalgam" or cls == "npc_thing_immobile" then
		return 1 -- writhing tendril burst
	end
	return math.random(0, 1) -- 50/50 for assimilator, palmer, dog, etc.
end

timer.Create("TheThing_SeveredLimbLoop", 0.2, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
		for prop, rec in pairs(THE_THING.PendingSeveredLimbs) do
			if IsValid(prop) and rec.mutateAt then rec.mutateAt = rec.mutateAt + 0.2 end
		end
		return
	end
	local now = CurTime()
	for prop, rec in pairs(THE_THING.PendingSeveredLimbs) do
		if not IsValid(prop) then
			THE_THING.PendingSeveredLimbs[prop] = nil
		elseif prop:IsOnFire() then
			THE_THING.IncinerateSeveredLimb(prop)
		else
			local rem = rec.mutateAt - now
			local pPos = prop:WorldSpaceCenter()
			if rem <= 1.8 and rem > 0 then
				if not rec.fxSent then
					rec.fxSent = true
					net.Start("TheThing_CorpseReviveFX")
						net.WriteEntity(prop)
						net.WriteFloat(rem + 0.15)
						net.WriteUInt(0, 2) -- grounded non-tentacle spasm for severed limbs
					net.Broadcast()
					local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.SpiderSkitter)
					if snd then prop:EmitSound(snd, 80, math.random(120, 148), 0.9) end
					local phys = prop:GetPhysicsObject()
					ClampGroundedTwitch(phys, VectorRand() * 18 + Vector(0, 0, 35), 50, 45, -60)
				elseif rem <= 0.8 and not rec.twitched then
					rec.twitched = true
					THE_THING.SpawnBloodBurst(pPos, 3, 0.7)
					local phys = prop:GetPhysicsObject()
					ClampGroundedTwitch(phys, VectorRand() * 18 + Vector(0, 0, 35), 50, 45, -60)
				end
			elseif rem <= 0 then
				THE_THING.PendingSeveredLimbs[prop] = nil
				local tr = util.TraceHull({
					start = pPos + Vector(0, 0, 14),
					endpos = pPos - Vector(0, 0, 180),
					mins = Vector(-10, -10, 0),
					maxs = Vector(10, 10, 18),
					filter = prop,
					mask = MASK_NPCSOLID_BRUSHONLY,
				})
				local spawnPos = tr.Hit and (tr.HitPos + Vector(0, 0, 2)) or (pPos + Vector(0, 0, 4))
				prop:Remove()

				if THE_THING.CountActiveThings() < (THE_THING.CVars.MaxThings:GetInt() + 4) then
					local limb = ents.Create("npc_thing_severed_limb")
					if IsValid(limb) then
						limb:SetPos(spawnPos)
						limb:SetAngles(Angle(0, math.random(0, 359), 0))
						limb.ForcedVisualVariant = (rec.limbType == "leg") and 2 or ((math.random(1, 2) == 1) and 1 or 3)
						limb.InitialEnemy = IsValid(rec.attacker) and rec.attacker or nil
						limb.StartTransforming = false
						limb:Spawn()
						limb:Activate()
						if limb.loco then limb.loco:SetVelocity(vector_origin) end
						THE_THING.SpawnBloodBurst(spawnPos + Vector(0, 0, 8), 5, 0.9)
						local shriek = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
						if shriek then limb:EmitSound(shriek, 84, math.random(128, 156), 0.92) end
						if THE_THING.AlertWitnessesToThing then
							THE_THING.AlertWitnessesToThing(limb, 820)
						end
					end
				end
			end
		end
	end
end)

local BREAKABLE_DOOR_CLASSES = {
	["prop_door_rotating"] = true,
	["func_door_rotating"] = true,
	["func_door"] = true,
}

function THE_THING.IsBreakableDoor(ent)
	if THE_THING.CVars.DoorBreaking and not THE_THING.CVars.DoorBreaking:GetBool() then return false end
	if not IsValid(ent) then return false end
	if not BREAKABLE_DOOR_CLASSES[ent:GetClass()] then return false end
	if ent.ThingSmashedOpen then return false end
	local name = string.lower(ent:GetName() or "")
	if name == "outpost_kennel_bolt_bar" then return false end
	return true
end

local NON_WALKABLE_DOOR_NAMES = {
	["outpost_kennel_bolt_bar"] = true,
	["outpost_lab_blast_door"] = true,
}

function THE_THING.IsNonPassageDoor(ent)
	if not IsValid(ent) then return false end
	return NON_WALKABLE_DOOR_NAMES[string.lower(ent:GetName() or "")] == true
end

function THE_THING.IsNPCWalkableDoor(door, isIdleRoam, npcPos)
	if not IsValid(door) or not BREAKABLE_DOOR_CLASSES[door:GetClass()] then return false end
	if THE_THING.IsNonPassageDoor(door) then return false end
	if IsValid(door.ThingBarricade) and not door.ThingBarricade.IsBroken then return false end
	if door:GetInternalVariable("m_bLocked") == true then return false end
	if string.lower(door:GetName() or "") == "outpost_kennel_gate" then
		if THE_THING.OutpostKennelBolted then return false end
		if THE_THING.IsThingInKennelCage and THE_THING.IsThingInKennelCage() then return false end
		if isIdleRoam and npcPos and THE_THING.IsInsideKennelCage and not THE_THING.IsInsideKennelCage(npcPos) then
			return false
		end
	end
	return true
end

function THE_THING.IsDoorClosed(door)
	if not IsValid(door) then return false end
	local cls = door:GetClass()
	if cls == "prop_door_rotating" then
		-- m_eDoorState: 0 = DOOR_STATE_CLOSED, 1 = OPENING, 2 = OPEN, 3 = CLOSING
		local st = door:GetInternalVariable("m_eDoorState")
		return st == nil or st == 0 or st == 3
	elseif cls == "func_door" or cls == "func_door_rotating" then
		-- m_toggle_state: 0 = TS_AT_TOP (open), 1 = TS_AT_BOTTOM (closed), 2 = GOING_UP, 3 = GOING_DOWN
		local st = door:GetInternalVariable("m_toggle_state")
		return st == nil or st == 1 or st == 3
	end
	return false
end

-- Keep closed doors 100% solid, while switching opening/open unbarricaded prop_door_rotating slabs
-- to COLLISION_GROUP_PASSABLE_DOOR so HL2 NPCs never snag on the 2-unit open-doorway hull pinch!
timer.Create("TheThing_OpenDoorPassableSync", 0.25, 0, function()
	for _, door in ipairs(ents.FindByClass("prop_door_rotating")) do
		if IsValid(door) and not door.ThingSmashedOpen and not THE_THING.IsNonPassageDoor(door) then
			local st = door:GetInternalVariable("m_eDoorState")
			local barred = IsValid(door.ThingBarricade) and not door.ThingBarricade.IsBroken
			local wantCG = ((st == 1 or st == 2) and not barred) and COLLISION_GROUP_PASSABLE_DOOR or COLLISION_GROUP_NONE
			if door:GetCollisionGroup() ~= wantCG then
				door:SetCollisionGroup(wantCG)
			end
		end
	end
end)

-- Damage & violently tear a door off its hinges when slammed by an active Thing or Transformed Player!
function THE_THING.DamageAndBreakDoor(door, attacker, dmgAmount, smashDir)
	if not SERVER or not THE_THING.IsBreakableDoor(door) then return false end
	if IsValid(door.ThingBarricade) and not door.ThingBarricade.IsBroken then return false end

	local cls = door:GetClass()
	local mdl = string.lower(door:GetModel() or "")
	local isMetal = (cls == "func_door")
		or string.find(mdl, "door03_slotted", 1, true)
		or string.find(mdl, "metal", 1, true)
		or (door:GetInternalVariable("m_bLocked") == true)

	if not door.ThingDoorMaxHP then
		door.ThingDoorMaxHP = isMetal and 180 or 95
		door.ThingDoorHP = door.ThingDoorMaxHP
	end

	dmgAmount = math.max(10, dmgAmount or 32)
	door.ThingDoorHP = door.ThingDoorHP - dmgAmount

	local pos = door:WorldSpaceCenter()
	local dir = (smashDir and smashDir:LengthSqr() > 0.01) and smashDir:GetNormalized()
		or (IsValid(attacker) and (pos - attacker:GetPos()):GetNormalized() or door:GetForward())
	dir.z = 0
	if dir:LengthSqr() < 0.01 then dir = Vector(1, 0, 0) else dir:Normalize() end

	-- Heavy slam impact VFX + audio + screen shake
	if isMetal then
		door:EmitSound("physics/metal/metal_box_impact_hard" .. math.random(1, 3) .. ".wav", 94, math.random(84, 102), 1.0)
		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetNormal(-dir)
		ed:SetMagnitude(2)
		ed:SetScale(1.2)
		util.Effect("Sparks", ed, true, true)
	else
		door:EmitSound("physics/wood/wood_crate_impact_hard" .. math.random(1, 5) .. ".wav", 94, math.random(84, 104), 1.0)
	end
	util.ScreenShake(pos, 4.5, 6, 0.35, 380)

	if door.ThingDoorHP > 0 then
		return false -- Still holding!
	end

	-- DOOR BROKEN!! Rip prop_door_rotating clean off its hinges as a flying physics slab, or shear func_door open!
	if IsValid(attacker) and (attacker:IsPlayer() or attacker:IsNPC()) and not THE_THING.IsThingMonster(attacker) and THE_THING.BroadcastWitnessedTrust then
		THE_THING.BroadcastWitnessedTrust(attacker, pos, 680, -25, "Broke a door", true)
	end
	door.ThingSmashedOpen = true
	util.ScreenShake(pos, 9, 7, 0.75, 560)
	THE_THING.SpawnBloodBurst(pos, 5, 1.0)

	if cls == "prop_door_rotating" then
		door:EmitSound("physics/wood/wood_plank_break" .. math.random(1, 4) .. ".wav", 100, math.random(78, 96), 1.0)
		if isMetal then
			door:EmitSound("physics/metal/metal_box_break1.wav", 100, math.random(82, 98), 1.0)
		end

		local flying = ents.Create("prop_physics")
		if IsValid(flying) then
			flying:SetModel(door:GetModel())
			flying:SetSkin(door:GetSkin() or 0)
			flying:SetPos(door:GetPos() + dir * 10)
			flying:SetAngles(door:GetAngles())
			flying:Spawn()
			flying:Activate()
			flying:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
			local phys = flying:GetPhysicsObject()
			if IsValid(phys) then
				phys:Wake()
				phys:SetVelocity(dir * 490 + Vector(0, 0, 145))
				phys:AddAngleVelocity(Vector(math.Rand(-240, 240), math.Rand(-240, 240), math.Rand(-180, 180)))
			end
			SafeRemoveEntityDelayed(flying, 24)
		end

		-- Crash-proof deferred retirement: NEVER remove an active or paired CPropDoorRotating synchronously!
		door:SetNotSolid(true)
		door:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
		timer.Simple(0, function()
			if not IsValid(door) then return end
			door:Fire("Unlock", "", 0)
			door:Fire("Open", "", 0) -- keep any linked func_areaportal open
			door:SetNoDraw(true)
			door:AddEffects(EF_NODRAW)
			door:DrawShadow(false)
			door:SetNotSolid(true)
			door:SetSolid(SOLID_NONE)
			door:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
			local dphys = door:GetPhysicsObject()
			if IsValid(dphys) then
				dphys:EnableCollisions(false)
				dphys:EnableMotion(false)
			end
			timer.Simple(0.05, function()
				if IsValid(door) then
					door:Fire("Lock", "", 0)
				end
			end)
		end)
	else
		door:EmitSound("physics/metal/metal_box_break1.wav", 100, math.random(78, 96), 1.0)
		door:Fire("Unlock", "", 0)
		door:Fire("Open", "", 0.02)
	end

	return true
end

local function GetShotgunAmmoMode(attacker, dmginfo)
	if dmginfo and dmginfo.GetInflictor then
		local inf = dmginfo:GetInflictor()
		if IsValid(inf) and inf.IsThingShotgun and inf.GetAmmoMode then
			return inf:GetAmmoMode()
		end
	end
	if IsValid(attacker) and attacker.GetActiveWeapon then
		local wep = attacker:GetActiveWeapon()
		if IsValid(wep) and wep.IsThingShotgun and wep.GetAmmoMode then
			return wep:GetAmmoMode()
		end
	end
	return 0
end

local function GetRevolverAmmoMode(attacker, dmginfo)
	if dmginfo and dmginfo.GetInflictor then
		local inf = dmginfo:GetInflictor()
		if IsValid(inf) and (inf.IsThingRevolver or inf.IsRevolverDual) and inf.GetAmmoMode then
			return inf:GetAmmoMode()
		end
	end
	if IsValid(attacker) and attacker.GetActiveWeapon then
		local wep = attacker:GetActiveWeapon()
		if IsValid(wep) and (wep.IsThingRevolver or wep.IsRevolverDual) and wep.GetAmmoMode then
			return wep:GetAmmoMode()
		end
	end
	return 0
end

local function IsFireOrExplosiveDamage(ent, dmginfo)
	if dmginfo:IsDamageType(DMG_BURN) then return true end
	if dmginfo:IsDamageType(DMG_SLOWBURN) then return true end
	if dmginfo:IsDamageType(DMG_BLAST) then return true end
	if dmginfo:IsDamageType(DMG_BLAST_SURFACE) then return true end
	if dmginfo:IsDamageType(DMG_PLASMA) then return true end
	if IsValid(ent) and ent:IsOnFire() then return true end

	local atk = dmginfo:GetAttacker()
	if (dmginfo:IsBulletDamage() or dmginfo:IsDamageType(DMG_BUCKSHOT)) then
		if IsValid(atk) and atk.ThingIncendiaryRounds then
			return true
		end
		if GetShotgunAmmoMode(atk, dmginfo) == 3 then
			return true
		end
		if GetRevolverAmmoMode(atk, dmginfo) == 3 then
			return true
		end
	end

	local inflictor = dmginfo:GetInflictor()
	if IsValid(inflictor) then
		local cls = inflictor:GetClass()
		if cls == "weapon_thing_flamethrower"
			or cls == "ent_thing_fire_patch"
			or cls == "ent_thing_molotov_proj"
			or cls == "ent_thing_dynamite_stick"
			or cls == "ent_thing_dynamite_c4"
			or cls == "ent_thing_lasermine"
			or cls == "ent_thing_flametrap"
			or cls == "entityflame"
			or cls == "env_fire" then
			return true
		end
	end
	return false
end

-- Unified Thing-killing explosion helper: deals DMG_BLAST, prevents Thing resurrection, obliterates dormant corpses, and chain-ignites nearby unlit dynamite/fuel!
function THE_THING.CreateThingExplosion(pos, radius, damage, attacker, inflictor, firePatchCount)
	if not SERVER then return end
	radius = radius or 280
	damage = damage or 175
	firePatchCount = firePatchCount or 2

	local ed = EffectData()
	ed:SetOrigin(pos)
	ed:SetScale(1.2)
	ed:SetMagnitude(2)
	util.Effect("Explosion", ed, true, true)
	util.ScreenShake(pos, 10, 8, 1.0, radius * 2.5)

	-- Unified Thing / Severed-Limb / Human corpse recognition & burning helpers (handles BOTH prop_ragdoll and prop_physics!)
function THE_THING.IsThingCorpseEntity(ent)
	if not IsValid(ent) then return false end
	if ent:GetClass() == "prop_ragdoll" then return true end
	if ent.IsThingDeadCorpse then return true end
	if THE_THING.DormantCorpses and THE_THING.DormantCorpses[ent] ~= nil then return true end
	if THE_THING.EdibleCorpses and THE_THING.EdibleCorpses[ent] ~= nil then return true end
	if THE_THING.PendingSeveredLimbs and THE_THING.PendingSeveredLimbs[ent] ~= nil then return true end
	if THE_THING.PlayDeadThings and THE_THING.PlayDeadThings[ent] ~= nil then return true end
	return false
end

function THE_THING.BurnCorpseEntity(ent, duration)
	if not IsValid(ent) then return false end
	duration = duration or 5

	if THE_THING.PlayDeadThings and THE_THING.PlayDeadThings[ent] then
		if THE_THING.WakePlayDeadThing then
			ent:Ignite(duration)
			THE_THING.WakePlayDeadThing(ent, true)
			return true
		end
	end
	if THE_THING.DormantCorpses and THE_THING.DormantCorpses[ent] then
		THE_THING.IncinerateDormantCorpse(ent)
		return true
	end
	if THE_THING.EdibleCorpses and THE_THING.EdibleCorpses[ent] then
		THE_THING.IncinerateEdibleCorpse(ent)
		return true
	end
	if THE_THING.PendingSeveredLimbs and THE_THING.PendingSeveredLimbs[ent] then
		THE_THING.IncinerateSeveredLimb(ent)
		return true
	end
	if ent.IsThingDeadCorpse or ent:GetClass() == "prop_ragdoll" then
		if not ent.ThingCharred then
			ent.ThingCharred = true
			ent:SetMaterial(THE_THING.Config.Models.CharMaterial)
			ent:SetColor(Color(34, 26, 24))
			ent:EmitSound(THE_THING.Config.Sounds.WireSizzle, 80, math.random(84, 102), 0.85)
			if ent.IsThingDeadCorpse then
				SafeRemoveEntityDelayed(ent, 10)
			end
		end
		if not ent:IsOnFire() then
			ent:Ignite(duration)
		end
		return true
	end
	return false
end

-- Mark Things & corpses inside blast radius BEFORE blast damage so lethal blasts never spawn Spider-Heads or revivable corpses
	for _, ent in ipairs(ents.FindInSphere(pos, radius)) do
		if IsValid(ent) then
			if THE_THING.IsThingMonster(ent) then
				ent.LastBlastTime = CurTime()
				ent.LastBurnTime = CurTime()
			elseif THE_THING.IsThingCorpseEntity(ent) then
				THE_THING.BurnCorpseEntity(ent, 5)
			elseif BREAKABLE_DOOR_CLASSES[ent:GetClass()] and ent:GetPos():DistToSqr(pos) <= ((radius * 0.90) ^ 2) then
				if IsValid(ent.ThingBarricade) and not ent.ThingBarricade.IsBroken then
					ent.ThingBarricade:ShatterBarricade(attacker)
				end
				if THE_THING.IsBreakableDoor(ent) then
					local bDir = (ent:WorldSpaceCenter() - pos)
					bDir.z = 0
					if bDir:LengthSqr() < 1 then bDir = Vector(1, 0, 0) else bDir:Normalize() end
					THE_THING.DamageAndBreakDoor(ent, attacker, 999, bDir)
				end
			end
		end
	end

	if THE_THING.AlertThingsToNoise then
		THE_THING.AlertThingsToNoise(pos, 1800, attacker, "explosion")
	end

	local atk = IsValid(attacker) and attacker or game.GetWorld()
	local inf = IsValid(inflictor) and inflictor or atk
	util.BlastDamage(inf, atk, pos, radius, damage)

	-- Scatter napalm embers if requested
	for i = 1, firePatchCount do
		local off = Vector(math.Rand(-radius * 0.28, radius * 0.28), math.Rand(-radius * 0.28, radius * 0.28), 12)
		local tr = util.TraceLine({
			start = pos + off + Vector(0, 0, 24),
			endpos = pos + off - Vector(0, 0, 128),
			mask = MASK_SOLID_BRUSHONLY,
		})
		if tr.Hit then
			local patch = ents.Create("ent_thing_fire_patch")
			if IsValid(patch) then
				patch:SetPos(tr.HitPos + Vector(0, 0, 2))
				patch.FireOwner = atk
				patch:Spawn()
			end
		end
	end

	-- Chain-detonate unlit dynamite sticks or fuel cans caught in the blast
	for _, ent in ipairs(ents.FindInSphere(pos, radius * 1.05)) do
		if IsValid(ent) and ent ~= inflictor then
			if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
				timer.Simple(math.Rand(0.06, 0.16), function()
					if IsValid(ent) and not ent.HasExploded then ent:Detonate(atk) end
				end)
			elseif ent:GetClass() == "ent_thing_fuelcan" and not ent.HasExploded then
				local d = DamageInfo()
				d:SetDamage(90)
				d:SetDamageType(DMG_BLAST)
				d:SetAttacker(atk)
				d:SetInflictor(inf)
				ent:TakeDamageInfo(d)
			end
		end
	end
end

-- Unified Thing Noise Investigation system: alerts idle/roaming active Things to gunfire, explosions, doors opening, and barricade hammering!
function THE_THING.AlertThingsToNoise(pos, radius, sourceEnt, noiseType)
	if not SERVER or not pos then return 0 end
	radius = radius or 700
	local radSq = radius * radius
	local now = CurTime()
	local alerted = 0

	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, thing in ipairs(ents.FindByClass(cls)) do
			if IsValid(thing) and thing:Health() > 0 and not thing.HasDied and not thing.ThingVentCrawling then
				if (not thing.GetIsTransformed or thing:GetIsTransformed()) and thing:GetPos():DistToSqr(pos) <= radSq then
					if thing.InvestigateType == "last_seen" and now < (thing.InvestigateUntil or 0) and noiseType ~= "explosion" and noiseType ~= "gunfire" then
						continue
					end
					if not IsValid(thing.Enemy) or (noiseType == "explosion" and thing:GetPos():DistToSqr(pos) < thing:GetPos():DistToSqr(thing.Enemy:GetPos())) then
						thing.InvestigatePos = pos
						thing.InvestigateUntil = now + 11.0
						thing.InvestigateType = noiseType or "sound"
						if now >= (thing.NextNoiseAlertSnd or 0) then
							thing.NextNoiseAlertSnd = now + 4.5
							local gSnd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl or THE_THING.Config.Sounds.FleshTear)
							if gSnd then thing:EmitSound(gSnd, 76, math.random(78, 98), 0.72) end
						end
						alerted = alerted + 1
					end
				end
			end
		end
	end
	return alerted
end

hook.Add("EntityFireBullets", "TheThing_ThingsHearGunfire", function(ent, data)
	if not IsValid(ent) then return end
	if ent:IsNPC() and ent:GetClass() == "npc_bullseye" then return end
	if CurTime() < (ent._NextThingGunNoise or 0) then return end
	ent._NextThingGunNoise = CurTime() + 0.45
	THE_THING.AlertThingsToNoise(data.Src or ent:WorldSpaceCenter(), 1150, ent, "gunfire")
end)

hook.Add("AcceptInput", "TheThing_ThingsHearDoors", function(ent, inputName, activator, caller, value)
	if not IsValid(ent) or not BREAKABLE_DOOR_CLASSES[ent:GetClass()] then return end
	if inputName == "Open" or inputName == "Toggle" or inputName == "Use" or inputName == "Close" then
		if IsValid(activator) and THE_THING.IsThingMonster(activator) then return end
		if CurTime() < (ent._NextThingDoorNoise or 0) then return end
		ent._NextThingDoorNoise = CurTime() + 1.2
		THE_THING.AlertThingsToNoise(ent:WorldSpaceCenter(), 540, activator, "door")
	end
end)

hook.Add("EntityTakeDamage", "TheThing_CombatDamageRules", function(target, dmginfo)
	if not IsValid(target) then return end

	-- Forward any NPC gunfire/explosions hitting a Thing's parented npc_bullseye straight to the parent Thing!
	if target:GetClass() == "npc_bullseye" and IsValid(target.ThingParent) then
		local parent = target.ThingParent
		if parent:Health() > 0 and not parent.HasDied then
			parent:TakeDamageInfo(dmginfo)
		end
		dmginfo:SetDamage(0)
		return true
	end

	local attacker = dmginfo:GetAttacker()
	local isFire = IsFireOrExplosiveDamage(target, dmginfo)
	local isBullet = dmginfo:IsBulletDamage() or dmginfo:IsDamageType(DMG_BUCKSHOT)

	-- Explosions directly blow breakable doors off their hinges!
	if BREAKABLE_DOOR_CLASSES[target:GetClass()] and (dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE)) and dmginfo:GetDamage() >= 45 then
		if IsValid(target.ThingBarricade) and not target.ThingBarricade.IsBroken then
			target.ThingBarricade:ShatterBarricade(attacker)
		end
		if THE_THING.IsBreakableDoor(target) then
			local bPos = dmginfo:GetDamagePosition()
			if not bPos or bPos:LengthSqr() < 1 then
				bPos = IsValid(attacker) and attacker:GetPos() or (target:WorldSpaceCenter() - target:GetForward() * 24)
			end
			local bDir = target:WorldSpaceCenter() - bPos; bDir.z = 0
			if bDir:LengthSqr() < 1 then bDir = target:GetForward() else bDir:Normalize() end
			THE_THING.DamageAndBreakDoor(target, attacker, 999, bDir)
		end
		return
	end

	-- 0. Dormant Thing corpses, severed limbs, prop_physics corpses & unburned human corpses: fire permanently chars them!
	if isFire and THE_THING.IsThingCorpseEntity(target) then
		local wasDormant = THE_THING.DormantCorpses[target] and not THE_THING.DormantCorpses[target].burned
		local wasLimb = THE_THING.PendingSeveredLimbs[target] ~= nil
		THE_THING.BurnCorpseEntity(target, 5)
		if wasDormant and IsValid(attacker) and (attacker:IsPlayer() or attacker:IsNPC()) and THE_THING.BroadcastWitnessedTrust then
			THE_THING.BroadcastWitnessedTrust(attacker, target:WorldSpaceCenter(), 780, 15, "Burned an unburned Thing corpse", true)
		elseif wasLimb and IsValid(attacker) and (attacker:IsPlayer() or attacker:IsNPC()) and THE_THING.BroadcastWitnessedTrust then
			THE_THING.BroadcastWitnessedTrust(attacker, target:WorldSpaceCenter(), 720, 10, "Burned a severed Thing limb", true)
		end
		return
	end

	-- 0B. HL2 Hazmat Suit protection: 35% less damage from ALL Thing attacks/fluid + 15% burn graze resistance
	if target:IsNPC() and not THE_THING.IsThingMonster(target) and IsValid(attacker) and THE_THING.IsThingMonster(attacker) then
		if target.SetShouldServerRagdoll then
			target:SetShouldServerRagdoll(true)
		end
	end

	if THE_THING.HasHazmat and THE_THING.HasHazmat(target) then
		local inf = dmginfo:GetInflictor()
		local fromThing = (IsValid(attacker) and (THE_THING.IsThingMonster(attacker) or (attacker:IsPlayer() and attacker:GetNWBool("TheThing_PlayerTransformed", false))))
			or (IsValid(inf) and (inf:GetClass() == "ent_thing_acid_spit" or inf:GetClass() == "weapon_thing_player"))
		if fromThing or dmginfo:IsDamageType(DMG_ACID) or dmginfo:IsDamageType(DMG_POISON) then
			dmginfo:ScaleDamage(0.65)
		elseif isFire and not target.ThingFireResistance then
			dmginfo:ScaleDamage(0.85)
		end
	end

	-- 0B2. Combine Flameteam 55% Fire/Burn Resistance, zero self/squad-fire suicide, and Incendiary Round Ignition!
	if isFire and target:IsNPC() then
		local inf = dmginfo:GetInflictor()
		local fireOwner = (IsValid(inf) and (inf.FireOwner or inf.ThrowOwner)) or attacker
		local isSelfFire = (fireOwner == target) or (attacker == target)
		local isSquadFlameteamFire = (target.ThingSpecialistRole == "combine_flameteam")
			and IsValid(fireOwner) and (fireOwner.ThingSpecialistRole == "combine_flameteam")
		if (isSelfFire or isSquadFlameteamFire) and (target.ThingHasFlamethrower or target.ThingFireResistance) then
			dmginfo:SetDamage(0)
			if target:IsOnFire() then target:Extinguish() end
			return true
		end
	end
	if target.ThingFireResistance and isFire then
		dmginfo:ScaleDamage(1 - math.Clamp(target.ThingFireResistance, 0, 0.9))
	end
	if isBullet and (GetShotgunAmmoMode(attacker, dmginfo) == 3 or GetRevolverAmmoMode(attacker, dmginfo) == 3 or (IsValid(attacker) and attacker.ThingIncendiaryRounds)) then
		if target:GetClass() == "npc_thing_trueform" then
			target.TrueFormBurnUntil = math.max(target.TrueFormBurnUntil or 0, CurTime() + 4.5)
			target.LastBurnTime = CurTime()
			target.LastBurnAttacker = attacker
		elseif target:IsNPC() or target:IsPlayer() or THE_THING.IsThingMonster(target) then
			target:Ignite(GetShotgunAmmoMode(attacker, dmginfo) == 3 and 6 or 5)
		end
	end

	-- 0C. Fake corpse playing dead: ANY damage (especially fire/blast/bullets) exposes and erupts it immediately!
	if THE_THING.PlayDeadThings and THE_THING.PlayDeadThings[target] then
		THE_THING.WakePlayDeadThing(target, true, attacker)
		return
	end

	-- 1. Disguised Imitation NPCs react violently to fire or heavy trauma (or play dead on brief non-fire surprise hit!)
	local npcRec = THE_THING.InfectedNPCs[target]
	if npcRec and not npcRec.erupting then
		if isFire then
			target:Ignite(4)
			timer.Simple(0.05, function()
				if IsValid(target) and THE_THING.InfectedNPCs[target] then
					THE_THING.EruptEntity(target, attacker)
				end
			end)
			return
		end

		local dmg = dmginfo:GetDamage()
		local remaining = target:Health() - dmg

		-- 28% chance on a sudden non-fire hit to convincingly PLAY DEAD (rare enough to catch players off guard!)
		if dmg >= 8 and dmg < 130 and math.Rand(0, 1) < 0.28 and THE_THING.TriggerPlayDead then
			dmginfo:SetDamage(0)
			timer.Simple(0.02, function()
				if IsValid(target) and THE_THING.InfectedNPCs[target] then
					THE_THING.TriggerPlayDead(target, attacker)
				end
			end)
			return true
		end

		if dmg >= 22 or remaining <= (target:GetMaxHealth() * 0.65) then
			-- Prevent instant death so it gets to erupt dramatically unless massive overkill
			if remaining <= 0 and dmg < 180 then
				dmginfo:SetDamage(math.max(1, target:Health() - 5))
			end
			timer.Simple(0.05, function()
				if IsValid(target) and THE_THING.InfectedNPCs[target] then
					THE_THING.EruptEntity(target, attacker)
				end
			end)
		end
		return
	end

	-- 2. Active Thing Monsters: vulnerable to fire, resistant to standard bullets
	if THE_THING.IsThingMonster(target) then
		-- Prevent Things from hurting each other
		if IsValid(attacker) and (THE_THING.IsThingMonster(attacker) or THE_THING.InfectedNPCs[attacker]) then
			dmginfo:SetDamage(0)
			return true
		end

		-- Ensure docile Kennel/Dog-Thing always erupts on damage even on spawn tick 0
		if target:GetClass() == "npc_thing_dog" and target.GetIsTransformed and not target:GetIsTransformed() and target.TriggerEruption then
			target:TriggerEruption(attacker)
		end

		if isFire then
			local mult = (target:GetClass() == "npc_thing_trueform") and 1.20 or THE_THING.CVars.FireMultiplier:GetFloat()
			dmginfo:ScaleDamage(mult)
			target.LastBurnTime = CurTime()
			if target:GetClass() == "npc_thing_trueform" then
				target.TrueFormBurnUntil = math.max(target.TrueFormBurnUntil or 0, CurTime() + 4.5)
				target.LastBurnAttacker = attacker
				if target:IsOnFire() then target:Extinguish() end
			end
			if dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE) then
				target.LastBlastTime = CurTime()
			end

			if not target.NextFireScream or CurTime() > target.NextFireScream then
				target.NextFireScream = CurTime() + 1.4
				local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.PainFire)
				if snd then
					target:EmitSound(snd, 90, math.random(95, 118), 1.0)
				end
			end
		elseif isBullet then
			local res = THE_THING.CVars.BulletResistance:GetFloat()
			local clsB = target:GetClass()
			local isApexBoss = (clsB == "npc_thing_blair" or clsB == "npc_thing_amalgam" or clsB == "npc_thing_trueform")
			if isApexBoss then
				res = math.min(res, 0.78)
			end
			if GetShotgunAmmoMode(attacker, dmginfo) == 4 then
				-- Flechette darts pierce Thing bullet resistance!
				res = math.max(res, 0.85)
			elseif GetRevolverAmmoMode(attacker, dmginfo) == 4 then
				-- Armor-Piercing .357 rounds pierce Thing bullet resistance!
				res = math.max(res, 0.82)
			end
			-- True Form Glowing Eye / Chest-Maw Weak-Point Crits (1.5x damage!)
			if clsB == "npc_thing_trueform" and target.GetWeakPointPositions then
				local hp = dmginfo:GetDamagePosition()
				if hp and hp:LengthSqr() > 1 then
					for _, wp in ipairs(target:GetWeakPointPositions()) do
						if hp:DistToSqr(wp) <= (30 * 30) then
							res = res * 1.5
							target:EmitSound("physics/flesh/flesh_squishy_impact_hard3.wav", 88, 128, 0.95)
							THE_THING.SpawnBloodBurst(hp, 4, 1.0)
							break
						end
					end
				end
			end
			dmginfo:ScaleDamage(res)
			THE_THING.SpawnBloodBurst(dmginfo:GetDamagePosition(), 2, 0.7)
		end

		-- 2011-style Shoot-Off Limb Severing (non-fire hits >= 10 damage accumulate on nearest arm/leg bone!)
		local tCls = target:GetClass()
		if (not isFire) and SEVERABLE_LIMB_CLASSES[tCls] and THE_THING.CVars.LimbSevering and THE_THING.CVars.LimbSevering:GetBool() then
			local postDmg = dmginfo:GetDamage()
			if postDmg >= 10 and (target:Health() - postDmg) > 0 then
				local mask = target.GetSeveredLimbMask and target:GetSeveredLimbMask() or 0
				local severedCount = (bit.band(mask, 1) ~= 0 and 1 or 0) + (bit.band(mask, 2) ~= 0 and 1 or 0)
					+ (bit.band(mask, 4) ~= 0 and 1 or 0) + (bit.band(mask, 8) ~= 0 and 1 or 0)
				local legSevered = (bit.band(mask, 4) ~= 0) or (bit.band(mask, 8) ~= 0)
				if severedCount < 2 then
					local hitPos = dmginfo:GetDamagePosition()
					local isApex = (tCls == "npc_thing_blair" or tCls == "npc_thing_amalgam")
					local maxDist = isApex and 38 or 26
					local bestKey, bestDistSq = nil, maxDist * maxDist
					local foundAnyBone = false
					if hitPos and hitPos:LengthSqr() > 1 then
						for lKey, lDef in pairs(LIMB_DEFS) do
							if bit.band(mask, lDef.bit) == 0 and (lDef.kind ~= "leg" or not legSevered) then
								local ab = target:LookupBone(lDef.anchor)
								if ab and ab >= 0 then
									local bp = target:GetBonePosition(ab)
									if bp and bp:DistToSqr(target:GetPos()) > 1 then
										foundAnyBone = true
										local dSq = hitPos:DistToSqr(bp)
										if dSq < bestDistSq then
											bestDistSq = dSq
											bestKey = lKey
										end
									end
								end
							end
						end
						-- Fallback lateral check for non-ValveBiped models (e.g. antlion_guard)
						if not foundAnyBone and hitPos.z < (target:GetPos().z + 72) then
							local rel = hitPos - target:GetPos()
							local isLeft = rel:Dot(target:GetRight()) < 0
							local isLow = rel.z < 34
							local fallbackKey = isLow and (isLeft and "l_leg" or "r_leg") or (isLeft and "l_arm" or "r_arm")
							local fDef = LIMB_DEFS[fallbackKey]
							if fDef and bit.band(mask, fDef.bit) == 0 and (fDef.kind ~= "leg" or not legSevered) then
								bestKey = fallbackKey
							end
						end
					end
					if bestKey then
						target.LimbDamage = target.LimbDamage or {}
						target.LimbDamage[bestKey] = (target.LimbDamage[bestKey] or 0) + postDmg
						local thresh = isApex and 110 or 42
						if target.LimbDamage[bestKey] >= thresh then
							target.LimbDamage[bestKey] = 0
							THE_THING.SeverThingLimb(target, bestKey, hitPos, dmginfo:GetDamageForce(), attacker)
						end
					end
				end
			end
		end

		-- Active Thing mid-fight fake-death: rare enough (20% below 50% HP) to catch players off guard!
		if (not isFire) and (tCls == "npc_thing_assimilator" or tCls == "npc_thing_palmer" or tCls == "npc_thing_splitface" or tCls == "npc_thing_norris" or tCls == "npc_thing_spitter") then
			local now = CurTime()
			if dmginfo:GetDamage() >= 8 and now >= (target.NextPlayDeadTime or 0) and now >= (target.NextPlayDeadCheck or 0) then
				local postHP = target:Health() - dmginfo:GetDamage()
				if postHP <= target:GetMaxHealth() * 0.50 and THE_THING.TriggerPlayDead then
					target.NextPlayDeadCheck = now + 1.5 -- roll once per burst/shotgun blast, not per pellet!
					if math.Rand(0, 1) < 0.20 then
						target.NextPlayDeadTime = now + 36
						dmginfo:SetDamage(0)
						timer.Simple(0.02, function()
							if IsValid(target) and target:Health() > 0 then
								THE_THING.TriggerPlayDead(target, attacker)
							end
						end)
						return true
					else
						target.NextPlayDeadTime = now + 16
					end
				end
			end
		end
		return
	end

	-- 3. Infected / Transformed Players: fire exposes disguised players and hurts transformed Things more
	if target:IsPlayer() and THE_THING.IsInfected(target) then
		local isTransformed = target:GetNWBool("TheThing_PlayerTransformed", false)
		if isFire then
			if isTransformed then
				dmginfo:ScaleDamage(math.min(THE_THING.CVars.FireMultiplier:GetFloat(), 2.0))
			else
				-- Flame-checking a disguised infected player causes an unmistakable shriek + extra burn!
				dmginfo:ScaleDamage(1.65)
				if not target.ThingNextFireExpose or CurTime() > target.ThingNextFireExpose then
					target.ThingNextFireExpose = CurTime() + 2.5
					local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
					if snd then
						target:EmitSound(snd, 88, math.random(95, 115), 1.0)
					end
				end
			end
		elseif isBullet and isTransformed then
			dmginfo:ScaleDamage(0.72)
		end
	end
end)

-- Detach a Norris Spider-Head when an Assimilator or Blair-Thing dies or buds off
function THE_THING.TrySpawnSpiderHead(pos, ang, threat, wasFireKill, forceSpawn, launchDir)
	if wasFireKill and not forceSpawn then return nil end

	local chance = THE_THING.CVars.SpiderHeadChance:GetFloat()
	if not forceSpawn and math.Rand(0, 1) > chance then return nil end

	if not forceSpawn and THE_THING.CountActiveThings() >= (THE_THING.CVars.MaxThings:GetInt() + 2) then
		return nil
	end

	local spider = ents.Create("npc_thing_spiderhead")
	if not IsValid(spider) then return nil end

	local spawnPos = launchDir and (pos + Vector(0, 0, 8)) or (pos + Vector(0, 0, 28))
	spider:SetPos(spawnPos)
	spider:SetAngles(Angle(0, ang.y, 0))
	spider.InitialEnemy = IsValid(threat) and threat or nil
	spider:Spawn()
	spider:Activate()
	spider:SetCustomCollisionCheck(true)

	if spider.loco then
		local leapVel
		if launchDir then
			leapVel = launchDir * 240 + Vector(0, 0, 210)
		else
			leapVel = VectorRand() * 140
			leapVel.z = math.random(210, 290)
		end
		spider.loco:SetVelocity(leapVel)
	end

	THE_THING.SpawnBloodBurst(spawnPos + Vector(0, 0, 10), 6, 1.0)
	local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if snd then
		spider:EmitSound(snd, 92, math.random(115, 138), 1.0)
	end

	return spider
end

-- Permanently char a dead human/NPC corpse so active Things cannot devour or reanimate it
function THE_THING.IncinerateEdibleCorpse(rag)
	if not IsValid(rag) then return end
	local rec = THE_THING.EdibleCorpses[rag]
	if not rec or rec.burned then return end
	rec.burned = true
	THE_THING.EdibleCorpses[rag] = nil
	rag:SetMaterial(THE_THING.Config.Models.CharMaterial)
	rag:SetColor(Color(34, 28, 26))
	if not rag:IsOnFire() then rag:Ignite(4) end
	rag:EmitSound(THE_THING.Config.Sounds.WireSizzle, 80, math.random(84, 102), 0.85)
end

-- Track dead NPC ragdolls + enforce strict 50/50 Thing-kill outcome:
--   50% chance: corpse revives as a Thing after 15 seconds (unless burned!)
--   50% chance: corpse is removed immediately and grants the killer Thing +1 Biomass (ONLY allowed source besides corpse feeding)
local function HandleThingKillOutcome(owner, rag, killer)
	if not IsValid(killer) or killer.HasDied then return false end
	if owner.ThingKillResolved then return true end
	owner.ThingKillResolved = true

	local victimPos = IsValid(rag) and rag:WorldSpaceCenter() or owner:WorldSpaceCenter()
	local wasHusky = (owner:GetClass() == "npc_thing_husky")
	local mdl = IsValid(rag) and rag:GetModel() or owner:GetModel()
	local skin = IsValid(rag) and rag:GetSkin() or (owner:GetSkin() or 0)

	if math.Rand(0, 1) < 0.5 then
		-- 50% INSTANT CONSUME: remove corpse & grant killer +1 Biomass!
		if IsValid(rag) then
			THE_THING.EdibleCorpses[rag] = nil
			rag:Remove()
		end
		THE_THING.SpawnBloodBurst(victimPos, 9, 1.2)
		local crunch = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
		if crunch and IsValid(killer) then killer:EmitSound(crunch, 88, math.random(78, 102), 0.95) end
		if killer.GrantConsumedBiomass then
			killer:GrantConsumedBiomass(1)
		end
	else
		-- 50% DELAYED REVIVAL: corpse revives as a live Thing after 15 seconds (unless burned)!
		if not IsValid(rag) and mdl and mdl ~= "" and IsValid(owner) then
			rag = ents.Create("prop_ragdoll")
			if IsValid(rag) then
				local basePos = owner:GetPos()
				rag:SetModel(mdl)
				rag:SetPos(basePos)
				rag:SetAngles(owner:GetAngles())
				rag:SetSkin(skin)
				rag:Spawn()
				rag:Activate()
				rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS_TRIGGER)
				for i = 0, rag:GetPhysicsObjectCount() - 1 do
					local phys = rag:GetPhysicsObjectNum(i)
					if IsValid(phys) then
						local bone = rag:TranslatePhysBoneToBone(i)
						if bone and bone >= 0 then
							local bpos, bang = owner:GetBonePosition(bone)
							if bpos and bpos:DistToSqr(basePos) > 1 then
								phys:SetPos(bpos)
								if bang then phys:SetAngles(bang) end
							end
						end
						phys:Wake()
					end
				end
			end
		end
		if IsValid(rag) then
			local revClass = wasHusky and "npc_thing_dog" or THE_THING.RandomFrom({ "npc_thing_assimilator", "npc_thing_palmer", "npc_thing_splitface", "npc_thing_norris", "npc_thing_spitter" })
			THE_THING.DormantCorpses[rag] = {
				class = revClass or "npc_thing_assimilator",
				model = mdl,
				skin = skin,
				bodygroups = IsValid(owner) and THE_THING.CaptureBodygroups and THE_THING.CaptureBodygroups(owner) or nil,
				biomass = 0,
				reviveAt = CurTime() + 15.0,
				burned = false,
				warned = false,
				reviveFXSent = false,
			}
			THE_THING.EdibleCorpses[rag] = nil
			THE_THING.SpawnBloodBurst(victimPos, 6, 1.0)
		end
	end
	return true
end

-- Collapse a living NPC immediately into a dead ragdoll that revives as a Thing after delaySec (used by Spider-Head grab!)
function THE_THING.KillNPCForSpiderRevive(victim, spider, delaySec)
	if not SERVER or not IsValid(victim) or not victim:IsNPC() then return nil end
	delaySec = delaySec or 10.0

	local pos = victim:GetPos()
	local ang = victim:GetAngles()
	local mdl = victim:GetModel()
	local skin = victim:GetSkin() or 0
	local wasHusky = (victim:GetClass() == "npc_thing_husky")
	local col = victim:GetColor()

	local rag = ents.Create("prop_ragdoll")
	if not IsValid(rag) then return nil end
	rag:SetModel(mdl)
	rag:SetPos(pos)
	rag:SetAngles(ang)
	rag:SetSkin(skin)
	rag:SetColor(col)
	rag:Spawn()
	rag:Activate()
	rag:SetCollisionGroup(COLLISION_GROUP_DEBRIS_TRIGGER)

	for i = 0, rag:GetPhysicsObjectCount() - 1 do
		local phys = rag:GetPhysicsObjectNum(i)
		if IsValid(phys) then
			local bone = rag:TranslatePhysBoneToBone(i)
			if bone and bone >= 0 then
				local bpos, bang = victim:GetBonePosition(bone)
				if bpos and bpos:DistToSqr(pos) > 1 then
					phys:SetPos(bpos)
					if bang then phys:SetAngles(bang) end
				end
			end
			phys:Wake()
			phys:SetVelocity(Vector(math.Rand(-35, 35), math.Rand(-35, 35), -50))
		end
	end

	local revClass = wasHusky and "npc_thing_dog" or THE_THING.RandomFrom({ "npc_thing_assimilator", "npc_thing_palmer", "npc_thing_splitface", "npc_thing_norris", "npc_thing_spitter" })
	THE_THING.DormantCorpses[rag] = {
		class = revClass or "npc_thing_assimilator",
		model = mdl,
		skin = skin,
		bodygroups = THE_THING.CaptureBodygroups and THE_THING.CaptureBodygroups(victim) or nil,
		biomass = 0,
		reviveAt = CurTime() + delaySec,
		burned = false,
		warned = false,
		reviveFXSent = false,
	}

	THE_THING.InfectedNPCs[victim] = nil
	THE_THING.DelayedInfections[victim] = nil
	THE_THING.SubjectNames[victim] = nil
	victim:Remove()
	return rag
end

hook.Add("OnNPCKilled", "TheThing_TagThingKills", function(victim, attacker, inflictor)
	if not IsValid(victim) or victim:IsNextBot() or THE_THING.IsThingMonster(victim) then return end
	local killer = IsValid(attacker) and THE_THING.IsThingMonster(attacker) and attacker or victim.KilledByThing
	if IsValid(killer) and not victim:IsOnFire() then
		victim.KilledByThing = killer
		victim.KilledByThingTime = CurTime()
		-- Fallback in case an NPC class dies without firing CreateEntityRagdoll
		timer.Simple(0.12, function()
			if IsValid(victim) and not victim.ThingKillResolved and IsValid(victim.KilledByThing) then
				HandleThingKillOutcome(victim, nil, victim.KilledByThing)
			end
		end)
	end
end)

hook.Add("CreateEntityRagdoll", "TheThing_TrackEdibleCorpses", function(owner, rag)
	if not IsValid(rag) or rag:GetClass() ~= "prop_ragdoll" then return end
	if IsValid(owner) and THE_THING.IsThingMonster(owner) then return end -- Thing corpses are handled exclusively by CreateRevivableCorpse / CollapseToDeadBody
	if IsValid(owner) and owner:IsOnFire() then return end
	if THE_THING.DormantCorpses[rag] then return end

	if IsValid(owner) and IsValid(owner.KilledByThing) and (CurTime() - (owner.KilledByThingTime or 0)) < 1.5 then
		HandleThingKillOutcome(owner, rag, owner.KilledByThing)
		return
	end

	local mdl = rag:GetModel() or ""
	if mdl == "" then return end
	THE_THING.EdibleCorpses[rag] = {
		model = mdl,
		skin = rag:GetSkin() or 0,
		bodygroups = THE_THING.CaptureBodygroups and THE_THING.CaptureBodygroups(rag) or nil,
		wasHusky = IsValid(owner) and owner:GetClass() == "npc_thing_husky",
		createdAt = CurTime(),
		burned = false,
	}
end)

-- Process an active Thing finishing its 5.0s channel on an unburned non-Thing corpse!
function THE_THING.ProcessCorpseFeed(thing, rag)
	if not IsValid(thing) or not IsValid(rag) then return false end
	local rec = THE_THING.EdibleCorpses[rag]
	if not rec or rec.burned or rag:IsOnFire() then
		THE_THING.EdibleCorpses[rag] = nil
		return false
	end

	THE_THING.EdibleCorpses[rag] = nil
	local pos = rag:WorldSpaceCenter()
	local tr = util.TraceHull({
		start = pos + Vector(0, 0, 24),
		endpos = pos - Vector(0, 0, 256),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 72),
		filter = { rag, thing },
		mask = MASK_NPCSOLID_BRUSHONLY,
	})
	local spawnPos = tr.Hit and tr.HitPos or (pos + Vector(0, 0, 4))
	rag:Remove()

	THE_THING.SpawnBloodBurst(spawnPos + Vector(0, 0, 24), 10, 1.3)
	local crunch = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
	if crunch then thing:EmitSound(crunch, 90, math.random(76, 98), 1.0) end

	local underCap = THE_THING.CountActiveThings() < THE_THING.CVars.MaxThings:GetInt()
	local healthy = thing:Health() >= (thing:GetMaxHealth() * 0.65)
	if underCap and healthy and math.Rand(0, 1) < 0.55 then
		-- Reanimate / revive the unburned non-Thing corpse into a brand-new Thing!
		local cls
		if rec.wasHusky then
			cls = "npc_thing_dog"
		else
			cls = THE_THING.RandomFrom({ "npc_thing_assimilator", "npc_thing_palmer", "npc_thing_splitface", "npc_thing_norris", "npc_thing_spitter" })
		end
		local spawned = ents.Create(cls)
		if IsValid(spawned) then
			spawned:SetPos(spawnPos)
			spawned:SetAngles(Angle(0, math.random(0, 359), 0))
			spawned.InitialVictimModel = rec.model
			spawned.InitialVictimSkin = rec.skin
			spawned.InitialBodygroups = rec.bodygroups
			spawned.StartTransforming = true
			spawned.StartErupted = rec.wasHusky
			spawned:Spawn()
			spawned:Activate()
			THE_THING.BroadcastRadio("[OUTPOST 31] A Thing just revived an unburned corpse!", Color(255, 95, 70))
			return "revived"
		end
	end

	-- Otherwise consume the corpse for +1 Biomass & +55 HP!
	if thing.GrantConsumedBiomass then
		thing:GrantConsumedBiomass(1)
	else
		local newBio = (thing.GetBiomass and thing:GetBiomass() or 0) + 1
		if thing.SetBiomass then thing:SetBiomass(newBio) end
		thing:SetHealth(math.min(thing:GetMaxHealth(), thing:Health() + 55))
		if thing.CanEvolveToBlair and not thing.IsEvolving and newBio >= THE_THING.CVars.BlairThreshold:GetInt() then
			thing:EvolveIntoBlair()
		end
	end
	return "consumed"
end

-- Permanently char a dormant Thing corpse so it cannot revive
function THE_THING.IncinerateDormantCorpse(rag)
	if not IsValid(rag) then return end
	local rec = THE_THING.DormantCorpses[rag]
	if not rec or rec.burned then return end
	rec.burned = true
	THE_THING.DormantCorpses[rag] = nil

	rag:SetMaterial(THE_THING.Config.Models.CharMaterial)
	rag:SetColor(Color(32, 26, 24))
	if not rag:IsOnFire() then
		rag:Ignite(5)
	end
	rag:EmitSound(THE_THING.Config.Sounds.WireSizzle, 84, math.random(80, 98), 0.9)
	THE_THING.BroadcastRadio("[OUTPOST 31] Dormant Thing corpse incinerated permanently.", Color(255, 165, 80))
end

-- Create a server-tracked physics corpse that revives if not burned before thing_corpse_revive_time.
-- Uses tumbled prop_physics for custom single-mesh .mdls (never a frozen T-posed prop_ragdoll!) and a cleanly posed prop_ragdoll for HL2 humanoids.
function THE_THING.CreateRevivableCorpse(deadThing, dmginfo)
	if not IsValid(deadThing) then return nil end
	if not THE_THING.CVars.CorpseReviveEnable:GetBool() then return nil end

	local mdl = deadThing:GetModel() or ""
	local isCustomSingleMesh = string.StartWith(string.lower(mdl), "models/the_thing/")
	local basePos = deadThing:GetPos()
	local force = dmginfo and dmginfo:GetDamageForce() or vector_origin
	local corpse = nil

	if isCustomSingleMesh or deadThing:GetBoneCount() <= 1 then
		corpse = ents.Create("prop_physics")
		if not IsValid(corpse) then return nil end
		corpse:SetModel(mdl)
		corpse:SetPos(basePos + Vector(0, 0, 8))
		corpse:SetAngles(deadThing:GetAngles() + Angle(165, math.random(-25, 25), math.random(-20, 20)))
		corpse:SetSkin(deadThing:GetSkin() or 0)
		corpse:SetColor(deadThing:GetColor())
		corpse:Spawn()
		corpse:Activate()
		corpse:SetCollisionGroup(COLLISION_GROUP_DEBRIS_TRIGGER)
		corpse.IsThingDeadCorpse = true
		local phys = corpse:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
			local push = force:LengthSqr() > 1 and (force:GetNormalized() * 140) or VectorRand() * 65
			phys:SetVelocity(push + Vector(0, 0, 90))
			phys:AddAngleVelocity(Vector(math.Rand(-180, 180), math.Rand(-180, 180), math.Rand(-120, 120)))
		end
	else
		corpse = ents.Create("prop_ragdoll")
		if not IsValid(corpse) then return nil end
		corpse:SetModel(mdl)
		corpse:SetPos(basePos)
		corpse:SetAngles(deadThing:GetAngles())
		corpse:SetSkin(deadThing:GetSkin() or 0)
		corpse:SetColor(deadThing:GetColor())
		if deadThing:GetMaterial() ~= "" then
			corpse:SetMaterial(deadThing:GetMaterial())
		end
		corpse:Spawn()
		corpse:Activate()
		corpse:SetCollisionGroup(COLLISION_GROUP_DEBRIS_TRIGGER)

		local matchedAny = false
		for i = 0, corpse:GetPhysicsObjectCount() - 1 do
			local phys = corpse:GetPhysicsObjectNum(i)
			if IsValid(phys) then
				local bone = corpse:TranslatePhysBoneToBone(i)
				if bone and bone >= 0 then
					local bpos, bang = deadThing:GetBonePosition(bone)
					if bpos and bpos:DistToSqr(basePos) > 1 then
						phys:SetPos(bpos)
						if bang then phys:SetAngles(bang) end
						matchedAny = true
					end
				end
				phys:Wake()
				phys:EnableMotion(true)
				if force:LengthSqr() > 1 then
					phys:ApplyForceCenter(force * 0.04)
				else
					phys:SetVelocity(Vector(math.Rand(-25, 25), math.Rand(-25, 25), -35))
				end
			end
		end
		if not matchedAny then
			local rp = corpse:GetPhysicsObject()
			if IsValid(rp) then
				rp:Wake()
				rp:SetVelocity(Vector(math.Rand(-40, 40), math.Rand(-40, 40), -55))
			end
		end
	end

	local delay = math.Clamp(THE_THING.CVars.CorpseReviveTime:GetFloat(), 4, 60)
	corpse.IsThingDeadCorpse = true
	THE_THING.DormantCorpses[corpse] = {
		class = deadThing:GetClass(),
		model = deadThing.InitialVictimModel or nil,
		skin = deadThing.InitialVictimSkin or deadThing:GetSkin() or 0,
		bodygroups = deadThing.InitialBodygroups or (THE_THING.CaptureBodygroups and THE_THING.CaptureBodygroups(deadThing) or nil),
		biomass = deadThing.GetBiomass and deadThing:GetBiomass() or 0,
		reviveAt = CurTime() + delay,
		reviveStyle = PickCorpseReviveStyle(deadThing:GetClass()),
		burned = false,
		warned = false,
		reviveFXSent = false,
	}

	return corpse
end

-- Monitor dormant Thing corpses:
--   - Burning permanently cancels revival
--   - Extreme proximity (<= 52u) has a chance to pass a Delayed Infection (respecting Hazmat Bio-Seal!)
--   - Final 2.5s plays the writhing revival tendril + lifting spasm animation!
timer.Create("TheThing_CorpseReviveLoop", 0.5, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
		for rag, rec in pairs(THE_THING.DormantCorpses) do
			if IsValid(rag) and rec.reviveAt then rec.reviveAt = rec.reviveAt + 0.5 end
		end
		return
	end
	local now = CurTime()
	local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false

	for rag, rec in pairs(THE_THING.DormantCorpses) do
		if not IsValid(rag) then
			THE_THING.DormantCorpses[rag] = nil
		elseif rag:IsOnFire() then
			THE_THING.IncinerateDormantCorpse(rag)
		else
			local rPos = rag:WorldSpaceCenter()

			-- Extreme proximity contamination check (<= 52u) for unburned Thing corpses!
			for _, actor in ipairs(ents.FindInSphere(rPos, 56)) do
				if IsValid(actor) and not THE_THING.IsInfected(actor) and not THE_THING.IsIncubating(actor) then
					local eligible = false
					if actor:IsPlayer() and not ignorePlayers and actor:Alive() and not actor:HasGodMode() and THE_THING.CVars.PlayerInfection:GetBool() then
						eligible = true
					elseif (actor:IsNPC() or actor:GetClass() == "npc_thing_husky") and actor:Health() > 0 and THE_THING.CanInfectNPC(actor) then
						eligible = true
					end
					if eligible and now >= (actor.NextCorpseInfectRoll or 0) then
						actor.NextCorpseInfectRoll = now + 1.0
						local infected = THE_THING.RollInfectionWithHazmat and THE_THING.RollInfectionWithHazmat(actor, 0.16, 15) or (math.Rand(0, 1) < 0.16)
						if infected and THE_THING.ApplyDelayedInfection then
							THE_THING.ApplyDelayedInfection(actor, rag, "corpse_contact")
							if actor:IsPlayer() then
								actor:EmitSound("physics/flesh/flesh_squishy_impact_soft1.wav", 62, 92, 0.7)
							end
						end
					end
				end
			end

			local rem = rec.reviveAt - now
			if rem <= 2.6 and rem > 0 then
				-- Dramatic revival animation: grounded bone-crack spasm (style 0) or writhing tendrils (style 1) without launching the ragdoll!
				if not rec.reviveFXSent then
					rec.reviveFXSent = true
					net.Start("TheThing_CorpseReviveFX")
						net.WriteEntity(rag)
						net.WriteFloat(rem + 0.15)
						net.WriteUInt(rec.reviveStyle or 0, 2)
					net.Broadcast()
				end
				if not rec.warned then
					rec.warned = true
					local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
					if snd then rag:EmitSound(snd, 84, math.random(78, 95), 0.95) end
				end
				THE_THING.SpawnBloodBurst(rPos, 2, 0.75)
				local liftFrac = math.Clamp(1 - (rem / 2.6), 0.1, 1.0)
				local boneCount = rag:GetPhysicsObjectCount()
				if boneCount and boneCount > 0 then
					for bi = 0, boneCount - 1 do
						local bPhys = rag:GetPhysicsObjectNum(bi)
						ClampGroundedTwitch(bPhys, VectorRand() * 14 + Vector(0, 0, 18 + liftFrac * 14), 45, 35, -60)
					end
				else
					local phys = rag:GetPhysicsObject()
					ClampGroundedTwitch(phys, VectorRand() * 14 + Vector(0, 0, 18 + liftFrac * 14), 45, 35, -60)
				end
			elseif rem <= 0 then
				THE_THING.DormantCorpses[rag] = nil
				local pos = rPos
				local isSmall = (rec.class == "npc_thing_bloodcrawler" or rec.class == "npc_thing_spiderhead")
				local tr = util.TraceHull({
					start = pos + Vector(0, 0, isSmall and 12 or 24),
					endpos = pos - Vector(0, 0, 256),
					mins = isSmall and Vector(-8, -8, 0) or Vector(-16, -16, 0),
					maxs = isSmall and Vector(8, 8, 18) or Vector(16, 16, 72),
					filter = rag,
					mask = MASK_NPCSOLID_BRUSHONLY,
				})
				local spawnPos = tr.Hit and (tr.HitPos + Vector(0, 0, 2)) or (pos + Vector(0, 0, 4))
				rag:Remove()

				if THE_THING.CountActiveThings() < (THE_THING.CVars.MaxThings:GetInt() + 2) then
					local revived = ents.Create(rec.class)
					if IsValid(revived) then
						revived:SetPos(spawnPos)
						revived:SetAngles(Angle(0, math.random(0, 359), 0))
						revived.InitialVictimModel = rec.model
						revived.InitialVictimSkin = rec.skin
						revived.InitialBodygroups = rec.bodygroups
						revived.InitialBiomass = rec.biomass
						revived.StartTransforming = true
						revived.TransformDuration = 1.6
						revived.ReviveHealthFrac = THE_THING.Config.CorpseRevive.ReviveHealthFraction or 0.65
						revived:Spawn()
						revived:Activate()
						if revived.loco then revived.loco:SetVelocity(vector_origin) end

						if revived.GetClass and revived:GetClass() == "npc_thing_dog" and revived.TriggerEruption then
							revived:TriggerEruption(nil)
						end

						if rec.class == "npc_thing_bloodcrawler" then
							THE_THING.SpawnBloodBurst(spawnPos + Vector(0, 0, 10), 6, 0.9)
							local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
							if snd then revived:EmitSound(snd, 84, math.random(135, 160), 0.95) end
							THE_THING.BroadcastRadio("[OUTPOST 31] IT WASN'T BURNED! A dormant Blood Crawler just revived!", Color(255, 75, 65))
						else
							THE_THING.SpawnBloodBurst(spawnPos + Vector(0, 0, 28), 10, 1.3)
							local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
							if snd then revived:EmitSound(snd, 96, math.random(82, 102), 1.0) end
							THE_THING.BroadcastRadio("[OUTPOST 31] IT WASN'T BURNED! A dormant Thing corpse just revived!", Color(255, 75, 65))
						end
					end
				end
			end
		end
	end
end)
