AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "True Form Corrosive Vomit"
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
		self:SetModelScale(1.65, 0)
		self:SetMaterial(THE_THING.Config.Models.FleshMaterial)
		self:SetColor(Color(125, 14, 18))
		self:PhysicsInitSphere(9, "flesh")
		self:SetCollisionGroup(COLLISION_GROUP_PROJECTILE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetMass(1.5)
			phys:EnableDrag(false)
			phys:Wake()
		end

		self.Impacted = false
		self.DieTime = CurTime() + 6.0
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

		self:EmitSound("physics/flesh/flesh_squishy_impact_hard3.wav", 86, math.random(76, 98), 0.95)
		THE_THING.SpawnBloodBurst(hitPos, 7, 1.35)
		util.Decal("Blood", hitPos + data.HitNormal * 4, hitPos - data.HitNormal * 16)

		-- Direct splash: 14 dmg + 75% chance for Delayed Infection (STRICTLY blocked for Hazmat-suited NPCs/players!)
		for _, ent in ipairs(ents.FindInSphere(hitPos, 110)) do
			if IsValid(ent) and ent ~= owner and not THE_THING.IsThingMonster(ent) then
				if (ent:IsPlayer() and ent:Alive()) or (ent:IsNPC() and ent:Health() > 0) then
					local hasHaz = THE_THING.HasHazmat and THE_THING.HasHazmat(ent)
					local dmg = DamageInfo()
					dmg:SetDamage(hasHaz and 5 or 14)
					dmg:SetDamageType(DMG_ACID)
					dmg:SetAttacker(owner)
					dmg:SetInflictor(self)
					dmg:SetDamagePosition(hitPos)
					ent:TakeDamageInfo(dmg)

					if not hasHaz then
						if THE_THING.ApplyInfectionFluidSlow then
							THE_THING.ApplyInfectionFluidSlow(ent, 4.5)
						end
						if not THE_THING.IsInfected(ent) and THE_THING.ApplyDelayedInfection and math.Rand(0, 1) < 0.75 then
							THE_THING.ApplyDelayedInfection(ent, owner, "trueform_vomit")
						end
					elseif ent:IsPlayer() then
						ent:ChatPrint("[HAZMAT] Your Hazmat Suit blocked the True Form's infectious vomit!")
					end
				end
			end
		end

		-- Leave lingering vomit puddle
		local trFloor = util.TraceLine({
			start = hitPos + Vector(0, 0, 24),
			endpos = hitPos - Vector(0, 0, 220),
			filter = { self, owner },
			mask = MASK_SOLID_BRUSHONLY,
		})
		if trFloor.Hit then
			local pool = ents.Create("ent_thing_acid_pool")
			if IsValid(pool) then
				pool:SetPos(trFloor.HitPos + Vector(0, 0, 2))
				pool.PoolOwner = owner
				pool.PoolRadius = 92
				pool.LifeTime = 8.5
				pool.IsVomitPool = true
				pool.InfectChance = 0.75
				pool.TickDamage = 6
				pool:Spawn()
				pool:Activate()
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
