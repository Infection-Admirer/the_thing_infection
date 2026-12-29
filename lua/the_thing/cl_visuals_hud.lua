-- The Thing: Outpost 31 Infection
-- Clientside procedural horror attachments, Blood Test FX, Outpost 31 HUD banners, and Admin ESP

THE_THING = THE_THING or {}

local AdminESPTargets = {}
local AdminESPTrust = {}
local RadioBanner = { text = "", color = Color(240, 190, 90), endTime = 0 }
local PlayerHUDState = { infected = false, transformed = false, biomass = 0 }
local SpiderQTEState = { active = false, timeLeft = 0, progress = 0, key = "SPACE", updatedAt = 0 }
if THE_THING._ManagedProps then
	for _, listProps in pairs(THE_THING._ManagedProps) do
		if istable(listProps) then
			for _, mdl in ipairs(listProps) do
				if IsValid(mdl) then
					mdl:Remove()
				end
			end
		end
	end
end
local ManagedProps = {} -- [ent] = { csModel1, csModel2, ... }
THE_THING._ManagedProps = ManagedProps

local TENTACLE_MAT = CreateMaterial("TheThing_SolidFleshTentacle_v2", "UnlitGeneric", {
	["$basetexture"] = "vgui/white",
	["$vertexcolor"] = 1,
	["$nocull"] = 1,
})
local TENTACLE_COL_DARK = Color(36, 4, 6, 255)
local TENTACLE_COL_BRIGHT = Color(72, 9, 12, 255)
local TENTACLE_COL_SHEEN = Color(102, 16, 19, 255)

-- Wall-safe trace clamp for tentacles so they slide along walls/floors/ceilings/closed doors instead of clipping through!
local function ClipTentacleStep(prevPt, desiredPt, ignoreEnt)
	local tr = util.TraceLine({
		start = prevPt,
		endpos = desiredPt,
		mask = MASK_SOLID_BRUSHONLY,
	})
	if tr.Hit then
		return tr.HitPos + tr.HitNormal * 2.5, tr.HitNormal
	end
	local trDoor = util.TraceLine({
		start = prevPt,
		endpos = desiredPt,
		filter = ignoreEnt,
		mask = MASK_SOLID,
	})
	if trDoor.Hit and IsValid(trDoor.Entity) then
		local cls = trDoor.Entity:GetClass()
		if cls == "prop_door_rotating" or cls == "func_door" or cls == "func_door_rotating" then
			return trDoor.HitPos + trDoor.HitNormal * 2.5, trDoor.HitNormal
		end
	end
	return desiredPt, nil
end

-- Draw a smooth, curved, 12-segment wet cylindrical 3D flesh tentacle (wall-safe!)
local function DrawFleshTentacle(origin, forwardDir, rightDir, upDir, length, baseWidth, seed, now, safeCenter, ignoreEnt)
	local segments = 12
	local pts = {}
	local checkWalls = true
	local localPly = LocalPlayer()
	if IsValid(localPly) then
		checkWalls = (localPly:EyePos():DistToSqr(origin) < (1400 * 1400))
	end

	local rootPt = origin
	if checkWalls and safeCenter then
		rootPt = ClipTentacleStep(safeCenter, origin, ignoreEnt)
	end
	pts[0] = rootPt

	local wallNormal = nil
	local rawPrev = origin

	for i = 1, segments do
		local t = i / segments
		local wave1 = math.sin(now * 4.8 - t * 4.2 + seed) * (6 + t * 15) * t
		local wave2 = math.cos(now * 3.6 - t * 3.3 + seed * 1.7) * (5 + t * 12) * t
		local droop = -t * t * (length * 0.16)

		local rawDesired = origin
			+ forwardDir * (length * t)
			+ rightDir * wave1
			+ upDir * (wave2 + droop)

		if checkWalls then
			local step = rawDesired - rawPrev
			if wallNormal then
				local into = step:Dot(wallNormal)
				if into < 0 then
					step = step - wallNormal * into
				end
			end
			local clamped, hitNrm = ClipTentacleStep(pts[i - 1], pts[i - 1] + step, ignoreEnt)
			pts[i] = clamped
			if hitNrm then
				wallNormal = hitNrm
			end
		else
			pts[i] = rawDesired
		end
		rawPrev = rawDesired
	end

	render.SetMaterial(TENTACLE_MAT)

	-- Outer fleshy muscle body
	render.StartBeam(segments + 1)
	for i = 0, segments do
		local t = i / segments
		local width = Lerp(t ^ 0.85, baseWidth, 0.9)
		local col = (i % 2 == 0) and TENTACLE_COL_DARK or TENTACLE_COL_BRIGHT
		render.AddBeam(pts[i], width, t * 2.0, col)
	end
	render.EndBeam()

	-- Subtle wet crimson highlight vein along the core
	render.StartBeam(segments + 1)
	for i = 0, segments do
		local t = i / segments
		local width = Lerp(t ^ 0.85, baseWidth * 0.42, 0.4)
		render.AddBeam(pts[i], width, t * 2.0, TENTACLE_COL_SHEEN)
	end
	render.EndBeam()
end

-- Clean up any clientside horror attachments belonging to an entity
local function CleanupEntityProps(ent)
	local listProps = ManagedProps[ent]
	if not listProps then return end
	for _, mdl in ipairs(listProps) do
		if IsValid(mdl) then
			mdl:Remove()
		end
	end
	ManagedProps[ent] = nil
end

hook.Add("EntityRemoved", "TheThing_CleanupCSModels", function(ent)
	CleanupEntityProps(ent)
end)

-- Periodic garbage-collection sweep for any invalidated entities
timer.Create("TheThing_CSModelSweep", 1.0, 0, function()
	for ent, listProps in pairs(ManagedProps) do
		local stillTransformed = IsValid(ent) and (
			(THE_THING.IsThingMonster(ent) and (not ent.GetIsTransformed or ent:GetIsTransformed()))
			or (ent:IsPlayer() and ent:Alive() and ent:GetNWBool("TheThing_PlayerTransformed", false))
		)
		if not stillTransformed then
			CleanupEntityProps(ent)
		end
	end
end)

-- Lazily build organic bone/flesh burst props (zero flat ceiling-cap geometry)
local function HasClientModel(mdl)
	return file.Exists(mdl, "GAME")
end

local function EnsureHorrorProps(ent)
	local vis = (ent.GetVisualVariant and ent:GetVisualVariant() or 1)
	if vis < 1 then vis = 1 end
	if ManagedProps[ent] then
		if ManagedProps[ent]._vis == vis then
			return ManagedProps[ent]
		end
		CleanupEntityProps(ent)
	end

	local props = { _vis = vis }
	local variant = "player"
	if ent.GetThingVariant then
		variant = ent:GetThingVariant()
	end

	local function addProp(mdl, role, idx, col, keepNativeMat)
		local cs = ClientsideModel(mdl, RENDERGROUP_OPAQUE)
		if IsValid(cs) then
			cs:SetNoDraw(true)
			if not keepNativeMat then
				cs:SetMaterial(THE_THING.Config.Models.FleshMaterial)
				cs:SetColor(col or Color(195, 95, 95))
			else
				cs:SetColor(Color(255, 255, 255))
			end
			cs.ThingRole = role
			cs.ThingIndex = idx
			table.insert(props, cs)
		end
	end

	if variant == "severed_limb" then
		-- Animated custom crawling limb carries its own anatomy; stump tendrils are drawn procedurally
	elseif variant == "spiderhead" then
		-- Custom movie spider_head.mdl stays cohesive across all looks
	elseif variant == "bloodcrawler" then
		-- Custom crimson crawler models + short procedural tendrils
	elseif variant == "immobile" then
		-- Custom immobile_thing.mdl stays cohesive across all looks
	elseif variant == "palmer" then
		-- Massive bone-anchored HL2 Chest-Maw with 12 jagged fangs & curling tongue!
		if HasClientModel("models/the_thing/palmer_chestmaw.mdl") then
			addProp("models/the_thing/palmer_chestmaw.mdl", "palmer_maw", 1, nil, true)
		end
		local ribCount = (vis == 2) and 6 or 4
		for i = 1, ribCount do
			addProp("models/Gibs/HGIBS_rib.mdl", "rib", i, Color(195 - i * 3, 75 - i * 2, 75 - i * 2))
		end
		if vis == 3 and HasClientModel("models/the_thing/bennings_claw.mdl") then
			addProp("models/the_thing/bennings_claw.mdl", "bennings_claw", 1, nil, true)
		end
	elseif variant == "splitface" then
		-- Fused screaming second head right beside face + stretched fleshy sinew bridge + claws!
		addProp("models/Gibs/HGIBS.mdl", "split_head2", 1, Color(215, 138, 128))
		addProp("models/Gibs/Antlion_gib_medium_2.mdl", "split_bridge", 1, Color(155, 42, 46))
		addProp("models/Gibs/HGIBS_scapula.mdl", "split_shoulder", 1, Color(175, 58, 60))
		if vis == 2 then
			if HasClientModel("models/the_thing/bennings_claw.mdl") then
				addProp("models/the_thing/bennings_claw.mdl", "bennings_claw", 1, nil, true)
				addProp("models/the_thing/bennings_claw.mdl", "bennings_claw_l", 2, nil, true)
			end
		elseif vis == 3 then
			if HasClientModel("models/the_thing/norris_stalker_claws.mdl") then
				addProp("models/the_thing/norris_stalker_claws.mdl", "norris_claw_r", 1, nil, true)
			end
		else
			if HasClientModel("models/the_thing/bennings_claw.mdl") then
				addProp("models/the_thing/bennings_claw.mdl", "bennings_claw", 1, nil, true)
			end
		end
	elseif variant == "norris" then
		-- Upgraded custom Norris-Thing chest split + elongated scythe claws!
		if HasClientModel("models/the_thing/norris_chest_split.mdl") then
			addProp("models/the_thing/norris_chest_split.mdl", "norris_chest", 1, nil, true)
		end
		if vis == 3 then
			if HasClientModel("models/the_thing/bennings_claw.mdl") then
				addProp("models/the_thing/bennings_claw.mdl", "bennings_claw", 1, nil, true)
			end
		else
			if HasClientModel("models/the_thing/norris_stalker_claws.mdl") then
				addProp("models/the_thing/norris_stalker_claws.mdl", "norris_claw_r", 1, nil, true)
				addProp("models/the_thing/norris_stalker_claws.mdl", "norris_claw_l", 2, nil, true)
			end
		end
		addProp("models/Gibs/HGIBS_spine.mdl", "spine", 1, Color(195, 78, 80))
		addProp("models/Gibs/HGIBS_scapula.mdl", "split_shoulder", 1, Color(170, 56, 58))
	elseif variant == "spitter" then
		-- Upgraded custom Bile-Spitter glands & connected corrosive mandibles (v2)!
		if HasClientModel("models/the_thing/spitter_bile_sacs.mdl") then
			addProp("models/the_thing/spitter_bile_sacs.mdl", "spitter_sacs_mdl", 1, nil, true)
		end
		if vis ~= 3 and HasClientModel("models/the_thing/spitter_acid_jaw_v2.mdl") then
			addProp("models/the_thing/spitter_acid_jaw_v2.mdl", "spitter_jaw_mdl", 1, nil, true)
		end
		addProp("models/Gibs/HGIBS_rib.mdl", "rib", 1, Color(192, 148, 88))
		addProp("models/Gibs/HGIBS_rib.mdl", "rib", 2, Color(192, 148, 88))
		if vis == 3 then
			addProp("models/Gibs/Antlion_gib_medium_1.mdl", "spitter_sac", 1, Color(168, 178, 76))
			addProp("models/Gibs/Antlion_gib_medium_2.mdl", "spitter_sac", 2, Color(152, 168, 66))
		end
	elseif variant == "blair" then
		-- Unified HL2 Blair-Thing Apex (all 3 looks on Fast.mdl stripped): crest, crown, optional chestmaw & scythes!
		if HasClientModel("models/the_thing/blair_crest.mdl") then
			addProp("models/the_thing/blair_crest.mdl", "blair_crest", 1, nil, true)
		end
		if vis == 2 and HasClientModel("models/the_thing/blair_tendril_crown.mdl") then
			addProp("models/the_thing/blair_tendril_crown.mdl", "blair_crown", 1, nil, true)
		elseif vis == 3 and HasClientModel("models/the_thing/palmer_chestmaw.mdl") then
			addProp("models/the_thing/palmer_chestmaw.mdl", "palmer_maw", 1, nil, true)
		end
		if vis == 3 and HasClientModel("models/the_thing/norris_stalker_claws.mdl") then
			addProp("models/the_thing/norris_stalker_claws.mdl", "norris_claw_r", 1, nil, true)
			addProp("models/the_thing/norris_stalker_claws.mdl", "norris_claw_l", 2, nil, true)
		elseif HasClientModel("models/the_thing/bennings_claw.mdl") then
			addProp("models/the_thing/bennings_claw.mdl", "blair_claw_r", 1, nil, true)
			addProp("models/the_thing/bennings_claw.mdl", "blair_claw_l", 2, nil, true)
		end
		addProp("models/Gibs/HGIBS.mdl", "blair_head_main", 1, Color(205, 125, 118))
		addProp("models/Gibs/HGIBS.mdl", "blair_skull2", 1, Color(190, 115, 108))
		addProp("models/Gibs/Antlion_gib_medium_1.mdl", "mass", 1, Color(165, 52, 56))
		addProp("models/Gibs/Antlion_gib_medium_1.mdl", "mass", 2, Color(170, 58, 60))
	elseif variant == "amalgam" then
		-- All 3 looks use custom all-flesh amalgam_thing_v3.mdl!
		if vis == 2 and HasClientModel("models/the_thing/blair_tendril_crown.mdl") then
			addProp("models/the_thing/blair_tendril_crown.mdl", "blair_crown", 1, nil, true)
		elseif vis == 3 then
			addProp("models/Gibs/HGIBS_spine.mdl", "spine", 1, Color(195, 108, 102))
			addProp("models/Gibs/HGIBS_rib.mdl", "rib", 1, Color(198, 118, 112))
			addProp("models/Gibs/HGIBS_rib.mdl", "rib", 2, Color(198, 118, 112))
		end
	elseif variant == "dog" then
		if vis == 2 then
			addProp("models/Gibs/HGIBS_rib.mdl", "dog_rib", 1, Color(198, 72, 74))
			addProp("models/Gibs/HGIBS_rib.mdl", "dog_rib", 2, Color(190, 66, 68))
			addProp("models/Gibs/HGIBS_spine.mdl", "dog_spine", 1, Color(185, 62, 66))
		elseif vis == 3 then
			addProp("models/Gibs/HGIBS_spine.mdl", "dog_spine", 1, Color(178, 138, 132))
		end
	else
		-- Assimilator & Transformed Player: chest rib burst & twisted spinal ridge
		addProp("models/Gibs/HGIBS_rib.mdl", "rib", 1, Color(205, 95, 95))
		addProp("models/Gibs/HGIBS_rib.mdl", "rib", 2, Color(205, 95, 95))
		addProp("models/Gibs/HGIBS_spine.mdl", "spine", 1, Color(195, 90, 90))
	end

	ManagedProps[ent] = props
	return props
end

local function GetTorsoAnchor(ent)
	local b = ent:LookupBone("ValveBiped.Bip01_Spine2")
	if not b or b < 0 then
		b = ent:LookupBone("ValveBiped.Bip01_Spine1")
	end
	if b and b >= 0 then
		local pos, ang = ent:GetBonePosition(b)
		if pos and pos ~= ent:GetPos() and pos:LengthSqr() > 1 then
			return pos, ang
		end
	end
	return ent:WorldSpaceCenter(), ent:GetAngles()
end

local function BasisAngle(fwd, up)
	local f = fwd:GetNormalized()
	local r = f:Cross(up)
	if r:LengthSqr() < 0.001 then return f:Angle() end
	r:Normalize()
	local u = r:Cross(f):GetNormalized()
	return f:AngleEx(u)
end

-- Rotate a $staticprop (+Y / -Right forward) angle by -90 deg around its own Up axis so +Y aligns with forward (+X)
local function StaticPropAngle(ang)
	local a = Angle(ang.p, ang.y, ang.r)
	a:RotateAroundAxis(a:Up(), -90)
	return a
end

