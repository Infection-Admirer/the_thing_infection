AddCSLuaFile()

ENT.Base = "npc_thing_base"
ENT.PrintName = "Frozen Thing (Ice Block)"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.ThingVariant = "splitface"
ENT.CanSplitSpiderHead = true
ENT.CanEvolveToBlair = false
ENT.CanRedisguise = false
ENT.StartsDocile = true

function ENT:SetupDataTables()
	if self.BaseClass and self.BaseClass.SetupDataTables then
		self.BaseClass.SetupDataTables(self)
	end
	self:NetworkVar("Bool", 1, "IsFrozen")
end

function ENT:SetupThingStats()
	local mdl = "models/Humans/Group03/male_09.mdl"
	self:SetModel(mdl)
	self:SetModelScale(1.08, 0)
	self:SetColor(Color(185, 215, 235))
	self:SetHealth(420)
	self:SetMaxHealth(420)
	self.WalkSpeed = 128
	self.RunSpeed = 295
	self.MeleeDamage = 36
	self.MeleeRange = 88
	self.MeleeCooldown = 0.92
	self.SpitCooldown = 6.0

	self:SetIsFrozen(true)
	self:SetIsTransformed(false)
	self.UnobservedSince = CurTime()
	self.ThawDelay = 12.0

	self.loco:SetStepHeight(24)
	self.loco:SetJumpHeight(68)
	self.loco:SetDeathDropHeight(580)
	self.loco:SetAcceleration(700)
	self.loco:SetDeceleration(800)
end

-- Do NOT create an npc_bullseye while frozen so zero NPCs ever target or attack the ice block!
function ENT:CreateNPCTargetBullseye()
	if self:GetIsFrozen() then return end
	if self.BaseClass and self.BaseClass.CreateNPCTargetBullseye then
		self.BaseClass.CreateNPCTargetBullseye(self)
	end
end

function ENT:IsAnyoneWatching()
	local center = self:WorldSpaceCenter()
	local ignorePlayers = THE_THING.ShouldIgnorePlayers and THE_THING.ShouldIgnorePlayers() or false
	for _, ply in ipairs(player.GetAll()) do
		if IsValid(ply) and not ignorePlayers and ply:Alive() and ply:GetPos():DistToSqr(center) < (1200 * 1200) then
			if THE_THING.HasClearSight and THE_THING.HasClearSight(ply:EyePos(), center, { ply, self }) then
				return true
			end
		end
	end
	for _, npc in ipairs(ents.FindInSphere(center, 950)) do
		if IsValid(npc) and npc ~= self and npc:IsNPC() and npc:Health() > 0 and npc:GetClass() ~= "npc_bullseye"
			and not THE_THING.IsInfected(npc) and not THE_THING.IsThingMonster(npc) then
			if THE_THING.HasClearSight and THE_THING.HasClearSight(npc:EyePos(), center, { npc, self }) then
				return true
			end
		end
	end
	return false
end

function ENT:ThawAndBreakFree()
	if not SERVER or not self:GetIsFrozen() then return end
	self:SetIsFrozen(false)
	self:SetIsTransformed(true)
	self:SetColor(Color(220, 185, 182))
	self:ApplyServerMutationVisuals()
	self:StartTransformation(1.6)
	self:CreateNPCTargetBullseye()

	local pos = self:WorldSpaceCenter()
	self:EmitSound("physics/glass/glass_sheet_break1.wav", 102, 78, 1.0)
	self:EmitSound("physics/glass/glass_largesheet_break2.wav", 96, 86, 0.95)
	util.ScreenShake(pos, 6, 5, 0.75, 480)
	local ed = EffectData()
	ed:SetOrigin(pos)
	ed:SetScale(2.0)
	util.Effect("GlassImpact", ed, true, true)
	THE_THING.BroadcastRadio("[OUTPOST 31] The frozen specimen in the ice block has THAWED and escaped!", Color(145, 225, 255))
end

