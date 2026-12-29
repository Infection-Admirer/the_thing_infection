AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Corrosive Acid Pool"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "IsVomitPool")
	self:NetworkVar("Float", 0, "Radius")
end

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/hunter/plates/plate1x1.mdl")
		self:SetNoDraw(true)
		self:SetSolid(SOLID_NONE)
		self:SetMoveType(MOVETYPE_NONE)
		self:DrawShadow(false)

		self.PoolRadius = self.PoolRadius or 76
		self.IsVomitPool = self.IsVomitPool or false
		self:SetRadius(self.PoolRadius)
		self:SetIsVomitPool(self.IsVomitPool)
		self.DieTime = CurTime() + (self.LifeTime or 7.0)
		self.NextTick = CurTime() + 0.15
		self.InfectChance = self.InfectChance or (self.IsVomitPool and 0.75 or 0.25)
		self.TickDamage = self.TickDamage or (self.IsVomitPool and 6 or 5)
	end

	function ENT:Think()
		local now = CurTime()
		if now >= self.DieTime then
			self:Remove()
			return
		end
		if now >= self.NextTick then
			self.NextTick = now + 0.55
			local pos = self:GetPos()
			local rad = self.PoolRadius or 76
			local owner = IsValid(self.PoolOwner) and self.PoolOwner or self

			for _, ent in ipairs(ents.FindInSphere(pos, rad)) do
				if IsValid(ent) and ent ~= owner and not THE_THING.IsThingMonster(ent) then
					if (ent:IsPlayer() and ent:Alive()) or (ent:IsNPC() and ent:Health() > 0) then
						local ez = ent:GetPos().z
						if math.abs(ez - pos.z) <= 58 then
							local hasHaz = THE_THING.HasHazmat and THE_THING.HasHazmat(ent)
							if not hasHaz then
								local dmg = DamageInfo()
								dmg:SetDamage(self.TickDamage)
								dmg:SetDamageType(DMG_ACID)
								dmg:SetAttacker(owner)
								dmg:SetInflictor(self)
								dmg:SetDamagePosition(ent:GetPos() + Vector(0, 0, 12))
								ent:TakeDamageInfo(dmg)

								if THE_THING.ApplyInfectionFluidSlow then
									THE_THING.ApplyInfectionFluidSlow(ent, 2.5)
								end
								if not THE_THING.IsInfected(ent) and THE_THING.ApplyDelayedInfection and math.Rand(0, 1) < self.InfectChance then
									THE_THING.ApplyDelayedInfection(ent, owner, self.IsVomitPool and "trueform_vomit" or "acid_pool")
								end
							end
						end
					end
				end
			end
		end
		self:NextThink(now + 0.15)
		return true
	end
end

if CLIENT then
	local POOL_MAT = Material("effects/splash4")
	function ENT:Draw()
		local pos = self:GetPos() + Vector(0, 0, 1.8)
		local rad = math.max(32, self:GetRadius() or 76)
		local isVomit = self:GetIsVomitPool()
		local pulse = 1 + math.sin(CurTime() * 4.5 + self:EntIndex()) * 0.04
		local col = isVomit and Color(115, 28, 32, 205) or Color(128, 162, 42, 195)
		render.SetMaterial(POOL_MAT)
		render.DrawQuadEasy(pos, Vector(0, 0, 1), rad * 2 * pulse, rad * 2 * pulse, col, (self:EntIndex() * 37) % 360)
	end
end