local function DrawCreatureHorror(ent, variant, now)
	local props = EnsureHorrorProps(ent)
	local torsoPos = GetTorsoAnchor(ent)
	local ang = ent:GetAngles()
	local fwd = ang:Forward()
	local right = ang:Right()
	local up = ang:Up()
	local seedBase = ent:EntIndex() * 1.37

	-- Compute live transformation animation progress (0 -> 1 over 2s)
	local growFrac = 1.0
	local isTransforming = false
	local isSneaking = ent:GetNWBool("TheThing_Sneaking", false)
	local isVenting = ent:GetNWBool("TheThing_VentCrawling", false)
	local atkAge = now - (ent:GetNWFloat("TheThing_LastAttackTime", -10))

	if isVenting or isSneaking then
		-- Hunched stealth / crouched duct-crawl posture!
		local spineB = ent:LookupBone("ValveBiped.Bip01_Spine2")
		if spineB and spineB >= 0 then
			local pitch = isVenting and 48 or 24
			local sway = math.sin(now * (isVenting and 10 or 5) + seedBase) * (isVenting and 9 or 4)
			ent:ManipulateBoneAngles(spineB, Angle(pitch, sway, 0))
		end
	elseif atkAge >= 0 and atkAge < 0.34 then
		-- Snappy violent shoulder/arm lunge impulse synced to melee strikes!
		local p = math.sin((atkAge / 0.34) * math.pi)
		local rArm = ent:LookupBone("ValveBiped.Bip01_R_UpperArm")
		local lArm = ent:LookupBone("ValveBiped.Bip01_L_UpperArm")
		local sp = ent:LookupBone("ValveBiped.Bip01_Spine2")
		if rArm and rArm >= 0 then ent:ManipulateBoneAngles(rArm, Angle(p * 52, -p * 34, -p * 18)) end
		if lArm and lArm >= 0 then ent:ManipulateBoneAngles(lArm, Angle(-p * 38, p * 26, p * 14)) end
		if sp and sp >= 0 then ent:ManipulateBoneAngles(sp, Angle(p * 20, p * 14, 0)) end
		ent._ThingDirtyBonePose = true
	elseif ent._ThingDirtyBonePose then
		ent._ThingDirtyBonePose = nil
		local sp = ent:LookupBone("ValveBiped.Bip01_Spine2")
		if sp and sp >= 0 then ent:ManipulateBoneAngles(sp, Angle(14, 8, -10)) end
		local rArm = ent:LookupBone("ValveBiped.Bip01_R_UpperArm")
		local lArm = ent:LookupBone("ValveBiped.Bip01_L_UpperArm")
		if rArm and rArm >= 0 then ent:ManipulateBoneAngles(rArm, Angle(18, -26, -15)) end
		if lArm and lArm >= 0 then ent:ManipulateBoneAngles(lArm, Angle(-15, 22, 12)) end
	end

	if isVenting or isSneaking then
		ent._ThingDirtyBonePose = true
	end

	if ent.GetTransformEnd and ent.GetTransformStart then
		local endT = ent:GetTransformEnd()
		local startT = ent:GetTransformStart()
		if endT > now and endT > startT then
			isTransforming = true
			growFrac = math.Clamp((now - startT) / (endT - startT), 0.08, 1.0)

			-- Violent bone convulsions & progressive limb stretching during transformation!
			local spasm = math.sin(now * 42 + seedBase)
			local spasm2 = math.cos(now * 34 + seedBase * 1.3)
			local headB = ent:LookupBone("ValveBiped.Bip01_Head1")
			if headB and headB >= 0 then
				ent:ManipulateBoneAngles(headB, Angle(spasm * 38, spasm2 * 30, 28 + spasm * 22))
				ent:ManipulateBoneScale(headB, Vector(1 + growFrac * 0.22, 1 + growFrac * 0.34, 1 + growFrac * 0.18))
			end
			local spineB = ent:LookupBone("ValveBiped.Bip01_Spine2")
			if spineB and spineB >= 0 then
				ent:ManipulateBoneAngles(spineB, Angle(spasm2 * 24, spasm * 18, spasm * 14))
			end
			local armL = ent:LookupBone("ValveBiped.Bip01_L_UpperArm")
			local armR = ent:LookupBone("ValveBiped.Bip01_R_UpperArm")
			if armL and armL >= 0 then
				ent:ManipulateBoneAngles(armL, Angle(-20 + spasm * 35, 22 + spasm2 * 25, spasm * 20))
			end
			if armR and armR >= 0 then
				ent:ManipulateBoneAngles(armR, Angle(20 - spasm * 35, -26 - spasm2 * 25, -spasm * 20))
			end
		end
	end

	-- 1. Draw organic bone/flesh burst props LOCKED flush to live bone position & orientation!
	local severedMask = (ent.GetSeveredLimbMask and ent:GetSeveredLimbMask() or 0)
	local leftArmLost = bit.band(severedMask, 1) ~= 0
	local rightArmLost = bit.band(severedMask, 2) ~= 0
	local leftLegLost = bit.band(severedMask, 4) ~= 0
	local rightLegLost = bit.band(severedMask, 8) ~= 0
	local safeCenter = ent:WorldSpaceCenter()
	local mdlLower = string.lower(ent:GetModel() or "")
	local isCustomMdl = string.StartWith(mdlLower, "models/the_thing/")
	local isFastMdl = string.find(mdlLower, "fast.mdl", 1, true) ~= nil
	local isAmalgMdl = string.find(mdlLower, "amalgam_thing", 1, true) ~= nil

	-- Compute true right-handed bone-aligned Spine2 basis (handles human/Combine, fast.mdl, and amalgam_thing_v3.mdl!)
	local spinePos, spineAng = torsoPos, ang
	local sb = ent:LookupBone("ValveBiped.Bip01_Spine2") or ent:LookupBone("ValveBiped.Bip01_Spine1")
	if sb and sb >= 0 then
		local spos, sang = ent:GetBonePosition(sb)
		if spos and spos ~= ent:GetPos() and spos:LengthSqr() > 1 then
			spinePos = spos
			if sang then
				if isFastMdl then
					spineAng = BasisAngle(sang:Forward(), sang:Right())
				elseif isAmalgMdl then
					spineAng = BasisAngle(sang:Right(), sang:Up())
				elseif not isCustomMdl then
					spineAng = BasisAngle(-sang:Right(), sang:Forward())
				end
			end
		end
	end
	local sFwd, sRight, sUp = spineAng:Forward(), spineAng:Right(), spineAng:Up()

	-- Compute true right-handed bone-aligned Head1 basis (skip on fast.mdl whose Head1 bone stays at origin)
	local headPos, headAng = spinePos + sUp * 14 + sFwd * 2, spineAng
	if not isFastMdl then
		local hb = ent:LookupBone("ValveBiped.Bip01_Head1")
		if hb and hb >= 0 then
			local hpos, hang = ent:GetBonePosition(hb)
			if hpos and hpos ~= ent:GetPos() and hpos:LengthSqr() > 1 then
				headPos = hpos
				if hang then
					if isAmalgMdl then
						headAng = BasisAngle(hang:Right(), hang:Up())
					elseif not isCustomMdl then
						headAng = BasisAngle(hang:Right(), -hang:Up())
					end
				end
			end
		end
	end
	local hFwd, hRight, hUp = headAng:Forward(), headAng:Right(), headAng:Up()

	for _, cs in ipairs(props) do
		if IsValid(cs) then
			local idx = cs.ThingIndex or 1
			local side = (idx % 2 == 0) and 1 or -1
			local role = cs.ThingRole

			if (role == "bennings_claw" or role == "norris_claw_r" or role == "blair_claw_r" or role == "amalgam_scythe_r") and rightArmLost then
				-- arm severed: hide distal claw/scythe
			elseif (role == "bennings_claw_l" or role == "norris_claw_l" or role == "blair_claw_l" or role == "amalgam_scythe_l") and leftArmLost then
				-- arm severed: hide distal claw/scythe
			elseif role == "skull" or role == "skull_carapace" then
				local pos = ent:GetPos() + Vector(0, 0, 12) + fwd * 2
				local sway = Angle(165 + math.sin(now * 8) * 10, ang.y + math.cos(now * 6) * 14, math.sin(now * 9) * 12)
				cs:SetPos(pos)
				cs:SetAngles(sway)
				cs:SetModelScale(1.22, 0)
				cs:DrawModel()
			elseif role == "rib" then
				local isBlair = (variant == "blair" or variant == "amalgam")
				local scale = (isBlair and 1.45 or 1.05) * growFrac
				local chestPos = spinePos + sFwd * (isBlair and 4.5 or 2.5) + sRight * (side * (isBlair and 6.5 or 3.5)) + sUp * (isBlair and 1.5 or 0.8)
				local ribAng = Angle(spineAng.p + 25 + math.sin(now * (isTransforming and 24 or 4) + idx) * (isTransforming and 22 or 8), spineAng.y + side * 52, spineAng.r + side * 35)
				cs:SetPos(chestPos)
				cs:SetAngles(ribAng)
				cs:SetModelScale(scale, 0)
				cs:DrawModel()
			elseif role == "spine" then
				local isBlair = (variant == "blair" or variant == "amalgam")
				local backPos = spinePos - sFwd * (isBlair and 5.5 or 3.8) + sUp * (isBlair and 6.5 or 4.5)
				local spAng = Angle(spineAng.p - 35 + math.sin(now * (isTransforming and 22 or 5)) * (isTransforming and 20 or 10), spineAng.y + 180, spineAng.r + math.cos(now * 4) * 14)
				cs:SetPos(backPos)
				cs:SetAngles(spAng)
				cs:SetModelScale((isBlair and 1.38 or 1.02) * growFrac, 0)
				cs:DrawModel()
			elseif role == "mass" then
				local shoulderPos = spinePos + sRight * (side * 10.5) + sFwd * 0.5 + sUp * (4 + idx * 2.5)
				cs:SetPos(shoulderPos)
				cs:SetAngles(Angle(spineAng.p + now * 12 * side, spineAng.y + side * 40, spineAng.r + 20 * side))
				cs:SetModelScale((1.15 + math.sin(now * 6 + idx) * 0.08) * growFrac, 0)
				cs:DrawModel()
			elseif role == "palmer_maw" then
				cs:SetPos(spinePos + sFwd * 2.8 + sUp * 0.6)
				cs:SetAngles(Angle(spineAng.p + math.sin(now * 6) * 4, spineAng.y, spineAng.r))
				cs:SetModelScale(((variant == "blair" or variant == "amalgam") and 1.28 or 1.10) * growFrac, 0)
				cs:DrawModel()
			elseif role == "norris_chest" then
				local a = StaticPropAngle(spineAng)
				a:RotateAroundAxis(sRight, math.sin(now * 8) * 4)
				cs:SetPos(spinePos + sFwd * 1.6 + sUp * 0.2)
				cs:SetAngles(a)
				cs:SetModelScale(1.06 * growFrac, 0)
				cs:DrawModel()
			elseif role == "spitter_sacs_mdl" then
				local throb = 1.0 + math.sin(now * 6.5) * 0.07
				local a = StaticPropAngle(spineAng)
				a:RotateAroundAxis(sRight, math.sin(now * 4) * 3)
				cs:SetPos(spinePos + sFwd * 5.8 + sUp * 0.4)
				cs:SetAngles(a)
				cs:SetModelScale(1.16 * throb * growFrac, 0)
				cs:DrawModel()
			elseif role == "spitter_jaw_mdl" then
				local a = StaticPropAngle(headAng)
				a:RotateAroundAxis(hRight, math.sin(now * 9) * 5)
				cs:SetPos(headPos + hFwd * 4.6 - hUp * 1.4)
				cs:SetAngles(a)
				cs:SetModelScale(1.12 * growFrac, 0)
				cs:DrawModel()
			elseif role == "blair_crown" then
				local a = StaticPropAngle(spineAng)
				a:RotateAroundAxis(sRight, math.sin(now * 3.8) * 3)
				cs:SetPos(spinePos - sFwd * 1.8 + sUp * 3.2)
				cs:SetAngles(a)
				cs:SetModelScale(1.18 * growFrac, 0)
				cs:DrawModel()
			elseif role == "amalgam_torso" then
				cs:SetPos(spinePos + sFwd * 2.4 + sUp * 2.0)
				cs:SetAngles(Angle(spineAng.p + math.sin(now * 4.5) * 3, spineAng.y, spineAng.r))
				cs:SetModelScale(1.16 * growFrac, 0)
				cs:DrawModel()
			elseif role == "bennings_claw" or role == "bennings_claw_l" or role == "norris_claw_r" or role == "norris_claw_l" or role == "blair_claw_r" or role == "blair_claw_l" or role == "amalgam_scythe_r" or role == "amalgam_scythe_l" then
				local isLeft = (role == "bennings_claw_l" or role == "norris_claw_l" or role == "blair_claw_l" or role == "amalgam_scythe_l")
				local isNorrisClaw = (role == "norris_claw_r" or role == "norris_claw_l")
				local boneName = isLeft and "ValveBiped.Bip01_L_Hand" or "ValveBiped.Bip01_R_Hand"
				local hb = ent:LookupBone(boneName)
				local hPos, hAng = spinePos + sRight * (isLeft and -14 or 14), spineAng
				if hb and hb >= 0 then
					local bp, ba = ent:GetBonePosition(hb)
					if bp and bp ~= ent:GetPos() then hPos, hAng = bp, ba end
				end
				cs:SetPos(hPos)
				cs:SetAngles(isNorrisClaw and StaticPropAngle(hAng) or hAng)
				local cScale = (role == "bennings_claw" or role == "bennings_claw_l") and 1.12
					or (isNorrisClaw and 1.02)
					or ((role == "amalgam_scythe_r" or role == "amalgam_scythe_l") and 1.16)
					or 1.22
				cs:SetModelScale(cScale * growFrac, 0)
				cs:DrawModel()
			elseif role == "split_head2" then
				cs:SetPos(headPos + hRight * 5.2 + hFwd * 1.8 + hUp * 1.2)
				cs:SetAngles(Angle(headAng.p - 12 + math.sin(now * 7) * 5, headAng.y - 12, headAng.r + 18))
				cs:SetModelScale(1.36 * growFrac, 0)
				cs:DrawModel()
			elseif role == "split_bridge" then
				cs:SetPos(headPos + hRight * 2.8 + hFwd * 1.2 + hUp * 0.6)
				cs:SetAngles(Angle(headAng.p + 10, headAng.y - 10, headAng.r + 42))
				cs:SetModelScale(1.02 * growFrac, 0)
				cs:DrawModel()
			elseif role == "split_shoulder" then
				cs:SetPos(spinePos + sRight * 8.5 + sUp * 4.2 + sFwd * 0.5)
				cs:SetAngles(Angle(spineAng.p - 15, spineAng.y - 35, spineAng.r + 30))
				cs:SetModelScale(1.18 * growFrac, 0)
				cs:DrawModel()
			elseif role == "blair_crest" then
				cs:SetPos(spinePos + sFwd * 3.0 + sUp * 2.0)
				cs:SetAngles(Angle(spineAng.p + math.sin(now * 4) * 3, spineAng.y, spineAng.r))
				cs:SetModelScale(1.16 * growFrac, 0)
				cs:DrawModel()
			elseif role == "blair_head_main" then
				cs:SetPos(headPos + hFwd * 1.0 + hUp * 1.0)
				cs:SetAngles(Angle(headAng.p + 10 + math.sin(now * 4) * 6, headAng.y + math.cos(now * 3) * 8, headAng.r + 12))
				cs:SetModelScale(1.65 * growFrac, 0)
				cs:DrawModel()
			elseif role == "blair_skull2" then
				cs:SetPos(spinePos + sRight * 13 + sUp * 11 + sFwd * 3.5)
				cs:SetAngles(Angle(spineAng.p - 18 + math.sin(now * 5) * 8, spineAng.y - 22, spineAng.r - 16))
				cs:SetModelScale(1.52 * growFrac, 0)
				cs:DrawModel()
			elseif role == "dog_rib" then
				local pos = spinePos + sUp * 3.5 + sRight * (side * 4.2)
				cs:SetPos(pos)
				cs:SetAngles(Angle(spineAng.p - 20 + math.sin(now * 5 + idx) * 10, spineAng.y + side * 75, spineAng.r + side * 45))
				cs:SetModelScale(1.05 * growFrac, 0)
				cs:DrawModel()
			elseif role == "dog_spine" then
				local pos = spinePos + sUp * 6.5 - sFwd * 2.5
				cs:SetPos(pos)
				cs:SetAngles(Angle(spineAng.p - 55 + math.sin(now * 6) * 8, spineAng.y, spineAng.r))
				cs:SetModelScale(1.02 * growFrac, 0)
				cs:DrawModel()
			elseif role == "norris_rib" then
				local tier = (idx <= 2) and 3.0 or -1.5
				local rPos = spinePos + sFwd * 3.5 + sRight * (side * 4.8) + sUp * tier
				local rAng = Angle(spineAng.p + 18 + math.sin(now * 10 + idx) * 6, spineAng.y + side * 66, spineAng.r + side * 42)
				cs:SetPos(rPos)
				cs:SetAngles(rAng)
				cs:SetModelScale(1.18 * growFrac, 0)
				cs:DrawModel()
			elseif role == "spitter_sac" then
				local throb = 1.0 + math.sin(now * 7.5 + idx * 1.9) * 0.12
				local sacOff = (idx == 1 and (sFwd * 4.5 + sUp * 3.2 + sRight * 3.8))
					or (idx == 2 and (sFwd * 4.2 + sUp * 2.8 - sRight * 4.2))
					or (sFwd * 3.8 + sUp * 8.0)
				cs:SetPos(spinePos + sacOff)
				cs:SetAngles(Angle(spineAng.p + now * 10 * side, spineAng.y + idx * 45, spineAng.r + 22 * side))
				cs:SetModelScale(((idx == 3) and 1.12 or 1.22) * throb * growFrac, 0)
				cs:DrawModel()
			end
		end
	end

	-- 1B. Whipping bloody stump tendrils erupting from any severed arm/leg!
	if severedMask ~= 0 then
		local stumps = {
			{ lost = leftArmLost, bone = "ValveBiped.Bip01_L_UpperArm", dir = (-right * 0.85 + fwd * 0.2 - up * 0.3):GetNormalized(), s = 11 },
			{ lost = rightArmLost, bone = "ValveBiped.Bip01_R_UpperArm", dir = (right * 0.85 + fwd * 0.2 - up * 0.3):GetNormalized(), s = 23 },
			{ lost = leftLegLost, bone = "ValveBiped.Bip01_L_Thigh", dir = (-right * 0.4 + fwd * 0.2 - up * 0.9):GetNormalized(), s = 37 },
			{ lost = rightLegLost, bone = "ValveBiped.Bip01_R_Thigh", dir = (right * 0.4 + fwd * 0.2 - up * 0.9):GetNormalized(), s = 51 },
		}
		for _, st in ipairs(stumps) do
			if st.lost then
				local sb = ent:LookupBone(st.bone)
				local sPos = safeCenter
				if sb and sb >= 0 then
					local bp = ent:GetBonePosition(sb)
					if bp and bp ~= ent:GetPos() then sPos = bp end
				end
				DrawFleshTentacle(sPos, st.dir, right, up, 16, 3.2, seedBase + st.s, now * 1.4, safeCenter, ent)
				DrawFleshTentacle(sPos, (st.dir + fwd * 0.35):GetNormalized(), right, up, 12, 2.4, seedBase + st.s + 5, now * 1.6, safeCenter, ent)
			end
		end
	end

	-- 2. Draw sinuous, curved, multi-segment wall-safe whipping 3D flesh tentacles selectively by variant & look
	-- (spitter, norris, splitface, spiderhead, bloodcrawler, and severed_limb rely on their distinct models/props without permanent body tentacles)
	local vis = (ent.GetVisualVariant and ent:GetVisualVariant() or 1)
	if vis < 1 then vis = 1 end
	local tLenScale = growFrac
	if variant == "blair" then
		local chest = torsoPos + up * 4 + fwd * 3
		for i = 1, 8 do
			local a = (i / 8) * math.pi * 2 + math.sin(now * 1.4 + i) * 0.25
			local dir = (fwd * math.cos(a) + right * math.sin(a) + up * (0.25 + (i % 3) * 0.18)):GetNormalized()
			DrawFleshTentacle(chest + dir * 6, dir, right, up, (48 + (i % 3) * 10) * tLenScale, 8.8, seedBase + i * 2.3, now, safeCenter, ent)
		end
	elseif variant == "amalgam" then
		-- Look 1 & Look 2 keep boss tentacles; Look 3 relies on bone ridges & spine plates without tentacles
		if vis ~= 3 then
			local chest = torsoPos + up * 4 + fwd * 3
			for i = 1, 7 do
				local a = (i / 7) * math.pi * 2 + math.sin(now * 1.4 + i) * 0.25
				local dir = (fwd * math.cos(a) + right * math.sin(a) + up * (0.25 + (i % 3) * 0.18)):GetNormalized()
				DrawFleshTentacle(chest + dir * 6, dir, right, up, (48 + (i % 3) * 10) * tLenScale, 8.8, seedBase + i * 2.3, now, safeCenter, ent)
			end
		end
	elseif variant == "dog" then
		-- Only Look 2 gets whipping back tentacles; Look 1 & Look 3 stay clean
		if vis == 2 then
			local back = torsoPos + up * 6
			for i = 1, 6 do
				local a = (i / 6) * math.pi * 2
				local dir = (fwd * math.cos(a) * 0.8 + right * math.sin(a) + up * 0.55):GetNormalized()
				DrawFleshTentacle(back + dir * 4, dir, right, up, (34 + (i % 2) * 8) * tLenScale, 5.8, seedBase + i * 1.9, now, safeCenter, ent)
			end
		end
	elseif variant == "immobile" then
		if vis ~= 1 then
			local back = torsoPos + up * 4
			for i = 1, 4 do
				local a = (i / 4) * math.pi * 2 + 0.4
				local dir = (fwd * math.cos(a) + right * math.sin(a) + up * 0.35):GetNormalized()
				DrawFleshTentacle(back + dir * 3, dir, right, up, 28 * tLenScale, 4.6, seedBase + i * 2.1, now, safeCenter, ent)
			end
		end
	elseif variant == "palmer" then
		-- Only Look 2 gets back tentacles; Look 1 & Look 3 rely on Chest-Maw, ribs & Bennings claw
		if vis == 2 then
			local back = torsoPos - fwd * 2 + up * 2
			local dirs = {
				(right * 0.85 + up * 0.45 - fwd * 0.25):GetNormalized(),
				(-right * 0.85 + up * 0.45 - fwd * 0.25):GetNormalized(),
				(-fwd * 0.75 + up * 0.65):GetNormalized(),
			}
			for i, d in ipairs(dirs) do
				DrawFleshTentacle(back + d * 4, d, right, up, 26 * tLenScale, 4.4, seedBase + i * 2.4, now, safeCenter, ent)
			end
		end
	elseif variant == "assimilator" or variant == "player" then
		-- Half of Assimilators (Looks 1 & 3) sprout chest tentacles; Looks 2 & 4 rely on rib bursts & spinal ridges
		if vis == 1 or vis == 3 then
			local chest = torsoPos + fwd * 3
			local dirs = {
				(fwd * 0.7 + right * 0.65 + up * 0.35):GetNormalized(),
				(fwd * 0.7 - right * 0.65 + up * 0.35):GetNormalized(),
				(right * 0.85 + up * 0.55 - fwd * 0.2):GetNormalized(),
				(-right * 0.85 + up * 0.55 - fwd * 0.2):GetNormalized(),
				(fwd * 0.85 + up * 0.5):GetNormalized(),
			}
			for i, d in ipairs(dirs) do
				DrawFleshTentacle(chest + d * 3, d, right, up, (28 + (i % 2) * 8) * tLenScale, 5.0, seedBase + i * 2.1, now, safeCenter, ent)
			end
		end
	end