-- Predator Targeting: prefer lone isolated targets OR crowds of unarmed/defenseless NPCs; avoid armed squads!
function ENT:FindNearestPrey(maxRange)
	if self:GetIsFrozen() then return nil end
	maxRange = maxRange or 1800
	local myPos = self:GetPos()
	local myEye = myPos + Vector(0, 0, 52)
	local bestTarget, bestScore = nil, -1e9

	local function scoreCandidate(cand)
		if not self:IsValidPrey(cand) then return end
		local cPos = cand:GetPos()
		local dist = myPos:Distance(cPos)
		if dist > maxRange then return end
		local cEye = cand.EyePos and cand:EyePos() or cand:WorldSpaceCenter()
		if not (THE_THING.HasClearSight and THE_THING.HasClearSight(myEye, cEye, { self, cand, self.NPCTargetBullseye })) then return end

		local armedNear, unarmedNear = 0, 0
		for _, other in ipairs(ents.FindInSphere(cPos, 400)) do
			if IsValid(other) and other ~= cand and other ~= self and self:IsValidPrey(other) then
				if THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(other) then
					armedNear = armedNear + 1
				else
					unarmedNear = unarmedNear + 1
				end
			end
		end
		if THE_THING.IsEntityArmed and THE_THING.IsEntityArmed(cand) then
			armedNear = armedNear + 1
		end

		local score = 1000 - dist * 0.55
		if armedNear == 0 and unarmedNear == 0 then
			score = score + 750 -- Lone isolated target!
		elseif armedNear == 0 and unarmedNear >= 1 then
			score = score + 580 + unarmedNear * 90 -- Crowd of unarmed/defenseless people!
		else
			score = score - armedNear * 360 -- Avoid large armed squads!
		end

		if score > bestScore then
			bestScore = score
			bestTarget = cand
		end
	end

	for _, ply in ipairs(player.GetAll()) do scoreCandidate(ply) end
	for _, ent in ipairs(ents.FindInSphere(myPos, maxRange)) do
		if ent:IsNPC() or ent:GetClass() == "npc_thing_husky" then scoreCandidate(ent) end
	end

	if IsValid(bestTarget) and self.RememberPreySight then
		self:RememberPreySight(bestTarget)
	end
	return bestTarget
end

function ENT:OnInjured(dmginfo)
	if self:GetIsFrozen() then
		-- Ignore passive damage while frozen unless burned directly with fire/blast
		if not dmginfo:IsDamageType(DMG_BURN) and not dmginfo:IsDamageType(DMG_BLAST) then
			dmginfo:SetDamage(0)
			return
		end
		self:ThawAndBreakFree()
	end
	if self.BaseClass and self.BaseClass.OnInjured then
		self.BaseClass.OnInjured(self, dmginfo)
	end
end

function ENT:RunBehaviour()
	while IsValid(self) do
		if THE_THING.IsAIDisabled and THE_THING.IsAIDisabled() then
			self.loco:SetDesiredSpeed(0)
			self.loco:SetVelocity(vector_origin)
			self:PlaySafeActivity({ ACT_IDLE })
			self.UnobservedSince = CurTime()
			coroutine.wait(0.25)
		elseif self:GetIsFrozen() then
			self.loco:SetDesiredSpeed(0)
			self:PlaySafeActivity({ ACT_IDLE })
			if self:IsAnyoneWatching() then
				self.UnobservedSince = CurTime()
			elseif (CurTime() - (self.UnobservedSince or CurTime())) >= (self.ThawDelay or 12.0) then
				self:ThawAndBreakFree()
			end
			coroutine.wait(0.5)
		else
			if self.BaseClass and self.BaseClass.RunBehaviour then
				self.BaseClass.RunBehaviour(self)
			end
			return
		end
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
		if self:GetIsFrozen() then
			-- Render translucent frosted cyan ice slab enclosing the Thing!
			local pos = self:GetPos() + Vector(0, 0, 42)
			local ang = self:GetAngles()
			render.SetColorMaterial()
			render.DrawBox(pos, ang, Vector(-24, -22, -42), Vector(24, 22, 46), Color(155, 222, 250, 125))
			render.DrawWireframeBox(pos, ang, Vector(-24.5, -22.5, -42.5), Vector(24.5, 22.5, 46.5), Color(220, 245, 255, 190), true)
		end
	end
end
