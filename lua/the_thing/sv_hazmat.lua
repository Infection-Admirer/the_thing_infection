-- The Thing: Outpost 31 Infection
-- Wearable HL2-style Hazmat Suit system for Players and NPCs (with Bio-Seal Integrity!)

THE_THING = THE_THING or {}

function THE_THING.HasHazmat(ent)
	if not IsValid(ent) then return false end
	return ent:GetNWBool("TheThing_HasHazmat", false)
end

function THE_THING.GetHazmatSeal(ent)
	if not THE_THING.HasHazmat(ent) then return 0 end
	return ent:GetNWInt("TheThing_HazmatSeal", 100)
end

-- Blood Crawlers CANNOT attack Hazmat-sealed wearers
function THE_THING.CanBloodCrawlerAttack(target)
	if not IsValid(target) then return false end
	if THE_THING.HasHazmat(target) then return false end
	return true
end

-- Spider-Heads CANNOT head-latch infect Hazmat-sealed wearers
function THE_THING.CanSpiderHeadInfect(target)
	if not IsValid(target) then return false end
	if THE_THING.HasHazmat(target) then return false end
	return true
end

-- Evaluates Thing attack infection against a Hazmat Suit:
-- - Intact Bio-Seal (> 40%): GUARANTEED block (0% infection), tears 25% seal per hit with audio + HUD alert!
-- - Torn Bio-Seal (<= 40%): cuts infection chance by 75% (baseChance * 0.25) instead of full rate.
function THE_THING.RollInfectionWithHazmat(target, baseChance, sealDamage)
	local chance = baseChance or 0.35
	if not THE_THING.HasHazmat(target) then
		return math.Rand(0, 1) < chance
	end

	local seal = THE_THING.GetHazmatSeal(target)
	local tear = sealDamage or 25
	local newSeal = math.max(0, seal - tear)
	target:SetNWInt("TheThing_HazmatSeal", newSeal)

	if seal > 40 then
		-- Intact bio-seal completely blocks contamination!
		if SERVER then
			target:EmitSound("physics/rubber/rubber_tire_impact_soft2.wav", 78, math.random(105, 122), 0.9)
			if target:IsPlayer() and (not target.NextHazmatWarn or CurTime() > target.NextHazmatWarn) then
				target.NextHazmatWarn = CurTime() + 0.6
				if newSeal <= 40 then
					target:EmitSound("items/suitchargeno1.wav", 76, 95, 0.85)
					target:ChatPrint(string.format("[HAZMAT] WARNING: Bio-seal breached (%d%%)! Contamination risk active (still -75%% vs unsuited).", newSeal))
				else
					target:ChatPrint(string.format("[HAZMAT] Bio-seal deflected Thing contamination! (Seal: %d%%)", newSeal))
				end
			end
		end
		return false
	end

	-- Even after seal breach, torn Hazmat suit still reduces infection chance by 75%!
	chance = chance * 0.25
	local infected = math.Rand(0, 1) < chance
	if not infected and SERVER and target:IsPlayer() and (not target.NextHazmatWarn or CurTime() > target.NextHazmatWarn) then
		target.NextHazmatWarn = CurTime() + 0.8
		target:ChatPrint(string.format("[HAZMAT] Torn suit barely resisted infection! (Seal: %d%%)", newSeal))
	end
	return infected
end

function THE_THING.EquipHazmat(ent, isCombine)
	if not SERVER or not IsValid(ent) then return false end
	if THE_THING.HasHazmat(ent) then return false end

	ent:SetNWBool("TheThing_HasHazmat", true)
	ent:SetNWBool("TheThing_HazmatCombine", isCombine == true)
	ent:SetNWInt("TheThing_HazmatSeal", 100)

	if ent:IsPlayer() then
		ent.ThingPreHazmatModel = ent:GetModel()
		ent.ThingPreHazmatColor = ent:GetColor()
		local suitMdl = isCombine and "models/player/combine_soldier_prisonguard.mdl" or "models/player/police.mdl"
		if util.IsValidModel(suitMdl) then
			ent:SetModel(suitMdl)
		end
		ent:SetColor(isCombine and Color(188, 170, 128) or Color(224, 192, 68))
		ent:EmitSound("items/suitchargeok1.wav", 78, 105, 0.85)
		ent:ChatPrint("[HAZMAT] Sealed HL2 Hazmat Suit equipped (100% Bio-Seal): immune to Blood Crawlers & Spider-Head infection, blocks initial Thing hits & cuts breach risk by 75%.")
		return true
	elseif ent:IsNPC() then
		ent.ThingPreHazmatModel = ent:GetModel()
		ent.ThingPreHazmatColor = ent:GetColor()
		if isCombine then
			ent:SetColor(Color(188, 170, 128))
		else
			ent:SetColor(Color(224, 192, 68))
		end
		ent:EmitSound("items/suitchargeok1.wav", 74, 108, 0.75)
		return true
	end

	return false