end

local ActiveTendrilBeams = {}
local ActiveSilentFX = {}
local ActiveReviveFX = {}

local function ResetSilentFXBones(atk, vic)
	if IsValid(atk) then
		local aHead = atk:LookupBone("ValveBiped.Bip01_Head1")
		if aHead and aHead >= 0 then
			atk:ManipulateBoneAngles(aHead, angle_zero)
		end
	end
	if IsValid(vic) then
		local vSpine = vic:LookupBone("ValveBiped.Bip01_Spine2")
		if vSpine and vSpine >= 0 then
			vic:ManipulateBoneAngles(vSpine, angle_zero)
		end
	end
end

net.Receive("TheThing_SilentAssimilateFX", function()
	local atk = net.ReadEntity()
	local vic = net.ReadEntity()
	local style = net.ReadUInt(2)
	local dur = net.ReadFloat()
	if dur <= 0.01 then
		for i = #ActiveSilentFX, 1, -1 do
			local fx = ActiveSilentFX[i]
			if fx.attacker == atk and fx.victim == vic then
				ResetSilentFXBones(fx.attacker, fx.victim)
				table.remove(ActiveSilentFX, i)
			end
		end
		ResetSilentFXBones(atk, vic)
		return
	end
	if IsValid(atk) and IsValid(vic) then
		local now = CurTime()
		dur = math.Clamp(dur, 1.0, 7.0)
		table.insert(ActiveSilentFX, {
			attacker = atk,
			victim = vic,
			style = style,
			startTime = now,
			duration = dur,
			dieTime = now + dur,
			nextPuff = 0,
		})
	end
end)

net.Receive("TheThing_CorpseReviveFX", function()
	local rag = net.ReadEntity()
	local dur = net.ReadFloat()
	local style = net.ReadUInt(2)
	if IsValid(rag) then
		local now = CurTime()
		dur = math.Clamp(dur, 0.8, 5.0)
		table.insert(ActiveReviveFX, {
			rag = rag,
			startTime = now,
			duration = dur,
			dieTime = now + dur,
			style = style or 0,
			nextPuff = 0,
		})
	end
end)

local FLAME_CORE_MAT = Material("trails/plasma")
local FLAME_GLOW_MAT = Material("sprites/light_glow02_add")
local ActiveLiquidStreams = {}
local NextSplashFX = 0
local NextFlameScorch = 0

local function SpawnLiquidSplash(hitPos, hitNormal, isCombine)
	local now = CurTime()
	if now < NextSplashFX then return end
	NextSplashFX = now + 0.03

	local em = ParticleEmitter(hitPos)
	if em then
		for _ = 1, 3 do
			local p = em:Add("particles/flamelet" .. math.random(1, 5), hitPos + hitNormal * 2)
			if p then
				local tangent = VectorRand()
				tangent = tangent - hitNormal * tangent:Dot(hitNormal)
				if tangent:LengthSqr() > 0.001 then tangent:Normalize() end
				local vel = hitNormal * math.Rand(25, 70) + tangent * math.Rand(35, 110)
				p:SetVelocity(vel)
				p:SetDieTime(math.Rand(0.22, 0.48))
				p:SetStartAlpha(235)
				p:SetEndAlpha(0)
				p:SetStartSize(math.Rand(3, 6))
				p:SetEndSize(math.Rand(7, 12))
				p:SetStartLength(math.Rand(6, 12))
				p:SetEndLength(math.Rand(10, 16))
				p:SetRoll(math.Rand(-180, 180))
				p:SetAirResistance(110)
				p:SetGravity(Vector(0, 0, -280))
				if isCombine then
					p:SetColor(125, 220, 255)
				else
					p:SetColor(255, math.random(115, 195), 32)
				end
			end
		end
		em:Finish()
	end

	if now >= NextFlameScorch and math.Rand(0, 1) < 0.18 then
		NextFlameScorch = now + 0.12
		util.Decal("Scorch", hitPos + hitNormal * 3, hitPos - hitNormal * 5)
	end
end

function THE_THING.EmitFlameIgnitionBurst(emitter, origin, dir, isCombine)
	if not emitter then return end
	dir = dir:GetNormalized()
	emitter:SetPos(origin)
	for i = 1, 6 do
		local p = emitter:Add("particles/flamelet" .. math.random(1, 5), origin + dir * math.Rand(2, 12))
		if p then
			local spread = (dir + VectorRand() * 0.22):GetNormalized()
			p:SetVelocity(spread * math.Rand(220, 480))
			p:SetDieTime(math.Rand(0.14, 0.26))
			p:SetStartAlpha(255)
			p:SetEndAlpha(0)
			p:SetStartSize(math.Rand(6, 11))
			p:SetEndSize(math.Rand(16, 26))
			p:SetRoll(math.Rand(-180, 180))
			if isCombine then
				p:SetColor(165, 240, 255)
			else
				p:SetColor(255, 230, 125)
			end
		end
	end
end

function THE_THING.EmitThermalVentFX(emitter, origin, rightVec, upVec)
	if not emitter then return end
	emitter:SetPos(origin)
	for _, side in ipairs({ -1, 1 }) do
		for i = 1, 2 do
			local p = emitter:Add("particle/smokesprites_000" .. math.random(1, 9), origin + rightVec * (side * 4))
			if p then
				local vel = rightVec * (side * math.Rand(95, 165)) + upVec * math.Rand(35, 85) + VectorRand() * 18
				p:SetVelocity(vel)
				p:SetDieTime(math.Rand(0.28, 0.48))
				p:SetStartAlpha(175)
				p:SetEndAlpha(0)
				p:SetStartSize(math.Rand(3, 5))
				p:SetEndSize(math.Rand(14, 22))
				p:SetRoll(math.Rand(-180, 180))
				p:SetColor(165, 230, 255)
			end
		end
	end
end

function THE_THING.EmitLiquidFlameStream(emitter, origin, dir, ownerVel, style, intensity, modeTag)
	if not emitter then return end
	dir = dir:GetNormalized()
	ownerVel = ownerVel or vector_origin
	intensity = intensity or 1.0
	local isCombine = (style == "combine")
	local isWide = (modeTag == "fan" or modeTag == "sweep")
	local isLance = (modeTag == "lance")
	local isDrench = (modeTag == "drench")

	local speedMin = isLance and 1040 or (isWide and 520 or (isDrench and 540 or (isCombine and 820 or 720)))
	local speedMax = isLance and 1260 or (isWide and 690 or (isDrench and 710 or (isCombine and 1020 or 900)))
	local spreadCore = isLance and 0.012 or (isWide and 0.145 or (isDrench and 0.055 or 0.028))
	local gravZ = isLance and -95 or (isDrench and -560 or (isCombine and -280 or -410))
	local dropletCount = (isWide or intensity >= 0.95) and 5 or 4

	-- Layer A: Superheated pressurized core droplets / plasma lance streaks
	for i = 1, dropletCount do
		local p = emitter:Add("particles/flamelet" .. math.random(1, 5), origin + dir * math.Rand(2, 10))
		if p then
			local vDir = (dir + VectorRand() * spreadCore):GetNormalized()
			p:SetVelocity(vDir * math.Rand(speedMin, speedMax) + ownerVel * 0.35)
			p:SetDieTime(isWide and math.Rand(0.28, 0.42) or math.Rand(0.36, 0.56))
			p:SetStartAlpha(255)
			p:SetEndAlpha(0)
			p:SetStartSize(isWide and math.Rand(4.0, 6.2) or math.Rand(2.4, 4.2))
			p:SetEndSize(isWide and math.Rand(15, 24) or math.Rand(6.5, 11.5))
			p:SetStartLength(isLance and math.Rand(28, 42) or math.Rand(18, 28))
			p:SetEndLength(isLance and math.Rand(54, 78) or math.Rand(34, 52))
			p:SetRoll(math.Rand(-180, 180))
			p:SetRollDelta(math.Rand(-4, 4))
			p:SetAirResistance(isWide and 68 or 28)
			p:SetGravity(Vector(0, 0, gravZ))
			if isCombine then
				if isLance or i <= 3 then
					p:SetColor(155, 242, 255)
				else
					p:SetColor(255, 220, 125)
				end
			else
				if i == 1 then
					p:SetColor(255, 246, 195) -- White-hot nozzle core!
				else
					p:SetColor(255, math.random(175, 230), math.random(55, 110))
				end
			end
			p:SetCollide(true)
			p:SetBounce(0.18)
			p:SetCollideCallback(function(part, hitPos, hitNormal)
				SpawnLiquidSplash(hitPos, hitNormal, isCombine)
				part:SetDieTime(0.04)
			end)
		end
	end

	-- Layer B: Roaring outer flame sheath hugging the pressurized jet
	local sheathCount = isWide and 3 or 2
	for i = 1, sheathCount do
		local p = emitter:Add("particles/flamelet" .. math.random(1, 5), origin + dir * math.Rand(6, 18))
		if p then
			local vDir = (dir + VectorRand() * (spreadCore * 1.55 + 0.025)):GetNormalized()
			p:SetVelocity(vDir * math.Rand(speedMin * 0.78, speedMax * 0.82) + ownerVel * 0.3)
			p:SetDieTime(math.Rand(0.28, 0.46))
			p:SetStartAlpha(225)
			p:SetEndAlpha(0)
			p:SetStartSize(isWide and math.Rand(6, 9) or math.Rand(4.0, 6.5))
			p:SetEndSize(isWide and math.Rand(20, 30) or math.Rand(12, 20))
			p:SetRoll(math.Rand(-180, 180))
			p:SetRollDelta(math.Rand(-5, 5))
			p:SetAirResistance(isWide and 88 or 62)
			p:SetGravity(Vector(0, 0, isCombine and -180 or -240))
			if isCombine and i == 1 then
				p:SetColor(95, 210, 255)
			elseif isCombine then
				p:SetColor(255, 165, 55)
			else
				p:SetColor(255, math.random(85, 145), 18)
			end
			p:SetCollide(true)
			p:SetBounce(0.1)
		end
	end

	-- Layer C: Hot flying napalm embers OR crackling electric plasma arc sparks!
	if math.Rand(0, 1) < (isLance and 0.90 or 0.65) then
		local sp = emitter:Add("effects/spark", origin + dir * math.Rand(10, 34))
		if sp then
			local vDir = (dir + VectorRand() * (spreadCore + 0.07)):GetNormalized()
			sp:SetVelocity(vDir * math.Rand(speedMin * 0.85, speedMax * 1.1) + Vector(0, 0, 30))
			sp:SetDieTime(math.Rand(0.22, 0.48))
			sp:SetStartAlpha(255)
			sp:SetEndAlpha(0)
			sp:SetStartSize(2.2)
			sp:SetEndSize(0.4)
			sp:SetStartLength(isCombine and 14 or 8)
			sp:SetEndLength(2)
			sp:SetGravity(Vector(0, 0, isCombine and -80 or -220))
			if isCombine then
				sp:SetColor(165, 242, 255)
			else
				sp:SetColor(255, 205, 85)
			end
		end
	end

	-- Layer D: Oily black diesel/napalm smoke (M2) or ionized vapor (Combine)
	if math.Rand(0, 1) < (isDrench and 0.85 or 0.62) then
		local p = emitter:Add("particle/smokesprites_000" .. math.random(1, 9), origin + dir * math.Rand(32, 88))
		if p then
			p:SetVelocity(dir * math.Rand(240, 390) + VectorRand() * 28 + Vector(0, 0, 42))
			p:SetDieTime(math.Rand(0.46, 0.82))
			p:SetStartAlpha(isCombine and 55 or 105)
			p:SetEndAlpha(0)
			p:SetStartSize(math.Rand(5, 8))
			p:SetEndSize(math.Rand(18, 30))
			p:SetRoll(math.Rand(-180, 180))
			p:SetRollDelta(math.Rand(-2, 2))
			p:SetAirResistance(95)
			p:SetGravity(Vector(0, 0, 120))
			if isCombine then
				p:SetColor(55, 78, 96)
			else
				p:SetColor(22, 20, 18)
			end
		end
	end

	-- Layer D: Glowing molten fuel sparks
	if math.Rand(0, 1) < 0.55 then
		local sparkCount = math.random(1, 2)
		for _ = 1, sparkCount do
			local p = emitter:Add("sprites/light_glow02_add", origin + dir * math.Rand(4, 14))
			if p then
				local vDir = (dir + VectorRand() * 0.06):GetNormalized()
				p:SetVelocity(vDir * math.Rand(660, 880) + ownerVel * 0.3)
				p:SetDieTime(math.Rand(0.28, 0.50))
				p:SetStartAlpha(255)
				p:SetEndAlpha(0)
				p:SetStartSize(math.Rand(1.4, 2.4))
				p:SetEndSize(0)
				p:SetStartLength(math.Rand(8, 16))
				p:SetEndLength(math.Rand(4, 8))
				p:SetAirResistance(24)
				p:SetGravity(Vector(0, 0, -520))
				p:SetCollide(true)
				p:SetBounce(0.35)
				if isCombine then
					p:SetColor(130, 220, 255)
				else
					p:SetColor(255, 195, 75)
				end
			end
		end
	end
