AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Thing Infection Fluid"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

if SERVER then
	function ENT:Initialize()
		local mdl = THE_THING.Config.Models.AcidSpit
		if not util.IsValidModel(mdl) then
			mdl = "models/Gibs/Antlion_gib_small_2.mdl"
		end
		self:SetModel(mdl)
		self:SetMaterial(THE_THING.Config.Models.FleshMaterial)
		self:SetColor(Color(172, 24, 34))
		self:PhysicsInitSphere(6, "flesh")
		self:SetCollisionGroup(COLLISION_GROUP_PROJECTILE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetMass(1)
			phys:EnableDrag(false)
			phys:Wake()
		end

		self.Impacted = false
		self.DieTime = CurTime() + 5
	end

	function ENT:Think()
		if CurTime() >= self.DieTime then
			self:Remove()
		end
	end

	function ENT:PhysicsCollide(data, phys)
		if self.Impacted then return end
		self.Impacted = true

		local hitPos = data.HitPos or self:GetPos()
		local owner = IsValid(self.SpitOwner) and self.SpitOwner or self

		self:EmitSound("physics/flesh/flesh_squishy_impact_hard2.wav", 78, math.random(95, 120), 0.85)
		THE_THING.SpawnBloodBurst(hitPos, 5, 0.9)
		util.Decal("Blood", hitPos + data.HitNormal * 4, hitPos - data.HitNormal * 16)

		-- Infection Fluid: 5 flat damage (NO tick/DoT damage), -15% movement speed slow, and delayed infection chance!
		for _, ent in ipairs(ents.FindInSphere(hitPos, 78)) do
			if IsValid(ent) and ent ~= owner and not THE_THING.IsThingMonster(ent) and not THE_THING.InfectedNPCs[ent] then
				if ent:IsPlayer() or ent:IsNPC() then
					local dmg = DamageInfo()
					dmg:SetDamage(5) -- Flat 5 damage, zero tick/DoT!
					dmg:SetDamageType(DMG_GENERIC)
					dmg:SetAttacker(owner)
					dmg:SetInflictor(self)
					dmg:SetDamagePosition(hitPos)
					ent:TakeDamageInfo(dmg)

					-- Apply -15% movement speed slow for 4.5s
					if THE_THING.ApplyInfectionFluidSlow then
						THE_THING.ApplyInfectionFluidSlow(ent, 4.5)
					end

					-- Chance to apply an undetectable Delayed Infection (respects Hazmat Bio-Seal!)
					if not THE_THING.IsInfected(ent) and THE_THING.ApplyDelayedInfection then
						local infectedRoll = THE_THING.RollInfectionWithHazmat and THE_THING.RollInfectionWithHazmat(ent, 0.34, 15) or (math.Rand(0, 1) < 0.34)
						if infectedRoll then
							THE_THING.ApplyDelayedInfection(ent, owner, "fluid")
						end
					end
				end
			end
		end

		-- Spawn sizzling corrosive acid puddle when fired by Bile-Spitter!
		if self.LeaveAcidPool then
			local trFloor = util.TraceLine({
				start = hitPos + Vector(0, 0, 18),
				endpos = hitPos - Vector(0, 0, 160),
				filter = { self, owner },
				mask = MASK_SOLID_BRUSHONLY,
			})
			if trFloor.Hit then
				local pool = ents.Create("ent_thing_acid_pool")
				if IsValid(pool) then
					pool:SetPos(trFloor.HitPos + Vector(0, 0, 2))
					pool.PoolOwner = owner
					pool.PoolRadius = 68
					pool.LifeTime = 7.0
					pool.IsVomitPool = false
					pool:Spawn()
					pool:Activate()
				end
			end
		end

		timer.Simple(0, function()
			if IsValid(self) then self:Remove() end
		end)
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
	end
end