end

function THE_THING.UnequipHazmat(ent, dropPickup)
	if not SERVER or not IsValid(ent) then return end
	if not THE_THING.HasHazmat(ent) then return end

	ent:SetNWBool("TheThing_HasHazmat", false)
	ent:SetNWBool("TheThing_HazmatCombine", false)
	ent:SetNWInt("TheThing_HazmatSeal", 0)

	if ent:IsPlayer() then
		if ent.ThingPreHazmatModel and util.IsValidModel(ent.ThingPreHazmatModel) then
			ent:SetModel(ent.ThingPreHazmatModel)
		end
		ent:SetColor(ent.ThingPreHazmatColor or Color(255, 255, 255))
		ent.ThingPreHazmatModel = nil
		ent.ThingPreHazmatColor = nil
		if dropPickup then
			local suit = ents.Create("ent_thing_hazmat")
			if IsValid(suit) then
				suit:SetPos(ent:GetPos() + ent:GetForward() * 44 + Vector(0, 0, 12))
				suit:SetAngles(Angle(0, ent:EyeAngles().y, 0))
				suit:Spawn()
			end
		end
	elseif ent:IsNPC() then
		ent:SetColor(ent.ThingPreHazmatColor or Color(255, 255, 255))
		ent.ThingPreHazmatModel = nil
		ent.ThingPreHazmatColor = nil
	end
end

hook.Add("PlayerSpawn", "TheThing_ResetHazmatOnSpawn", function(ply)
	if IsValid(ply) then
		ply:SetNWBool("TheThing_HasHazmat", false)
		ply:SetNWBool("TheThing_HazmatCombine", false)
		ply:SetNWInt("TheThing_HazmatSeal", 0)
		ply.ThingPreHazmatModel = nil
		ply.ThingPreHazmatColor = nil
	end
end)

hook.Add("PlayerDeath", "TheThing_ClearHazmatOnDeath", function(ply)
	if IsValid(ply) then
		ply:SetNWBool("TheThing_HasHazmat", false)
		ply:SetNWBool("TheThing_HazmatCombine", false)
		ply:SetNWInt("TheThing_HazmatSeal", 0)
	end
end)

concommand.Add("thing_drop_hazmat", function(ply)
	if IsValid(ply) and THE_THING.HasHazmat(ply) then
		THE_THING.UnequipHazmat(ply, true)
		ply:ChatPrint("[HAZMAT] Removed and dropped HL2 Hazmat Suit.")
	end
end)

-- Allow NPCs wearing damaged Hazmat suits (Bio-Seal < 75%) to find & apply unowned Patch Tape on the ground!
timer.Create("TheThing_NPCHazmatRepairLoop", 1.2, 0, function()
	if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then return end
	local patches = {}
	for _, p in ipairs(ents.FindByClass("weapon_thing_hazmatpatch")) do
		if IsValid(p) and not IsValid(p:GetOwner()) then
			table.insert(patches, p)
		end
	end
	if #patches == 0 then return end

	for _, npc in ipairs(ents.GetAll()) do
		if IsValid(npc) and npc:IsNPC() and npc:Health() > 0 and THE_THING.HasHazmat(npc) and THE_THING.GetHazmatSeal(npc) < 75 then
			local inFight = IsValid(npc.GetEnemy and npc:GetEnemy()) and npc:GetPos():DistToSqr(npc:GetEnemy():GetPos()) < (280 * 280)
			if not inFight then
				local nPos = npc:GetPos()
				local bestPatch, bestDist = nil, 560
				for _, p in ipairs(patches) do
					if IsValid(p) and not IsValid(p:GetOwner()) then
						local d = nPos:Distance(p:GetPos())
						if d < bestDist then
							bestDist = d
							bestPatch = p
						end
					end
				end
				if IsValid(bestPatch) then
					if bestDist <= 78 then
						if npc.SelectWeightedSequence and npc:SelectWeightedSequence(ACT_PICKUP_GROUND) >= 0 then
							npc:SetActivity(ACT_PICKUP_GROUND)
						end
						local newSeal = math.min(100, THE_THING.GetHazmatSeal(npc) + 45)
						npc:SetNWInt("TheThing_HazmatSeal", newSeal)
						npc:EmitSound("physics/cardboard/cardboard_box_impact_soft2.wav", 78, 118, 0.9)
						npc:EmitSound("items/suitchargeok1.wav", 74, 118, 0.8)
						bestPatch:Remove()
					elseif npc.SetLastPosition and npc.SetSchedule then
						npc:SetLastPosition(bestPatch:GetPos())
						npc:SetSchedule(SCHED_FORCED_GO)
					end
				end
			end
		end
	end
end)