end

-- ============================================================
-- ANIMATED FIRE, EMBER & FUSE-BURN HELPERS (Molotov & Dynamite)
-- ============================================================

local AnimFlameMats = {}
for i = 1, 5 do
	local realTex = Material("particles/flamelet" .. i):GetString("$basetexture")
	if not realTex or realTex == "" then realTex = "effects/fire_cloud1" end
	AnimFlameMats[i] = CreateMaterial("TheThing_AnimFlameMat" .. i, "UnlitGeneric", {
		["$basetexture"] = realTex,
		["$additive"] = 1,
		["$vertexalpha"] = 1,
		["$vertexcolor"] = 1,
		["$nocull"] = 1,
	})
end
local SPARK_GLOW_MAT = Material("sprites/light_glow02_add")
local FUSE_SMOKE_MAT = Material("particle/smokesprites_0001")
local StaticFlameSubMatIdx = {}

function THE_THING.HideStaticFlameSubMat(ent)
	if not IsValid(ent) then return false end
	local mdl = ent:GetModel()
	if not mdl or mdl == "" then return false end
	local idx = StaticFlameSubMatIdx[mdl]
	if idx == nil then
		idx = -1
		local mats = ent:GetMaterials() or {}
		for i, matName in ipairs(mats) do
			if string.find(string.lower(matName), "hl2_flame_glow", 1, true) then
				idx = i - 1 -- SetSubMaterial is 0-indexed
				break
			end
		end
		StaticFlameSubMatIdx[mdl] = idx
	end
	if idx >= 0 then
		ent:SetSubMaterial(idx, "engine/occlusionproxy")
		return true
	end
	return false
end

function THE_THING.GetLocalBonePoint(ent, boneIdx, localPt)
	if not IsValid(ent) then return vector_origin end
	local b = boneIdx or 0
	local bpos, bang
	local m = ent:GetBoneMatrix(b)
	if m then
		bpos = m:GetTranslation()
		bang = m:GetAngles()
	else
		bpos, bang = ent:GetBonePosition(b)
	end
	if not bpos or not bang or bpos == vector_origin then
		bpos = ent:GetPos()
		bang = ent:GetAngles()
	end
	-- Local mesh space: +X = forward, +Y = left (-Right), +Z = up
	return bpos + bang:Forward() * localPt.x - bang:Right() * localPt.y + bang:Up() * localPt.z
end

local DYNAMITE_FUSE_CURVE = {
	{ t = 0.00, p = Vector(2.8, 0.2, 8.1) }, -- outer tip
	{ t = 0.35, p = Vector(1.6, 0.3, 8.6) }, -- top arch
	{ t = 0.72, p = Vector(0.4, 0.2, 7.2) }, -- descending cord
	{ t = 1.00, p = Vector(0.0, 0.1, 5.8) }, -- blasting caps
}

