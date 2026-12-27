AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Split-Face / Bennings-Thing"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "splitface"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = true
ENT.CanRedisguise = true
ENT.StartsDocile = false

function ENT:SetupThingStats()
	local stats = THE_THING.Config.Stats.SplitFaceThing
	local vis = (self.ForcedVisualVariant and self.ForcedVisualVariant > 0) and self.ForcedVisualVariant or math.random(1, 3)
	self:SetVisualVariant(vis)

	if vis == 2 then
		local mdl = "models/Humans/Group01/male_07.mdl"
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_09.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.12, 0)
		self:SetColor(Color(210, 158, 155))
	elseif vis == 3 then
		local mdl = THE_THING.RandomFrom({ "models/Humans/Group02/male_04.mdl", "models/Combine_Soldier.mdl" })
		self:SetModel(util.IsValidModel(mdl) and mdl or "models/Humans/Group03/male_09.mdl")
		self:SetSkin(0)
		self:SetModelScale(1.08, 0)
		self:SetColor(Color(208, 174, 172))
	else
		local mdl = THE_THING.ResolveNPCModel(self.InitialVictimModel)
		if not mdl or not util.IsValidModel(mdl) then
			mdl = "models/Humans/Group03/male_09.mdl"
		end
		self:SetModel(mdl)
		self:SetSkin(self.InitialVictimSkin or 0)
		self:SetModelScale(1.10, 0)
		self:SetColor(Color(220, 185, 182))
	end
	self:StripHeadcrabBodygroups()

	self:SetHealth(stats.Health)
	self:SetMaxHealth(stats.Health)
	self.WalkSpeed = stats.WalkSpeed
	self.RunSpeed = stats.RunSpeed
	self.MeleeDamage = stats.MeleeDamage
	self.MeleeRange = stats.MeleeRange
	self.MeleeCooldown = 1.0
	self.SpitCooldown = stats.SpitCooldown

	self.loco:SetStepHeight(26)
	self.loco:SetJumpHeight(66)
	self.loco:SetDeathDropHeight(600)
	self.loco:SetAcceleration(680)
	self.loco:SetDeceleration(760)
end

-- Split-Face / Bennings mutation: asymmetric hunched right shoulder + massively swollen Bennings right arm!
function ENT:ApplyServerMutationVisuals()
	if not SERVER or self.HasMutatedVisuals then return end
	self.HasMutatedVisuals = true

	local boneTweaks = {
		["ValveBiped.Bip01_Head1"] = { scale = Vector(1.15, 1.28, 1.12), ang = Angle(14, -22, 16) },
		["ValveBiped.Bip01_R_Clavicle"] = { scale = Vector(1.32, 1.32, 1.32), ang = Angle(10, -14, -18) },
		["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.46, 1.30, 1.30), ang = Angle(18, -22, -16) },
		["ValveBiped.Bip01_R_Forearm"] = { scale = Vector(1.58, 1.38, 1.38), ang = Angle(0, -18, 0) },
		["ValveBiped.Bip01_R_Hand"] = { scale = Vector(1.55, 1.45, 1.45), ang = Angle(0, 0, 0) },
	}
	for bName, cfg in pairs(boneTweaks) do
		local b = self:LookupBone(bName)
		if b and b >= 0 then
			self:ManipulateBoneScale(b, cfg.scale)
			self:ManipulateBoneAngles(b, cfg.ang)
		end
	end
end

-- Iconic Bennings-Thing Panic Shriek: layered alien howl that shakes vision & sends nearby human NPCs reeling!
function ENT:TrySpecialAttack(target)
	if not SERVER or not IsValid(target) then return end
	local dist = self:GetPos():Distance(target:GetPos())
	if dist > 540 then return end

	self.NextSpitTime = CurTime() + (self.SpitCooldown or 6.5)
	self.loco:FaceTowards(target:GetPos())

	local snd1 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
	local snd2 = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
	if snd1 then self:EmitSound(snd1, 98, math.random(74, 90), 1.0) end
	if snd2 then self:EmitSound(snd2, 95, math.random(86, 102), 0.9) end
	util.ScreenShake(self:GetPos(), 5.5, 6, 1.1, 560)

	-- Disorient & panic nearby uninfected human NPCs and shove close players slightly
	for _, ent in ipairs(ents.FindInSphere(self:GetPos(), 420)) do
		if IsValid(ent) and ent ~= self and self:IsValidPrey(ent) then
			if ent:IsNPC() and ent.AddEntityRelationship then
				local targetBe = IsValid(self.NPCTargetBullseye) and self.NPCTargetBullseye or self
				ent:AddEntityRelationship(targetBe, D_FR, 95)
				if ent.SetSchedule then
					ent:SetSchedule(SCHED_TAKE_COVER_FROM_ENEMY)
				end
				timer.Simple(2.8, function()
					if IsValid(ent) and IsValid(self) and ent.AddEntityRelationship then
						local beNow = IsValid(self.NPCTargetBullseye) and self.NPCTargetBullseye or self
						ent:AddEntityRelationship(beNow, D_HT, 99)
					end
				end)
			elseif ent:IsPlayer() and ent:GetPos():Distance(self:GetPos()) < 260 then
				ent:ViewPunch(Angle(math.Rand(-6, 6), math.Rand(-9, 9), math.Rand(-4, 4)))
			end
		end
	end
end

-- Split-Face / Bennings follows the strict Biomass economy (biomass only from 50% kill-consume or corpse feeding).