function THE_THING.GetDynamiteFusePoint(frac)
	local f = math.Clamp(frac or 0, 0, 1)
	for i = 1, #DYNAMITE_FUSE_CURVE - 1 do
		local a = DYNAMITE_FUSE_CURVE[i]
		local b = DYNAMITE_FUSE_CURVE[i + 1]
		if f >= a.t and f <= b.t then
			local segT = (f - a.t) / math.max(0.0001, b.t - a.t)
			return LerpVector(segT, a.p, b.p)
		end
	end
	return DYNAMITE_FUSE_CURVE[#DYNAMITE_FUSE_CURVE].p
end

function THE_THING.DrawMolotovFire(pos, scale, seed, velSway, emitWorldParticles, stateTbl)
	scale = scale or 1.0
	seed = seed or 0
	local now = CurTime()
	local up = Vector(0, 0, 1)
	local sway = velSway or vector_origin

	local tx = math.sin(now * 14.5 + seed) * 0.45 + math.sin(now * 28.0 + seed * 1.7) * 0.22
	local ty = math.cos(now * 16.2 + seed * 1.3) * 0.45
	local rightAxis = Vector(1, 0, 0)
	local fwdAxis = Vector(0, 1, 0)
	local swayVec = (rightAxis * tx + fwdAxis * ty) * scale

	-- Layer 1: Warm additive halo glow
	render.SetMaterial(SPARK_GLOW_MAT)
	local haloSize = (6.8 + math.sin(now * 23 + seed) * 1.2) * scale
	render.DrawSprite(pos + up * (0.9 * scale), haloSize, haloSize, Color(255, 132, 28, 120))

	-- Layer 2: Inner hot yellow-white flame core
	local f1 = (math.floor(now * 18 + seed) % 5) + 1
	render.SetMaterial(AnimFlameMats[f1])
	local coreSize = (3.1 + math.sin(now * 31 + seed) * 0.45) * scale
	render.DrawSprite(pos + up * (0.8 * scale), coreSize, coreSize, Color(255, 244, 175, 245))

	-- Layer 3: Main dancing orange flame tongue
	local f2 = (math.floor(now * 15 + seed * 1.7) % 5) + 1
	render.SetMaterial(AnimFlameMats[f2])
	local mainSize = (4.7 + math.sin(now * 21 + seed * 2) * 0.75) * scale
	render.DrawSprite(pos + up * (2.3 * scale) + swayVec * 0.8 + sway * 0.6, mainSize, mainSize * 1.18, Color(255, 145, 30, 235))

	-- Layer 4: Upper licking ember tip
	local f3 = (math.floor(now * 19 + seed * 2.3) % 5) + 1
	render.SetMaterial(AnimFlameMats[f3])
	local tipSize = (3.4 + math.cos(now * 26 + seed) * 0.6) * scale
	render.DrawSprite(pos + up * (4.0 * scale) + swayVec * 1.6 + sway * 1.3, tipSize, tipSize * 1.25, Color(255, 78, 16, 195))

	-- Rising glowing embers (phase-staggered sprites locked cleanly in both 1P and world space)
	render.SetMaterial(SPARK_GLOW_MAT)
	for i = 1, 4 do
		local t = (now * 1.85 + i * 0.25 + seed * 0.13) % 1
		local wobbleAng = now * 5.2 + i * 1.7 + seed
		local ep = pos + up * (t * 9.5 * scale)
			+ Vector(math.cos(wobbleAng), math.sin(wobbleAng), 0) * ((0.5 + t * 1.6) * scale)
			+ sway * (t * 1.8)
		local es = Lerp(t, 1.3, 0.2) * scale
		local ea = math.floor(Lerp(t, 255, 0))
		render.DrawSprite(ep, es, es, Color(255, 195, 75, ea))
	end

	-- Wispy dark kerosene smoke curling above the flame
	render.SetMaterial(FUSE_SMOKE_MAT)
	for i = 1, 2 do
		local t = (now * 0.95 + i * 0.5 + seed * 0.21) % 1
		local sp = pos + up * (Lerp(t, 4.2, 11.5) * scale)
			+ Vector(math.sin(now * 3.1 + i * 2.3), math.cos(now * 2.7 + i * 1.9), 0) * (t * 1.8 * scale)
			+ sway * (t * 2.0)
		local ss = Lerp(t, 2.2, 5.5) * scale
		local sa = math.floor(math.sin(t * math.pi) * 85)
		render.DrawSprite(sp, ss, ss, Color(28, 25, 22, sa))
	end

	-- Optional world-space flame/spark/smoke trail for flying & world bottles
	if emitWorldParticles and stateTbl and now >= (stateTbl._NextMolTrail or 0) then
		stateTbl._NextMolTrail = now + 0.028
		local em = ParticleEmitter(pos)
		if em then
			local count = math.random(1, 2)
			for _ = 1, count do
				local p = em:Add("particles/flamelet" .. math.random(1, 5), pos + VectorRand() * (1.2 * scale))
				if p then
					p:SetVelocity(VectorRand() * 20 + up * math.Rand(35, 70))
					p:SetDieTime(math.Rand(0.22, 0.36))
					p:SetStartAlpha(235)
					p:SetEndAlpha(0)
					p:SetStartSize(math.Rand(3.2, 5.2) * scale)
					p:SetEndSize(math.Rand(0.8, 1.8) * scale)
					p:SetRoll(math.Rand(-180, 180))
					p:SetColor(255, math.random(115, 195), 28)
				end
			end
			local sp = em:Add("sprites/light_glow02_add", pos)
			if sp then
				sp:SetVelocity(VectorRand() * 48 + up * math.Rand(45, 95))
				sp:SetDieTime(math.Rand(0.25, 0.45))
				sp:SetStartAlpha(255)
				sp:SetEndAlpha(0)
				sp:SetStartSize(1.8 * scale)
				sp:SetEndSize(0)
				sp:SetGravity(Vector(0, 0, -260))
				sp:SetColor(255, 200, 75)
			end
			if math.random(1, 3) == 1 then
				local sm = em:Add("particle/smokesprites_000" .. math.random(1, 9), pos + up * (3 * scale))
				if sm then
					sm:SetVelocity(VectorRand() * 14 + up * math.Rand(35, 65))
					sm:SetDieTime(math.Rand(0.45, 0.72))
					sm:SetStartAlpha(95)
					sm:SetEndAlpha(0)
					sm:SetStartSize(3.0 * scale)
					sm:SetEndSize(9.5 * scale)
					sm:SetColor(26, 23, 20)
				end
			end
			em:Finish()
		end
	end

	local dlight = DynamicLight(seed)
	if dlight then
		dlight.pos = pos + up * (1.5 * scale)
		dlight.r = 255
		dlight.g = math.random(120, 165)
		dlight.b = 32
		dlight.brightness = 1.8
		dlight.Decay = 800
		dlight.Size = 115 * scale
		dlight.DieTime = now + 0.08
	end
end

function THE_THING.DrawDynamiteFuseFire(pos, scale, seed, emitWorldParticles, stateTbl)
	scale = scale or 1.0
	seed = seed or 0
	local now = CurTime()
	local up = Vector(0, 0, 1)

	local sputter = 0.75 + 0.45 * math.abs(math.sin(now * 44 + seed) * math.cos(now * 29))

	-- Sputtering white-gold core
	render.SetMaterial(SPARK_GLOW_MAT)
	local coreSize = 4.0 * sputter * scale
	render.DrawSprite(pos, coreSize, coreSize, Color(255, 246, 190, 255))

	-- Tight mini flame flicker
	local f = (math.floor(now * 22 + seed) % 5) + 1
	render.SetMaterial(AnimFlameMats[f])
	local flSize = 2.5 * sputter * scale
	render.DrawSprite(pos + up * (0.9 * scale), flSize, flSize * 1.15, Color(255, 160, 34, 240))

	-- Radial sputtering spark fountain (6 phase-staggered arcing spark streaks)
	render.SetMaterial(SPARK_GLOW_MAT)
	for i = 1, 6 do
		local t = (now * 3.4 + i * 0.167 + seed * 0.19) % 1
		local tPrev = math.max(0, t - 0.14)
		local yaw = (i * 1.047) + math.floor(now * 3.4 + i * 0.167) * 1.7 + seed
		local horiz = Vector(math.cos(yaw), math.sin(yaw), 0)
		local speedH = (3.8 + (i % 3) * 1.4) * scale
		local speedV = (4.8 + (i % 2) * 1.8) * scale
		local grav = 9.5 * scale

		local pCur = pos + horiz * (speedH * t) + up * (speedV * t - 0.5 * grav * t * t)
		local pPrev = pos + horiz * (speedH * tPrev) + up * (speedV * tPrev - 0.5 * grav * tPrev * tPrev)
		local alpha = math.floor((1 - t) * 255)
		local col = Color(255, math.floor(Lerp(t, 240, 125)), math.floor(Lerp(t, 120, 25)), alpha)
		render.DrawBeam(pPrev, pCur, 0.75 * scale, 0, 1, col)
		render.DrawSprite(pCur, 1.3 * scale, 1.3 * scale, col)
	end

	-- Thin rising light-gray black-powder smoke
	render.SetMaterial(FUSE_SMOKE_MAT)
	for i = 1, 2 do
		local t = (now * 1.15 + i * 0.5 + seed * 0.31) % 1
		local sp = pos + up * (Lerp(t, 1.8, 7.5) * scale)
			+ Vector(math.sin(now * 4.2 + i * 2.1), math.cos(now * 3.6 + i * 1.4), 0) * (t * 1.2 * scale)
		local ss = Lerp(t, 1.6, 4.2) * scale
		local sa = math.floor(math.sin(t * math.pi) * 110)
		render.DrawSprite(sp, ss, ss, Color(155, 152, 146, sa))
	end

	-- Optional world-space flying spark shower, flame pop & smoke puff
	if emitWorldParticles and stateTbl and now >= (stateTbl._NextFuseTrail or 0) then
		stateTbl._NextFuseTrail = now + 0.032
		local em = ParticleEmitter(pos)
		if em then
			local nSparks = math.random(2, 3)
			for _ = 1, nSparks do
				local sp = em:Add("sprites/light_glow02_add", pos)
				if sp then
					sp:SetVelocity(VectorRand() * 68 + up * math.Rand(55, 110))
					sp:SetDieTime(math.Rand(0.20, 0.38))
					sp:SetStartAlpha(255)
					sp:SetEndAlpha(0)
					sp:SetStartSize(math.Rand(1.4, 2.2) * scale)
					sp:SetEndSize(0)
					sp:SetStartLength(4)
					sp:SetEndLength(1)
					sp:SetGravity(Vector(0, 0, -340))
					sp:SetColor(255, math.random(185, 240), 75)
				end
			end
			local fl = em:Add("particles/flamelet" .. math.random(1, 5), pos)
			if fl then
				fl:SetVelocity(VectorRand() * 14 + up * 28)
				fl:SetDieTime(0.14)
				fl:SetStartAlpha(240)
				fl:SetEndAlpha(0)
				fl:SetStartSize(2.2 * scale)
				fl:SetEndSize(0.5 * scale)
				fl:SetColor(255, 175, 45)
			end
			local sm = em:Add("particle/smokesprites_000" .. math.random(1, 9), pos + up * (1.2 * scale))
			if sm then
				sm:SetVelocity(VectorRand() * 10 + up * math.Rand(32, 56))
				sm:SetDieTime(math.Rand(0.38, 0.62))
				sm:SetStartAlpha(95)
				sm:SetEndAlpha(0)
				sm:SetStartSize(1.8 * scale)
				sm:SetEndSize(6.5 * scale)
				sm:SetColor(158, 154, 148)
			end
			em:Finish()
		end
	end

	local dlight = DynamicLight(seed)
	if dlight then
		dlight.pos = pos
		dlight.r = 255
		dlight.g = math.random(145, 210)
		dlight.b = 45
		dlight.brightness = 2.1
		dlight.Decay = 950
		dlight.Size = 125 * scale
		dlight.DieTime = now + 0.08
	end
end

function THE_THING.DrawLiquidFlameCore(origin, dir, maxRange, gravDrop, style, filter)
	if not THE_THING.TraceLiquidFlameArc then return end
	local arc = THE_THING.TraceLiquidFlameArc(origin, dir, maxRange, gravDrop, filter)
	local pts = arc.points
	local count = #pts
	if count < 2 then return end

	local isCombine = (style == "combine")
	local now = CurTime()
	local coreCol = isCombine and Color(135, 225, 255, 215) or Color(255, 225, 130, 215)
	local sideVec = dir:Cross(Vector(0, 0, 1))
	if sideVec:LengthSqr() < 0.001 then sideVec = Vector(1, 0, 0) end
	sideVec:Normalize()

	render.SetMaterial(FLAME_CORE_MAT)
	render.StartBeam(count)
	for i = 1, count do
		local t = (i - 1) / math.max(1, count - 1)
		local wobble = math.sin(t * 22 - now * 44) * (1.4 * t)
		local pt = pts[i] + sideVec * wobble
		local width = Lerp(t, 3.8, 1.4) * math.Rand(0.92, 1.12)
		render.AddBeam(pt, width, t * 2 - now * 8, coreCol)
	end
	render.EndBeam()

	if arc.hit then
		local glowSz = math.Rand(14, 22)
		render.SetMaterial(FLAME_GLOW_MAT)
		render.DrawSprite(arc.hitPos + arc.hitNormal * 2, glowSz, glowSz, isCombine and Color(115, 215, 255, 210) or Color(255, 175, 55, 210))
	end
end

net.Receive("TheThing_NPCFlameFX", function()
	local origin = net.ReadVector()
	local dir = net.ReadVector()
	local isCombine = net.ReadBool() == true
	local em = ParticleEmitter(origin)
	if em then
		THE_THING.EmitLiquidFlameStream(em, origin, dir, vector_origin, isCombine and "combine" or "napalm", 1.0)
		em:Finish()
	end
	table.insert(ActiveLiquidStreams, {
		origin = origin,
		dir = dir,
		isCombine = isCombine,
		dieTime = CurTime() + 0.24,
	})
	if #ActiveLiquidStreams > 16 then
		table.remove(ActiveLiquidStreams, 1)
	end
end)

hook.Add("PostDrawTranslucentRenderables", "TheThing_DrawLiquidFlameCores", function(bDepth, bSkybox)
	if bSkybox then return end
	local now = CurTime()

	for i = #ActiveLiquidStreams, 1, -1 do
		local st = ActiveLiquidStreams[i]
		if now >= st.dieTime then
			table.remove(ActiveLiquidStreams, i)
		else
			THE_THING.DrawLiquidFlameCore(
				st.origin,
				st.dir,
				st.isCombine and 400 or 340,
				st.isCombine and 24 or 34,
				st.isCombine and "combine" or "napalm",
				nil
			)
		end
	end

	for _, cls in ipairs({ "weapon_thing_flamethrower", "weapon_thing_combine_flamer" }) do
		for _, wep in ipairs(ents.FindByClass(cls)) do
			if IsValid(wep) and wep.GetFiring and wep:GetFiring() then
				local owner = wep:GetOwner()
				if IsValid(owner) and (owner:IsPlayer() or owner:IsNPC()) then
					local dir = owner.GetAimVector and owner:GetAimVector() or owner:GetForward()
					local pos = wep.GetFlameMuzzlePos and wep:GetFlameMuzzlePos(owner) or ((owner.GetShootPos and owner:GetShootPos() or owner:EyePos()) + dir * 28)
					local isComb = (cls == "weapon_thing_combine_flamer")
					local rng = isComb and 440 or 400
					local drop = isComb and 24 or 36
					if wep.GetActiveFlameMode then
						local spec = wep:GetActiveFlameMode()
						if spec then
							rng = spec.range or rng
							drop = spec.gravDrop or drop
						end
					end
					THE_THING.DrawLiquidFlameCore(pos, dir, rng, drop, isComb and "combine" or "napalm", owner)
				end
			end
		end
	end
end)

net.Receive("TheThing_TendrilBeam", function()
	local srcEnt = net.ReadEntity()
	local dstEnt = net.ReadEntity()
	local startPos = net.ReadVector()
	local endPos = net.ReadVector()
	local dur = net.ReadFloat()
	table.insert(ActiveTendrilBeams, {
		srcEnt = srcEnt,
		dstEnt = dstEnt,
		startPos = startPos,
		endPos = endPos,
		dieTime = CurTime() + math.Clamp(dur, 0.2, 2.0),
	})
end)

-- Render writhing procedural appendages smoothly attached to Thing creatures & transformed players
hook.Add("PostDrawOpaqueRenderables", "TheThing_DrawProceduralHorror", function()
	local now = CurTime()
	local localPly = LocalPlayer()

	-- 0. Draw active Tendril Grapple / Palmer Chest-Maw Tongue Lash beams!
	for i = #ActiveTendrilBeams, 1, -1 do
		local bm = ActiveTendrilBeams[i]
		if now > bm.dieTime then
			table.remove(ActiveTendrilBeams, i)
		else
			local p0 = IsValid(bm.srcEnt) and (bm.srcEnt:WorldSpaceCenter() + Vector(0, 0, 12)) or bm.startPos
			local p1 = IsValid(bm.dstEnt) and bm.dstEnt:WorldSpaceCenter() or bm.endPos
			p1 = ClipTentacleStep(p0, p1, bm.srcEnt)
			local diff = p1 - p0
			local len = diff:Length()
			if len > 4 then
				local dir = diff / len
				local right = dir:Cross(Vector(0, 0, 1))
				if right:LengthSqr() < 0.01 then right = Vector(1, 0, 0) else right:Normalize() end
				local up = right:Cross(dir)
				render.SetMaterial(TENTACLE_MAT)
				render.StartBeam(12)
				local prevPt = p0
				for seg = 0, 11 do
					local t = seg / 11
					local wave = math.sin(t * math.pi) * math.sin(now * 24 + t * 9) * 8
					local rawPt = p0 + diff * t + right * wave + up * (math.sin(t * math.pi) * 6)
					local pt = (seg == 0) and p0 or ClipTentacleStep(prevPt, rawPt, bm.srcEnt)
					prevPt = pt
					local w = 5.5 * (1 - t * 0.45)
					render.AddBeam(pt, w, t * 2, Color(88, 12, 16, 255))
				end
				render.EndBeam()
			end
		end
	end

	-- 0A. Draw persistent skinny fleshy ceiling-suspension tendrils for hanging Immobile Grapple-Things!
	for _, imm in ipairs(ents.FindByClass("npc_thing_immobile")) do
		if IsValid(imm) and imm:Health() > 0 and imm.GetIsHanging and imm:GetIsHanging() then
			local bodyCenter = imm:WorldSpaceCenter() + Vector(0, 0, 10)
			local anchors = {
				imm.GetHangAnchor1 and imm:GetHangAnchor1() or vector_origin,
				imm.GetHangAnchor2 and imm:GetHangAnchor2() or vector_origin,
				imm.GetHangAnchor3 and imm:GetHangAnchor3() or vector_origin,
			}
			render.SetMaterial(TENTACLE_MAT)
			for idx, anchor in ipairs(anchors) do
				if anchor and anchor:LengthSqr() > 4 then
					local origin = bodyCenter + Vector(math.cos(idx * 2.1) * 9, math.sin(idx * 2.1) * 9, 4)
					local diff = anchor - origin
					local len = diff:Length()
					if len > 4 then
						local dir = diff / len
						local right = dir:Cross(Vector(0, 0, 1))
						if right:LengthSqr() < 0.01 then right = Vector(1, 0, 0) else right:Normalize() end
						render.StartBeam(10)
						local prevPt = origin
						for seg = 0, 9 do
							local t = seg / 9
							local sway = math.sin(t * math.pi) * math.sin(now * 5.2 + idx * 1.9 + t * 5) * 3.2
							local rawPt = origin + diff * t + right * sway
							local pt = (seg == 0) and origin or ClipTentacleStep(prevPt, rawPt, imm)
							prevPt = pt
							local w = Lerp(t, 3.0, 1.4)
							render.AddBeam(pt, w, t * 2, (seg % 2 == 0) and TENTACLE_COL_DARK or TENTACLE_COL_BRIGHT)
						end
						render.EndBeam()
					end
				end
			end
		end
	end

	-- 0B. Draw Multi-Stage 5.0s Movie-Like Silent Assimilation Animations!
	for i = #ActiveSilentFX, 1, -1 do
		local fx = ActiveSilentFX[i]
		if now > fx.dieTime or not IsValid(fx.attacker) or not IsValid(fx.victim) then
			ResetSilentFXBones(fx.attacker, fx.victim)
			table.remove(ActiveSilentFX, i)
		else
			local elapsed = now - (fx.startTime or now)
			local tProg = math.Clamp(elapsed / math.max(0.5, fx.duration or 5.0), 0, 1)
			-- Stage curve: latch rapidly (0..0.24), hold/pulse violently (0.24..0.76), snap-retract (0.76..1.0)
			local reach = (tProg < 0.24) and (tProg / 0.24) or ((tProg > 0.76) and ((1 - tProg) / 0.24) or 1.0)
			reach = math.Clamp(reach, 0, 1)

			local function getAnchorPos(e, isChest)
				local b = isChest and (e:LookupBone("ValveBiped.Bip01_Spine2") or e:LookupBone("ValveBiped.Bip01_Spine1"))
					or (e:LookupBone("ValveBiped.Bip01_Neck1") or e:LookupBone("ValveBiped.Bip01_Head1"))
				if b and b >= 0 then
					local bp = e:GetBonePosition(b)
					if bp and bp ~= e:GetPos() then return bp end
				end
				return e:WorldSpaceCenter() + Vector(0, 0, isChest and 4 or 16)
			end
			local p0 = getAnchorPos(fx.attacker, fx.style == 1)
			local p1 = getAnchorPos(fx.victim, false)
			local diff = p1 - p0
			local dir = (diff:LengthSqr() > 1) and diff:GetNormalized() or Vector(1, 0, 0)
			local right = dir:Cross(Vector(0, 0, 1))
			if right:LengthSqr() < 0.01 then right = Vector(1, 0, 0) else right:Normalize() end
			local up = right:Cross(dir)

			-- Bone-level jaw/chest shudder on attacker & victim convulsion
			local aHead = fx.attacker:LookupBone("ValveBiped.Bip01_Head1")
			if aHead and aHead >= 0 then
				fx.attacker:ManipulateBoneAngles(aHead, Angle(math.sin(now * 26) * 14 * reach, 0, math.cos(now * 21) * 12 * reach))
			end
			local vSpine = fx.victim:LookupBone("ValveBiped.Bip01_Spine2")
			if vSpine and vSpine >= 0 then
				fx.victim:ManipulateBoneAngles(vSpine, Angle(math.sin(now * 32) * 16 * reach, math.cos(now * 24) * 10 * reach, 0))
			end

			if fx.style == 1 then
				-- Stage 1-3 Throat-Pierce & Wrapping Bio-Tendrils (5 latching clotted-crimson tendrils!)
				render.SetMaterial(TENTACLE_MAT)
				for ti = 1, 5 do
					local angOff = (ti - 3) * 0.42
					local sideOff = right * math.sin(angOff) * 9 + up * math.cos(angOff * 2) * 5
					local targetPt = LerpVector(reach, p0, p1 + sideOff * (0.4 + math.sin(now * 6 + ti) * 0.15))
					render.StartBeam(10)
					local prevPt = p0
					for seg = 0, 9 do
						local s = seg / 9
						local wave = math.sin(s * math.pi) * math.sin(now * 16 + ti * 1.9 + s * 6) * (3.5 + 3.0 * reach)
						local rawPt = LerpVector(s, p0, targetPt) + right * wave + up * (math.cos(now * 13 + ti + s * 5) * 2.2 * math.sin(s * math.pi))
						local pt = (seg == 0) and p0 or ClipTentacleStep(prevPt, rawPt, fx.attacker)
						prevPt = pt
						local col = (seg % 2 == 0) and TENTACLE_COL_DARK or TENTACLE_COL_BRIGHT
						render.AddBeam(pt, Lerp(s, 3.8, 1.3), s * 2, col)
					end
					render.EndBeam()
				end
			else
				-- Forceful Infectious Vomit + pulsing dark crimson cellular strands!
				render.SetMaterial(TENTACLE_MAT)
				for ti = 1, 3 do
					local sideOff = right * ((ti - 2) * 5)
					local targetPt = LerpVector(reach, p0, p1 + sideOff)
					render.StartBeam(8)
					local prevPt = p0
					for seg = 0, 7 do
						local s = seg / 7
						local rawPt = LerpVector(s, p0, targetPt) + up * (math.sin(s * math.pi) * math.sin(now * 18 + ti) * 3.0)
						local pt = (seg == 0) and p0 or ClipTentacleStep(prevPt, rawPt, fx.attacker)
						prevPt = pt
						render.AddBeam(pt, Lerp(s, 2.4, 0.9), s * 2, TENTACLE_COL_BRIGHT)
					end
					render.EndBeam()
				end
				if now >= (fx.nextPuff or 0) and tProg < 0.85 then
					fx.nextPuff = now + 0.055
					local em = ParticleEmitter(p0)
					if em then
						for k = 1, 3 do
							local p = em:Add("particle/smokesprites_000" .. math.random(1, 9), p0 + dir * 4)
							if p then
								p:SetVelocity(dir * math.Rand(105, 175) + VectorRand() * 18)
								p:SetDieTime(0.38)
								p:SetStartAlpha(220)
								p:SetEndAlpha(0)
								p:SetStartSize(4.5)
								p:SetEndSize(11)
								p:SetGravity(Vector(0, 0, -180))
								p:SetColor(115, 16, 18)
							end
						end
						em:Finish()
					end
				end
			end
		end
	end

	-- 0C. Draw Corpse Revival Animations (final ~2.5s before a dormant corpse rises as a Thing!)
	--     style == 1: writhing dark-crimson tendrils
	--     style == 0: grounded bone-crack & blood-spasm convulsion (ZERO tentacles!)
	for i = #ActiveReviveFX, 1, -1 do
		local rfx = ActiveReviveFX[i]
		if now > rfx.dieTime or not IsValid(rfx.rag) then
			if IsValid(rfx.rag) then
				for _, bName in ipairs({ "ValveBiped.Bip01_Spine2", "ValveBiped.Bip01_Head1", "ValveBiped.Bip01_L_UpperArm", "ValveBiped.Bip01_R_UpperArm" }) do
					local b = rfx.rag:LookupBone(bName)
					if b and b >= 0 then rfx.rag:ManipulateBoneAngles(b, angle_zero) end
				end
			end
			table.remove(ActiveReviveFX, i)
		else
			local prog = math.Clamp((now - rfx.startTime) / math.max(0.5, rfx.duration), 0, 1)
			local center = rfx.rag:WorldSpaceCenter()
			local seed = rfx.rag:EntIndex() * 1.91
			if rfx.style == 1 then
				for ti = 1, 6 do
					local a = (ti / 6) * math.pi * 2 + now * 1.4
					local dir = Vector(math.cos(a) * 0.72, math.sin(a) * 0.72, 0.85):GetNormalized()
					local right = dir:Cross(Vector(0, 0, 1))
					if right:LengthSqr() < 0.01 then right = Vector(1, 0, 0) else right:Normalize() end
					local up = right:Cross(dir)
					DrawFleshTentacle(center, dir, right, up, 16 + prog * 34, 3.2 + prog * 2.8, seed + ti * 1.7, now, center, rfx.rag)
				end
			else
				-- Violent bone-cracking tremors on the corpse without tentacles
				local amp = 10 + prog * 28
				local sp = rfx.rag:LookupBone("ValveBiped.Bip01_Spine2")
				if sp and sp >= 0 then
					rfx.rag:ManipulateBoneAngles(sp, Angle(math.sin(now * 38 + seed) * amp, math.cos(now * 31 + seed) * amp * 0.65, math.sin(now * 44 + seed) * amp * 0.5))
				end
				local hd = rfx.rag:LookupBone("ValveBiped.Bip01_Head1")
				if hd and hd >= 0 then
					rfx.rag:ManipulateBoneAngles(hd, Angle(math.cos(now * 46 + seed) * amp * 1.15, math.sin(now * 36 + seed) * amp * 0.9, math.cos(now * 29 + seed) * amp))
				end
				local la = rfx.rag:LookupBone("ValveBiped.Bip01_L_UpperArm")
				if la and la >= 0 then
					rfx.rag:ManipulateBoneAngles(la, Angle(math.sin(now * 34 + seed + 1.2) * amp * 0.8, math.cos(now * 27 + seed) * amp * 0.5, 0))
				end
				local ra = rfx.rag:LookupBone("ValveBiped.Bip01_R_UpperArm")
				if ra and ra >= 0 then
					rfx.rag:ManipulateBoneAngles(ra, Angle(math.cos(now * 33 + seed + 2.1) * amp * 0.8, math.sin(now * 26 + seed) * amp * 0.5, 0))
				end

				-- Pulsing dark-crimson blood mist & gore puffs
				if now >= (rfx.nextPuff or 0) then
					rfx.nextPuff = now + 0.18
					local em = ParticleEmitter(center)
					if em then
						for _ = 1, 3 do
							local matName = (math.random(1, 2) == 1) and "effects/blood_core" or "effects/blood_puff"
							local p = em:Add(matName, center + VectorRand() * 10)
							if p then
								p:SetVelocity(VectorRand() * 26 + Vector(0, 0, math.Rand(14, 38)))
								p:SetDieTime(math.Rand(0.38, 0.72))
								p:SetStartAlpha(210)
								p:SetEndAlpha(0)
								p:SetStartSize(math.Rand(5, 10) * (0.7 + prog * 0.6))
								p:SetEndSize(math.Rand(14, 24) * (0.7 + prog * 0.6))
								p:SetRoll(math.Rand(-180, 180))
								p:SetRollDelta(math.Rand(-2, 2))
								p:SetGravity(Vector(0, 0, -45))
								p:SetColor(98, 12, 16)
							end
						end
						em:Finish()
					end
				end

				-- Subtle pulsing dark-red underglow
				local dlight = DynamicLight(rfx.rag:EntIndex() + 9000)
				if dlight then
					dlight.pos = center + Vector(0, 0, 2)
					dlight.r = 128
					dlight.g = 16
					dlight.b = 18
					dlight.brightness = 1.2 + prog * 1.4
					dlight.Decay = 600
					dlight.Size = 72 + prog * 54
					dlight.DieTime = now + 0.08
				end
			end
		end
	end

	-- Active Thing NextBots (custom Look 1 models for dog/spiderhead/bloodcrawler/immobile stay clean; alternate looks & severed limbs get full overlays!)
	for cls, _ in pairs(THE_THING.Config.ThingClasses) do
		for _, ent in ipairs(ents.FindByClass(cls)) do
			if IsValid(ent) and ent:Health() > 0 then
				local transformed = (not ent.GetIsTransformed) or ent:GetIsTransformed()
				if transformed then
					local variant = ent.GetThingVariant and ent:GetThingVariant() or "assimilator"
					local vis = ent.GetVisualVariant and ent:GetVisualVariant() or 1
					if vis < 1 then vis = 1 end
					local skipCleanSingle = (vis == 1) and (variant == "dog" or variant == "spiderhead" or variant == "bloodcrawler" or variant == "immobile")
					if not skipCleanSingle then
						DrawCreatureHorror(ent, variant, now)
					end
				end
			end
		end
	end

	-- Transformed Players (skip drawing on local player in first-person)
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and ply:Alive() and ply:GetNWBool("TheThing_PlayerTransformed", false) then
			if ply ~= localPly or ply:ShouldDrawLocalPlayer() then
				DrawCreatureHorror(ply, "player", now)
			end
		end
	end

	-- Separate Custom Rebel & Combine Hazmat Suit Helmets/Hoods + SCBA Packs (v2 sleek models + true bone tracking + zero OG face overlap!)
	local function EnsureHazmatModel(field, path)
		local cur = THE_THING[field]
		if IsValid(cur) and cur:GetModel() == path then return cur end
		if IsValid(cur) then cur:Remove() end
		if HasClientModel(path) then
			local m = ClientsideModel(path, RENDERGROUP_OPAQUE)
			if IsValid(m) then
				m:SetNoDraw(true)
				THE_THING[field] = m
				return m
			end
		end
		THE_THING[field] = nil
		return nil
	end
	local hazRebelHood = EnsureHazmatModel("_HazmatRebelHood", "models/the_thing/hazmat_rebel_hood_v2.mdl")
	local hazRebelPack = EnsureHazmatModel("_HazmatRebelPack", "models/the_thing/hazmat_rebel_pack_v2.mdl")
	local hazCombHelm = EnsureHazmatModel("_HazmatCombHelm", "models/the_thing/hazmat_combine_helm_v2.mdl")
	local hazCombPack = EnsureHazmatModel("_HazmatCombPack", "models/the_thing/hazmat_combine_pack_v2.mdl")
	if not IsValid(THE_THING._HazmatTankModel) then
		local tank = ClientsideModel("models/props_c17/canister01a.mdl", RENDERGROUP_OPAQUE)
		if IsValid(tank) then
			tank:SetNoDraw(true)
			tank:SetModelScale(0.42, 0)
			tank:SetColor(Color(224, 192, 68))
			THE_THING._HazmatTankModel = tank
		end
	end

	THE_THING._HazmatShrunkHeads = THE_THING._HazmatShrunkHeads or {}
	local activeShrunk = {}

	for _, ent in ipairs(ents.GetAll()) do
		if IsValid(ent) and ent:GetNWBool("TheThing_HasHazmat", false) then
			local drawIt = (ent:IsNPC() and ent:Health() > 0) or (ent:IsPlayer() and ent:Alive() and (ent ~= localPly or ent:ShouldDrawLocalPlayer()))
			if drawIt then
				local isComb = ent:GetNWBool("TheThing_HazmatCombine", false)
				local packMdl = isComb and hazCombPack or hazRebelPack
				local headMdl = isComb and hazCombHelm or hazRebelHood
				local fallbackAng = Angle(0, ent:GetAngles().y, 0)

				local sb = ent:LookupBone("ValveBiped.Bip01_Spine2")
				if sb and sb >= 0 then
					local spos, sang = ent:GetBonePosition(sb)
					if spos and spos ~= ent:GetPos() then
						local packAng = fallbackAng
						if sang then
							-- ValveBiped Spine2 basis: Forward = spine-up, Right = char-back, Up = char-left
							local sMat = Matrix()
							sMat:SetForward(-sang:Right())
							sMat:SetRight(-sang:Up())
							sMat:SetUp(sang:Forward())
							packAng = sMat:GetAngles()
						end
						if IsValid(packMdl) then
							packMdl:SetRenderOrigin(spos + packAng:Up() * 0.4)
							packMdl:SetRenderAngles(packAng)
							packMdl:SetupBones()
							packMdl:DrawModel()
						elseif IsValid(THE_THING._HazmatTankModel) then
							THE_THING._HazmatTankModel:SetRenderOrigin(spos - packAng:Forward() * 7.5 + packAng:Up() * 1.5)
							THE_THING._HazmatTankModel:SetRenderAngles(packAng)
							THE_THING._HazmatTankModel:SetupBones()
							THE_THING._HazmatTankModel:DrawModel()
						end
					end
				end

				local hb = ent:LookupBone("ValveBiped.Bip01_Head1")
				if hb and hb >= 0 then
					-- Shrink original head completely inside the opaque hood/helmet so zero face/nose/hair/helmet geometry can clip through!
					local curScale = ent:GetManipulateBoneScale(hb)
					if not curScale or curScale.x > 0.02 or curScale.y > 0.02 or curScale.z > 0.02 then
						ent:ManipulateBoneScale(hb, Vector(0.01, 0.01, 0.01))
					end
					THE_THING._HazmatShrunkHeads[ent] = hb
					activeShrunk[ent] = true

					if IsValid(headMdl) then
						local hpos, hang = ent:GetBonePosition(hb)
						if hpos and hpos ~= ent:GetPos() then
							local headAng = fallbackAng
							if hang then
								-- ValveBiped Head1 basis: Forward = head-up, Right = face-forward, Up = char-right
								local hMat = Matrix()
								hMat:SetForward(hang:Right())
								hMat:SetRight(hang:Up())
								hMat:SetUp(hang:Forward())
								headAng = hMat:GetAngles()
								headAng:RotateAroundAxis(headAng:Right(), 11) -- level out ValveBiped Head1 ~11 deg natural tilt
							end
							headMdl:SetRenderOrigin(hpos + headAng:Up() * 0.35)
							headMdl:SetRenderAngles(headAng)
							headMdl:SetupBones()
							headMdl:DrawModel()
						end
					end
				end
			end
		end
	end

	-- Restore head bone scale cleanly for any entity that removed its Hazmat suit, died, or switched to first-person
	for ent, hb in pairs(THE_THING._HazmatShrunkHeads) do
		if not activeShrunk[ent] then
			if IsValid(ent) and hb and hb >= 0 then
				ent:ManipulateBoneScale(hb, Vector(1, 1, 1))
			end
			THE_THING._HazmatShrunkHeads[ent] = nil
		end
	end

	-- Combine Flameteam custom Overwatch Pyro gear: Twin Napalm Tanks + Fuel Hose + Shoulder Pauldrons + Glowing Amber Thermal Respirator!
	if not IsValid(THE_THING._FlamePackModel) and HasClientModel("models/the_thing/flameteam_pack.mdl") then
		local pk = ClientsideModel("models/the_thing/flameteam_pack.mdl", RENDERGROUP_OPAQUE)
		if IsValid(pk) then pk:SetNoDraw(true); THE_THING._FlamePackModel = pk end
	end
	if not IsValid(THE_THING._FlameVisorModel) and HasClientModel("models/the_thing/flameteam_visor.mdl") then
		local vs = ClientsideModel("models/the_thing/flameteam_visor.mdl", RENDERGROUP_OPAQUE)
		if IsValid(vs) then vs:SetNoDraw(true); THE_THING._FlameVisorModel = vs end
	end
	local fPack = THE_THING._FlamePackModel
	local fVisor = THE_THING._FlameVisorModel
	if IsValid(fPack) or IsValid(fVisor) then
		for _, ent in ipairs(ents.FindByClass("npc_combine_s")) do
			if IsValid(ent) and ent:Health() > 0 and ent:GetNWBool("TheThing_CombineFlameteam", false) then
				local ang = Angle(0, ent:GetAngles().y, 0)
				if IsValid(fPack) then
					local sb = ent:LookupBone("ValveBiped.Bip01_Spine2")
					if sb and sb >= 0 then
						local spos = ent:GetBonePosition(sb)
						if spos and spos ~= ent:GetPos() then
							fPack:SetPos(spos + Vector(0, 0, 1))
							fPack:SetAngles(ang)
							fPack:DrawModel()
						end
					end
				end
				if IsValid(fVisor) then
					local hb = ent:LookupBone("ValveBiped.Bip01_Head1")
					if hb and hb >= 0 then
						local hpos, hang = ent:GetBonePosition(hb)
						if hpos and hpos ~= ent:GetPos() then
							fVisor:SetPos(hpos + ent:GetForward() * 1.5 + Vector(0, 0, 1.5))
							fVisor:SetAngles(ang)
							fVisor:DrawModel()
						end
					end
				end
			end
		end
	end
end)

-- Net receivers
net.Receive("TheThing_SyncAdminESP", function()
	AdminESPTargets = {}
	local count = net.ReadUInt(6)
	for i = 1, count do
		local ent = net.ReadEntity()
		local name = net.ReadString()
		local biomass = net.ReadUInt(8)
		local isPlayer = net.ReadBool()
		local isDelayed = net.ReadBool()
		local delaySecs = net.ReadUInt(8)
		if IsValid(ent) then
			table.insert(AdminESPTargets, {
				ent = ent,
				name = name,
				biomass = biomass,
				isPlayer = isPlayer,
				isDelayed = isDelayed,
				delaySecs = delaySecs,
			})
		end
	end
end)

net.Receive("TheThing_SyncTrustESP", function()
	AdminESPTrust = {}
	local count = net.ReadUInt(6)
	for i = 1, count do
		local ent = net.ReadEntity()
		local score = net.ReadUInt(7)
		local exposed = net.ReadBool()
		if IsValid(ent) then
			table.insert(AdminESPTrust, { ent = ent, score = score, exposed = exposed })
		end
	end
end)

net.Receive("TheThing_RadioNotice", function()
	local hideChat = THE_THING.CVars and THE_THING.CVars.HideChatEvents and THE_THING.CVars.HideChatEvents:GetBool()
	RadioBanner.text = net.ReadString()
	RadioBanner.color = net.ReadColor()
	RadioBanner.endTime = CurTime() + 6.5
	if not hideChat then
		chat.AddText(RadioBanner.color, RadioBanner.text)
	end
end)

net.Receive("TheThing_OutpostLighting", function()
	local _isDay = net.ReadBool()
	timer.Simple(0.05, function()
		if render and render.RedownloadAllLightmaps then
			render.RedownloadAllLightmaps(true)
		end
	end)
end)

net.Receive("TheThing_PlayerStatus", function()
	PlayerHUDState.infected = net.ReadBool()
	PlayerHUDState.transformed = net.ReadBool()
	PlayerHUDState.biomass = net.ReadUInt(8)
	local notice = net.ReadString()
	if notice and notice ~= "" then
		local hideChat = THE_THING.CVars and THE_THING.CVars.HideChatEvents and THE_THING.CVars.HideChatEvents:GetBool()
		RadioBanner.text = notice
		RadioBanner.color = PlayerHUDState.infected and Color(255, 85, 75) or Color(110, 235, 145)
		RadioBanner.endTime = CurTime() + 7.0
		if not hideChat then
			chat.AddText(RadioBanner.color, "[THE THING] ", Color(235, 235, 235), notice)
		end
	end
end)

net.Receive("TheThing_SpiderQTE", function()
	SpiderQTEState.active = net.ReadBool()
	SpiderQTEState.timeLeft = net.ReadFloat()
	SpiderQTEState.progress = net.ReadUInt(7)
	SpiderQTEState.key = net.ReadString()
	SpiderQTEState.updatedAt = CurTime()
end)

-- Struggle camera shake while a Norris Spider-Head is latched onto the player's head
hook.Add("CalcView", "TheThing_SpiderQTECameraShake", function(ply, pos, angles, fov)
	if SpiderQTEState.active and (CurTime() - (SpiderQTEState.updatedAt or 0)) < 0.6 and IsValid(ply) and ply:Alive() then
		local now = CurTime()
		local ang = Angle(angles.p + math.sin(now * 18) * 3.8, angles.y + math.cos(now * 14) * 4.5, math.sin(now * 12) * 8.5)
		return { origin = pos, angles = ang, fov = fov }
	end
end)

net.Receive("TheThing_BloodTestFX", function()
	local pos = net.ReadVector()
	local isInfected = net.ReadBool()

	local emitter = ParticleEmitter(pos)
	if not emitter then return end

	if not isInfected then
		-- Clean steam wisps
		for i = 1, 10 do
			local p = emitter:Add("particle/smokesprites_000" .. math.random(1, 9), pos + Vector(0, 0, 2))
			if p then
				p:SetVelocity(Vector(math.Rand(-18, 18), math.Rand(-18, 18), math.Rand(35, 75)))
				p:SetDieTime(math.Rand(0.6, 1.1))
				p:SetStartAlpha(130)
				p:SetEndAlpha(0)
				p:SetStartSize(5)
				p:SetEndSize(18)
				p:SetColor(225, 230, 235)
			end
		end
	else
		-- Violent leaping Thing blood burst!
		for i = 1, 22 do
			local p = emitter:Add("particle/smokesprites_000" .. math.random(1, 9), pos + Vector(0, 0, 3))
			if p then
				p:SetVelocity(Vector(math.Rand(-130, 130), math.Rand(-130, 130), math.Rand(110, 240)))
				p:SetDieTime(math.Rand(0.45, 0.9))
				p:SetStartAlpha(240)
				p:SetEndAlpha(0)
				p:SetStartSize(math.Rand(6, 12))
				p:SetEndSize(math.Rand(14, 24))
				p:SetGravity(Vector(0, 0, -480))
				p:SetColor(165, 12, 16)
			end
		end
	end

	emitter:Finish()
end)

-- HUD rendering: Outpost 31 radio alerts, Transformed crimson vignette, and Admin Infection ESP
hook.Add("HUDPaint", "TheThing_HUDAndAdminESP", function()
	if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	local w, h = ScrW(), ScrH()

	-- Pulsing dark crimson vignette & alert bar while a disguised Thing is silently assimilating the local player!
	if ply:Alive() then
		local gripEnd = ply:GetNWFloat("TheThing_SilentAssimilateEnd", 0)
		local gripAtk = ply:GetNWEntity("TheThing_SilentAssimilator")
		if gripEnd > CurTime() and IsValid(gripAtk) then
			local rem = math.Clamp(gripEnd - CurTime(), 0, 5.0)
			local frac = math.Clamp(rem / 5.0, 0, 1)
			local pulse = 0.55 + 0.45 * math.abs(math.sin(CurTime() * 8))
			local edgeAlpha = math.floor(145 * pulse)
			surface.SetDrawColor(105, 8, 10, edgeAlpha)
			local thick = 18
			surface.DrawRect(0, 0, w, thick)
			surface.DrawRect(0, h - thick, w, thick)
			surface.DrawRect(0, thick, thick, h - thick * 2)
			surface.DrawRect(w - thick, thick, thick, h - thick * 2)

			local bw, bh = 360, 48
			local bx, by = math.floor((w - bw) * 0.5), math.floor(h * 0.22)
			draw.RoundedBox(6, bx, by, bw, bh, Color(18, 6, 8, 225))
			surface.SetDrawColor(175, 22, 26, 235)
			surface.DrawOutlinedRect(bx, by, bw, bh, 2)
			draw.SimpleText("ASSIMILATION IN PROGRESS — FIGHT BACK!", "DermaDefaultBold", bx + bw * 0.5, by + 13, Color(255, 95, 85), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			surface.SetDrawColor(45, 16, 18, 230)
			surface.DrawRect(bx + 16, by + 29, bw - 32, 10)
			surface.SetDrawColor(185, 28, 32, 245)
			surface.DrawRect(bx + 16, by + 29, (bw - 32) * frac, 10)
		end
	end

	-- 1. Transformed Thing pulsing biological border vignette & infected status badge
	if ply:Alive() and ply:GetNWBool("TheThing_PlayerTransformed", false) then
		local pulse = 45 + math.abs(math.sin(CurTime() * 3.5)) * 35
		surface.SetDrawColor(145, 12, 16, pulse)
		surface.DrawRect(0, 0, w, 14)
		surface.DrawRect(0, h - 14, w, 14)
		surface.DrawRect(0, 14, 14, h - 28)
		surface.DrawRect(w - 14, 14, 14, h - 28)
	end

	if ply:Alive() and PlayerHUDState.infected then
		local badgeText = PlayerHUDState.transformed
			and string.format("THING HOST: TRANSFORMED | BIOMASS: %d", PlayerHUDState.biomass or 0)
			or string.format("THING HOST: ASSIMILATED (Things treat you as ally) | BIOMASS: %d", PlayerHUDState.biomass or 0)
		local badgeCol = PlayerHUDState.transformed and Color(255, 80, 75) or Color(245, 190, 85)
		draw.SimpleTextOutlined(badgeText, "DermaDefaultBold", 24, h - 118, badgeCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 220))
	end

	-- 1B. HL2 Hazmat Suit Visor Frame & Live Bio-Seal Integrity Badge
	if ply:Alive() and ply:GetNWBool("TheThing_HasHazmat", false) then
		local seal = ply:GetNWInt("TheThing_HazmatSeal", 100)
		local sealCol = (seal > 40) and Color(245, 210, 72) or Color(255, 115, 72)
		surface.SetDrawColor(sealCol.r, sealCol.g, sealCol.b, 42)
		surface.DrawRect(0, 0, w, 6)
		surface.DrawRect(0, h - 6, w, 6)
		local sealState = (seal > 40) and "INTACT — CONTAMINATION BLOCKED" or "BREACHED (-75% RISK)"
		draw.SimpleTextOutlined(
			string.format("HL2 HAZMAT BIO-SEAL: %d%% (%s)", seal, sealState),
			"DermaDefaultBold", 24, h - 138, sealCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 220)
		)
	end

	-- 1C. Infected Player Barricade Breach Progress Bar
	local breachBar = ply:GetNWEntity("TheThing_BreachingBarricade")
	if ply:Alive() and IsValid(breachBar) and breachBar.GetBreachProgress then
		local prog = breachBar:GetBreachProgress()
		local bw, bh = 320, 24
		local bx, by = w * 0.5 - bw * 0.5, h * 0.62
		draw.RoundedBox(4, bx, by, bw, bh, Color(16, 16, 20, 225))
		draw.RoundedBox(3, bx + 3, by + 3, math.floor((bw - 6) * prog), bh - 6, Color(225, 78, 52, 240))
		draw.SimpleTextOutlined(
			string.format("BREACHING %s BARRICADE: %.0f%%  (Move / Jump / Attack to Cancel)", string.upper(breachBar:GetBarricadeType()), prog * 100),
			"DermaDefaultBold", w * 0.5, by - 12, Color(255, 195, 120), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230)
		)
	end

	-- 1D. Infection Fluid -15% Speed Slow Indicator
	local slowEnd = ply:GetNWFloat("TheThing_FluidSlowEnd", 0)
	if ply:Alive() and slowEnd > CurTime() then
		draw.SimpleTextOutlined(
			string.format("INFECTION FLUID COATING: -15%% SPEED (%.1fs)", slowEnd - CurTime()),
			"DermaDefaultBold", 24, h - 158, Color(235, 95, 105), TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM, 1, Color(0, 0, 0, 220)
		)
	end

	-- 1E. Interactive Norris Spider-Head 10-Second Head-Latch QTE Overlay!
	if ply:Alive() and SpiderQTEState.active and (CurTime() - (SpiderQTEState.updatedAt or 0)) < 0.6 then
		local pulse = 85 + math.abs(math.sin(CurTime() * 10)) * 85
		surface.SetDrawColor(175, 12, 18, pulse)
		surface.DrawRect(0, 0, w, 24)
		surface.DrawRect(0, h - 24, w, 24)
		surface.DrawRect(0, 24, 24, h - 48)
		surface.DrawRect(w - 24, 24, 24, h - 48)

		local bw, bh = 380, 104
		local bx, by = w * 0.5 - bw * 0.5, h * 0.56
		draw.RoundedBox(6, bx, by, bw, bh, Color(18, 12, 14, 235))
		surface.SetDrawColor(245, 65, 65, 240)
		surface.DrawOutlinedRect(bx, by, bw, bh, 2)

		draw.SimpleTextOutlined(
			string.format("SPIDER-HEAD LATCHED!  ASSIMILATION IN %.1fs", SpiderQTEState.timeLeft),
			"DermaDefaultBold", w * 0.5, by + 18, Color(255, 85, 75), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 240)
		)

		local flash = (math.floor(CurTime() * 8) % 2 == 0) and Color(255, 235, 110) or Color(255, 145, 65)
		draw.SimpleTextOutlined(
			string.format("MASH  [ %s ]  TO RIP IT OFF!", SpiderQTEState.key or "SPACE"),
			"Trebuchet24", w * 0.5, by + 48, flash, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, Color(0, 0, 0, 240)
		)

		-- Struggle progress bar
		local px, py, pw, ph = bx + 20, by + 76, bw - 40, 16
		surface.SetDrawColor(32, 32, 36, 235)
		surface.DrawRect(px, py, pw, ph)
		surface.SetDrawColor(85, 235, 125, 245)
		surface.DrawRect(px + 2, py + 2, math.floor((pw - 4) * (SpiderQTEState.progress / 100)), ph - 4)
		draw.SimpleTextOutlined(string.format("%d%% FREE", SpiderQTEState.progress), "DermaDefaultBold", w * 0.5, py + 8, Color(255, 255, 255), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
	end

	-- 2. Outpost 31 CRT Radio Alert Banner
	if RadioBanner.endTime > CurTime() and RadioBanner.text ~= "" then
		local rem = RadioBanner.endTime - CurTime()
		local alpha = math.Clamp(rem * 255, 0, 255)
		surface.SetFont("DermaDefaultBold")
		local tw, th = surface.GetTextSize(RadioBanner.text)
		local bw = math.max(320, tw + 36)
		local bx = w * 0.5 - bw * 0.5
		local by = 38

		draw.RoundedBox(4, bx, by, bw, 34, Color(12, 16, 20, alpha * 0.85))
		surface.SetDrawColor(RadioBanner.color.r, RadioBanner.color.g, RadioBanner.color.b, alpha * 0.85)
		surface.DrawOutlinedRect(bx, by, bw, 34, 1)
		draw.SimpleText(RadioBanner.text, "DermaDefaultBold", w * 0.5, by + 17, Color(RadioBanner.color.r, RadioBanner.color.g, RadioBanner.color.b, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	-- 2B. Crisp screen-space labels for nearby Petri Dishes (never skews at steep downward angles)
	local eyePos = ply:EyePos()
	for _, dish in ipairs(ents.FindByClass("ent_thing_petridish")) do
		if IsValid(dish) then
			local dist = eyePos:Distance(dish:GetPos())
			if dist <= 260 then
				local scr = (dish:GetPos() + Vector(0, 0, 10)):ToScreen()
				if scr.visible then
					local alpha = math.Clamp((1 - (dist - 150) / 110) * 255, 0, 255)
					local st = dish:GetTestState()
					local statusStr = "UNTESTED"
					local statusCol = Color(240, 195, 95, alpha)
					if st == 1 then
						statusStr = "CLEAN (HUMAN)"
						statusCol = Color(95, 235, 130, alpha)
					elseif st == 2 then
						statusStr = "INFECTED — THE THING!"
						statusCol = Color(255, 70, 65, alpha)
					end

					local title = "SAMPLE: " .. (dish:GetSubjectName() or "Unknown")
					surface.SetFont("DermaDefaultBold")
					local tw = math.max(select(1, surface.GetTextSize(title)), select(1, surface.GetTextSize(statusStr)))
					local bw = math.max(150, tw + 24)
					local bx = scr.x - bw * 0.5
					local by = scr.y - 36

					draw.RoundedBox(5, bx, by, bw, 40, Color(14, 18, 22, alpha * 0.84))
					draw.SimpleText(title, "DermaDefaultBold", scr.x, by + 12, Color(235, 240, 245, alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText(statusStr, "DermaDefaultBold", scr.x, by + 28, statusCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				end
			end
		end
	end

	-- 2C. Interactive Outpost 31 control labels when standing close on gm_outpost31 (hidden if special features disabled)
	local specialOn = (not THE_THING.CVars or not THE_THING.CVars.OutpostSpecialFeatures or THE_THING.CVars.OutpostSpecialFeatures:GetBool())
	if specialOn and string.lower(game.GetMap() or "") == "gm_outpost31" then
		local switches = {
			{ pos = Vector(-848, 2096, 74), text = "[+E] MAIN POWER BREAKER", col = Color(255, 175, 65) },
			{ pos = Vector(206, -504, 72), text = "[+E] SEAL / UNLOCK INFIRMARY", col = Color(135, 225, 255) },
			{ pos = Vector(386, 676, 70), text = "[+E] BOLT / UNBOLT KENNEL GATE", col = Color(245, 195, 75) },
			{ pos = Vector(-464, 824, 60), text = "[+E] RADIO DISTRESS ALARM", col = Color(255, 95, 85) },
		}
		for _, sw in ipairs(switches) do
			if eyePos:DistToSqr(sw.pos) < (200 * 200) then
				local scr = sw.pos:ToScreen()
				if scr.visible then
					draw.SimpleTextOutlined(sw.text, "DermaDefaultBold", scr.x, scr.y, sw.col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 225))
				end
			end
		end

		-- Outpost 31 Main Generator health & repair HUD bar
		for _, gen in ipairs(ents.FindByClass("ent_thing_generator")) do
			if IsValid(gen) and eyePos:DistToSqr(gen:WorldSpaceCenter()) < (260 * 260) then
				local scr = (gen:WorldSpaceCenter() + Vector(0, 0, 48)):ToScreen()
				if scr.visible then
					local hp = gen:GetGenHealth()
					local maxHP = math.max(1, gen:GetGenMaxHealth())
					local frac = math.Clamp(hp / maxHP, 0, 1)
					local pct = math.floor(frac * 100)
					local destroyed = gen:GetIsDestroyed()
					local label = (gen.GetGenLabel and gen:GetGenLabel() ~= "") and gen:GetGenLabel() or "MAIN GENERATOR"
					local txt, col
					if destroyed then
						local pulse = (math.sin(CurTime() * 8) > 0)
						txt = label .. " DESTROYED — REPAIR WITH BARRICADE HAMMER"
						col = pulse and Color(255, 70, 60) or Color(255, 145, 95)
					elseif pct < 100 then
						txt = string.format("%s: %d%% — REPAIR WITH BARRICADE HAMMER", label, pct)
						col = Color(255, 205, 85)
					else
						txt = label .. ": 100% ONLINE"
						col = Color(120, 240, 150)
					end
					draw.SimpleTextOutlined(txt, "DermaDefaultBold", scr.x, scr.y - 12, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
					local bw, bh = 160, 8
					draw.RoundedBox(2, scr.x - bw * 0.5, scr.y, bw, bh, Color(15, 18, 22, 220))
					if frac > 0 then
						draw.RoundedBox(2, scr.x - bw * 0.5 + 1, scr.y + 1, math.max(2, (bw - 2) * frac), bh - 2, destroyed and Color(220, 45, 40) or (pct < 60 and Color(245, 175, 55) or Color(95, 230, 130)))
					end
				end
			end
		end

		-- Security Camera status & repair HUD bar
		for _, cam in ipairs(ents.FindByClass("ent_thing_camera")) do
			if IsValid(cam) and eyePos:DistToSqr(cam:WorldSpaceCenter()) < (200 * 200) then
				local scr = (cam:WorldSpaceCenter() + Vector(0, 0, 18)):ToScreen()
				if scr.visible then
					local hp = cam:GetCamHealth()
					local maxHP = math.max(1, cam:GetCamMaxHealth())
					local frac = math.Clamp(hp / maxHP, 0, 1)
					local pct = math.floor(frac * 100)
					local destroyed = cam:GetIsDestroyed()
					local powered = cam:GetIsPowered()
					local label = (cam.GetCamLabel and cam:GetCamLabel() ~= "") and cam:GetCamLabel() or "SECURITY CAMERA"
					local txt, col
					if destroyed then
						txt = label .. " DESTROYED — REPAIR WITH HAMMER"
						col = (math.sin(CurTime() * 8) > 0) and Color(255, 70, 60) or Color(255, 145, 95)
					elseif not powered then
						txt = label .. " OFFLINE — NO POWER"
						col = Color(255, 165, 75)
					elseif pct < 100 then
						txt = string.format("%s: %d%% — REPAIR WITH HAMMER", label, pct)
						col = Color(255, 205, 85)
					else
						txt = label .. ": 100% ONLINE"
						col = Color(115, 235, 250)
					end
					draw.SimpleTextOutlined(txt, "DermaDefaultBold", scr.x, scr.y - 10, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 230))
					local bw, bh = 128, 6
					draw.RoundedBox(2, scr.x - bw * 0.5, scr.y, bw, bh, Color(15, 18, 22, 220))
					if frac > 0 then
						draw.RoundedBox(2, scr.x - bw * 0.5 + 1, scr.y + 1, math.max(2, (bw - 2) * frac), bh - 2, destroyed and Color(220, 45, 40) or (not powered and Color(220, 145, 60) or Color(85, 220, 240)))
					end
				end
			end
		end
	end

	-- 3. Admin / Debug Infection ESP Overlay
	local espCVar = THE_THING.ClientCVars and THE_THING.ClientCVars.AdminESP
	if espCVar and espCVar:GetBool() and (game.SinglePlayer() or ply:IsAdmin() or ply:IsSuperAdmin()) then
		draw.SimpleTextOutlined("OUTPOST 31 ADMIN ESP: ACTIVE", "DermaDefaultBold", 24, 128, Color(255, 185, 75), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 1, Color(0, 0, 0, 220))

		-- Hidden Imitation NPCs, Infected Players & Incubating Delayed Infections
		for _, item in ipairs(AdminESPTargets) do
			if IsValid(item.ent) then
				if item.ent == ply and item.isDelayed then
					draw.SimpleTextOutlined(
						string.format("[ESP] YOU HAVE A DELAYED INFECTION (%ds left — reads CLEAN on blood tests)", item.delaySecs or 0),
						"DermaDefaultBold",
						24, 148,
						Color(255, 130, 235),
						TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP,
						1, Color(0, 0, 0, 230)
					)
				elseif item.ent ~= ply then
					local top = (item.ent:GetPos() + Vector(0, 0, 78)):ToScreen()
					if top.visible then
						if item.isDelayed then
							draw.SimpleTextOutlined(
								string.format("[DELAYED INFECTION: %ds] %s", item.delaySecs or 0, item.name),
								"DermaDefaultBold",
								top.x, top.y,
								Color(255, 130, 235),
								TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
								1, Color(0, 0, 0, 230)
							)
						else
							local tag = item.isPlayer and "[INFECTED PLAYER]" or "[HIDDEN IMITATION]"
							draw.SimpleTextOutlined(
								string.format("%s %s (Biomass: %d)", tag, item.name, item.biomass),
								"DermaDefaultBold",
								top.x, top.y,
								Color(255, 190, 65),
								TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
								1, Color(0, 0, 0, 230)
							)
						end
					end
				end
			end
		end

		-- Trust System Debug Labels
		for _, te in ipairs(AdminESPTrust) do
			if IsValid(te.ent) and te.ent:Health() > 0 then
				local top = (te.ent:GetPos() + Vector(0, 0, 66)):ToScreen()
				if top.visible then
					local tier = (te.score >= 75 and "TRUSTED") or (te.score >= 40 and "NEUTRAL") or (te.score >= 15 and "DISTRUSTED") or "HOSTILE"
					local col = (te.score >= 75 and Color(110, 240, 140)) or (te.score >= 40 and Color(225, 225, 225)) or (te.score >= 15 and Color(255, 195, 75)) or Color(255, 65, 60)
					local suffix = te.exposed and " [EXPOSED!]" or ""
					draw.SimpleTextOutlined(
						string.format("TRUST: %d (%s)%s", te.score, tier, suffix),
						"DermaDefault",
						top.x, top.y,
						col,
						TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
						1, Color(0, 0, 0, 225)
					)
				end
			end
		end

		-- Active Thing Monsters
		for cls, _ in pairs(THE_THING.Config.ThingClasses) do
			for _, ent in ipairs(ents.FindByClass(cls)) do
				if IsValid(ent) and ent:Health() > 0 then
					local top = (ent:GetPos() + Vector(0, 0, 82)):ToScreen()
					if top.visible then
						local bio = ent.GetBiomass and ent:GetBiomass() or 0
						draw.SimpleTextOutlined(
							string.format("[ACTIVE THING] %s | HP: %d | Bio: %d", ent.PrintName or cls, ent:Health(), bio),
							"DermaDefaultBold",
							top.x, top.y,
							Color(255, 75, 70),
							TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER,
							1, Color(0, 0, 0, 230)
						)
					end
				end
			end
		end
	end
end)

-- =============================================================================
-- v2.0 OVERHAUL: Procedural Animations, Merge/Split FX, True Form Halo & Boss Bar,
-- Player Death Prompts & Hands-Severed Bleedout Vignette
-- =============================================================================

local TrueFormHUD = { active = false, ent = NULL, hp = 0, maxHP = 1, trailHP = 1, biomass = 0, phase = 1, telegraph = "", teleEnd = 0 }
local ActiveMergeFX = {}
local ActiveRoarFX = {}
local DeathPrompt = { active = false, mode = "", endTime = 0 }
local HandsSevered = { active = false, endTime = 0 }
local TRUEFORM_HALO_MAT = Material("sprites/light_glow02_add")

net.Receive("TheThing_TrueFormBossHUD", function()
	local ent = net.ReadEntity()
	local active = net.ReadBool()
	local hp = net.ReadUInt(16)
	local maxHP = math.max(1, net.ReadUInt(16))
	local bio = net.ReadUInt(8)
	local phase = net.ReadUInt(3)
	local tele = net.ReadString()
	local teleRem = net.ReadFloat()

	TrueFormHUD.ent = ent
	TrueFormHUD.active = active
	TrueFormHUD.hp = hp
	TrueFormHUD.maxHP = maxHP
	if not active then
		TrueFormHUD.trailHP = 0
	elseif TrueFormHUD.trailHP < hp then
		TrueFormHUD.trailHP = hp
	end
	TrueFormHUD.biomass = bio
	TrueFormHUD.phase = phase
	TrueFormHUD.telegraph = tele
	TrueFormHUD.teleEnd = CurTime() + teleRem
end)

net.Receive("TheThing_MergeSplitFX", function()
	local kind = net.ReadUInt(2)
	local host = net.ReadEntity()
	local partner = net.ReadEntity()
	local dur = net.ReadFloat()
	table.insert(ActiveMergeFX, {
		kind = kind,
		host = host,
		partner = partner,
		startT = CurTime(),
		endT = CurTime() + dur,
	})
end)

net.Receive("TheThing_TrueFormFX", function()
	local kind = net.ReadUInt(2)
	local pos = net.ReadVector()
	local rad = net.ReadFloat()
	if kind == 0 then
		table.insert(ActiveRoarFX, { pos = pos, rad = rad, startT = CurTime(), endT = CurTime() + 1.15 })
	end
end)

local WasSpaceDownOnPrompt = false
local SpacePromptReadyAt = 0

net.Receive("TheThing_DeathPrompt", function()
	local active = net.ReadBool()
	local mode = net.ReadString()
	local rem = net.ReadFloat()
	DeathPrompt.active = active
	DeathPrompt.mode = mode
	DeathPrompt.endTime = CurTime() + rem
	SpacePromptReadyAt = CurTime() + 0.35
	WasSpaceDownOnPrompt = input.IsKeyDown(KEY_SPACE)
end)

net.Receive("TheThing_HandsSeveredFX", function()
	local active = net.ReadBool()
	local rem = net.ReadFloat()
	HandsSevered.active = active
	HandsSevered.endTime = CurTime() + rem
end)

-- Hide viewmodel hands during the 4-second hands-severed bleedout!
hook.Add("PreDrawViewModel", "TheThing_HideHandsWhenSevered", function()
	if HandsSevered.active and CurTime() < HandsSevered.endTime then
		return true
	end
end)

-- Press SPACE during Death Prompt to choose "Die Now" immediately (uses input.IsKeyDown edge-trigger in Think so it ALWAYS works while dead!)
hook.Add("Think", "TheThing_DeathPromptSpaceKey", function()
	if not DeathPrompt.active then
		WasSpaceDownOnPrompt = false
		return
	end
	if CurTime() >= DeathPrompt.endTime then
		DeathPrompt.active = false
		return
	end
	if CurTime() < SpacePromptReadyAt then
		WasSpaceDownOnPrompt = input.IsKeyDown(KEY_SPACE)
		return
	end
	local down = input.IsKeyDown(KEY_SPACE)
	if down and not WasSpaceDownOnPrompt then
		WasSpaceDownOnPrompt = true
		DeathPrompt.active = false
		net.Start("TheThing_DeathPromptChoice")
			net.WriteString("die_now")
		net.SendToServer()
	elseif not down then
		WasSpaceDownOnPrompt = false
	end
end)

-- Drive procedural ValveBiped run/attack/merge/split animations + True Form crimson halo & tendrils!
hook.Add("PostDrawOpaqueRenderables", "TheThing_NewVisualsAndAnims", function()
	local now = CurTime()

	-- 1. Procedural animations for transformed ValveBiped Things
	if THE_THING.ApplyProceduralThingAnim then
		for cls, _ in pairs(THE_THING.Config.ThingClasses or {}) do
			for _, ent in ipairs(ents.FindByClass(cls)) do
				if IsValid(ent) and ent:Health() > 0 and (not ent.GetIsTransformed or ent:GetIsTransformed()) then
					local v = ent.GetThingVariant and ent:GetThingVariant() or ""
					if v ~= "trueform" then
						THE_THING.ApplyProceduralThingAnim(ent, v, now)
					end
				end
			end
		end
	end

	-- 2. True Form towering crimson halo backlight (matching reference artwork!) + 14 thick writhing tendrils
	for _, tf in ipairs(ents.FindByClass("npc_thing_trueform")) do
		if IsValid(tf) and tf:Health() > 0 then
			local phase = tf.GetBossPhase and tf:GetBossPhase() or 1
			local pulse = 1 + math.sin(now * (2.5 + phase)) * 0.08
			local haloPos = tf:LocalToWorld(Vector(-48, 0, 445))
			local frontGlowPos = tf:LocalToWorld(Vector(120, 0, 315))
			local glowCol = (phase >= 3) and Color(255, 22, 18, 250) or Color(235, 20, 14, 235)

			render.SetMaterial(TRUEFORM_HALO_MAT)
			render.DrawSprite(haloPos, 680 * pulse, 520 * pulse, glowCol)
			render.DrawSprite(haloPos + Vector(0, 0, -110), 480 * pulse, 380 * pulse, Color(180, 14, 14, 180))

			local dl = DynamicLight(tf:EntIndex() + 4000)
			if dl then
				dl.pos = haloPos
				dl.r = 255
				dl.g = 22
				dl.b = 18
				dl.brightness = 3.4 + phase * 0.8
				dl.Decay = 500
				dl.Size = 1150 + phase * 220
				dl.DieTime = now + 0.15
			end
			local dlFront = DynamicLight(tf:EntIndex() + 4001)
			if dlFront then
				dlFront.pos = frontGlowPos
				dlFront.r = 255
				dlFront.g = 48
				dlFront.b = 32
				dlFront.brightness = 2.0 + phase * 0.4
				dlFront.Decay = 500
				dlFront.Size = 680
				dlFront.DieTime = now + 0.15
			end

			-- 12 thick wall-safe dark-crimson root & shoulder tendrils
			local base = tf:GetPos()
			local right = tf:GetRight()
			local fwd = tf:GetForward()
			local up = Vector(0, 0, 1)
			for i = 1, 10 do
				local ang = math.rad((i / 10) * 360 + math.sin(now * 0.8 + i) * 6)
				local dir = Vector(math.cos(ang), math.sin(ang), 0.18):GetNormalized()
				local origin = base + dir * 56 + Vector(0, 0, (i % 2 == 0) and 220 or 90)
				DrawFleshTentacle(origin, dir, dir:Cross(up), up, 165 + (i % 3) * 35, 16, i * 1.9, now, base + Vector(0, 0, 180), tf)
			end
			for side = -1, 1, 2 do
				local sh = tf:LocalToWorld(Vector(12, side * 86, 360))
				local sd = (fwd * 0.6 + right * (side * 0.75) - up * 0.35):GetNormalized()
				DrawFleshTentacle(sh, sd, fwd, up, 145, 12, side * 5.2, now, sh, tf)
			end
		end
	end

	-- 3. Merge/Split Tendril FX
	for i = #ActiveMergeFX, 1, -1 do
		local fx = ActiveMergeFX[i]
		if now >= fx.endT or not IsValid(fx.host) then
			table.remove(ActiveMergeFX, i)
		else
			local hPos = fx.host:WorldSpaceCenter()
			if fx.kind == 0 and IsValid(fx.partner) then
				local pPos = fx.partner:WorldSpaceCenter()
				local dir = (pPos - hPos)
				local len = dir:Length()
				if len > 4 then
					dir:Normalize()
					for t = 1, 4 do
						DrawFleshTentacle(hPos + VectorRand() * 10, dir, Vector(0, 0, 1), dir:Cross(Vector(0, 0, 1)), len, 7.5, t * 2.1, now, hPos, fx.host)
					end
				end
			else
				for t = 1, 5 do
					local d = VectorRand():GetNormalized()
					DrawFleshTentacle(hPos, d, Vector(0, 0, 1), d:Cross(Vector(0, 0, 1)), 85, 6.5, t * 3.1, now, hPos, fx.host)
				end
			end
		end
	end

	-- 4. True Form Roar Shockwave Ring FX
	for i = #ActiveRoarFX, 1, -1 do
		local r = ActiveRoarFX[i]
		if now >= r.endT then
			table.remove(ActiveRoarFX, i)
		else
			local frac = math.Clamp((now - r.startT) / math.max(0.1, r.endT - r.startT), 0, 1)
			local curR = r.rad * frac
			local alpha = math.floor((1 - frac) * 190)
			render.SetColorMaterial()
			render.DrawSphere(r.pos, curR, 24, 16, Color(180, 18, 18, math.floor(alpha * 0.25)))
		end
	end
end)

-- Draw Top-Center True Form Boss Bar, Player Death Prompt, and Hands-Severed Vignette!
hook.Add("HUDPaint", "TheThing_OverhaulHUD", function()
	local w, h = ScrW(), ScrH()
	local now = CurTime()

	-- 1. True Form Custom Boss Bar
	if TrueFormHUD.active and IsValid(TrueFormHUD.ent) and TrueFormHUD.hp > 0 then
		TrueFormHUD.trailHP = Lerp(math.Clamp(FrameTime() * 2.8, 0, 1), TrueFormHUD.trailHP or TrueFormHUD.hp, TrueFormHUD.hp)
		local bw, bh = math.min(680, w * 0.56), 24
		local bx, by = (w - bw) * 0.5, 42
		local hpFrac = math.Clamp(TrueFormHUD.hp / math.max(1, TrueFormHUD.maxHP), 0, 1)
		local trFrac = math.Clamp(TrueFormHUD.trailHP / math.max(1, TrueFormHUD.maxHP), 0, 1)
		local roman = ({ [1] = "PHASE I", [2] = "PHASE II — ENRAGED", [3] = "PHASE III — APOCALYPSE" })[TrueFormHUD.phase] or "PHASE I"

		draw.RoundedBox(6, bx - 10, by - 28, bw + 20, bh + 44, Color(10, 6, 8, 225))
		surface.SetDrawColor(165, 22, 24, 240)
		surface.DrawOutlinedRect(bx - 10, by - 28, bw + 20, bh + 44, 2)

		draw.SimpleTextOutlined("THE TRUE FORM", "DermaLarge", w * 0.5, by - 14, Color(255, 70, 65), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 240))
		draw.SimpleText(string.format("%s  •  BIOMASS: %d", roman, TrueFormHUD.biomass), "DermaDefaultBold", bx, by + bh + 6, Color(235, 195, 110), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(string.format("%d / %d HP", TrueFormHUD.hp, TrueFormHUD.maxHP), "DermaDefaultBold", bx + bw, by + bh + 6, Color(245, 225, 220), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		surface.SetDrawColor(36, 12, 14, 240)
		surface.DrawRect(bx, by, bw, bh)
		surface.SetDrawColor(235, 155, 55, 220)
		surface.DrawRect(bx + 2, by + 2, (bw - 4) * trFrac, bh - 4)
		surface.SetDrawColor(185, 18, 22, 255)
		surface.DrawRect(bx + 2, by + 2, (bw - 4) * hpFrac, bh - 4)

		-- Flashing Boss Bar Telegraph Warning!
		if TrueFormHUD.telegraph ~= "" and now < TrueFormHUD.teleEnd then
			local flash = (math.sin(now * 16) > 0) and Color(255, 235, 85) or Color(255, 65, 55)
			draw.SimpleTextOutlined(TrueFormHUD.telegraph, "DermaLarge", w * 0.5, by + bh + 34, flash, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 2, Color(0, 0, 0, 255))
		end
	end

	-- 2. Hands-Severed 4s Bleedout Vignette
	if HandsSevered.active and now < HandsSevered.endTime then
		local rem = math.max(0, HandsSevered.endTime - now)
		local pulse = 90 + math.sin(now * 14) * 45
		surface.SetDrawColor(165, 10, 14, math.floor(pulse))
		surface.DrawRect(0, 0, w, 46)
		surface.DrawRect(0, h - 46, w, 46)
		surface.DrawRect(0, 0, 46, h)
		surface.DrawRect(w - 46, 0, 46, h)
		draw.SimpleTextOutlined(string.format("YOUR HANDS WERE SEVERED!  BLEEDING OUT: %.1fs", rem), "DermaLarge", w * 0.5, h * 0.35, Color(255, 80, 75), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2, Color(0, 0, 0, 255))
	end

	-- 3. Player Death Prompt (Die Now vs Wait for Revival / Revive as a Thing in 10s!)
	if DeathPrompt.active and now < DeathPrompt.endTime then
		local rem = math.max(0, DeathPrompt.endTime - now)
		local boxW, boxH = 540, 112
		local px, py = (w - boxW) * 0.5, h * 0.68
		local isTC = (DeathPrompt.mode == "thing_corpse")
		local accent = isTC and Color(220, 42, 42) or Color(95, 195, 255)
		local title = isTC and "YOU BECAME A THING CORPSE" or "YOU ARE DOWN — WAITING FOR REVIVAL"
		local sub = isTC
			and string.format("Reviving as a Thing with your held weapons in %.1fs...", rem)
			or  string.format("Hold for a Doctor or Defibrillator (%.1fs remaining)...", rem)

		draw.RoundedBox(6, px, py, boxW, boxH, Color(10, 12, 16, 232))
		surface.SetDrawColor(accent.r, accent.g, accent.b, 240)
		surface.DrawOutlinedRect(px, py, boxW, boxH, 2)
		draw.SimpleTextOutlined(title, "DermaLarge", w * 0.5, py + 24, accent, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 240))
		draw.SimpleText(sub, "DermaDefaultBold", w * 0.5, py + 56, Color(235, 235, 240), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		draw.SimpleText("[SPACE] DIE NOW & RESPAWN", "DermaDefaultBold", w * 0.5, py + 86, Color(255, 210, 95), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end)
