AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Napalm Fire Patch"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/hunter/blocks/cube025x025x025.mdl")
		self:SetNoDraw(true)
		self:SetSolid(SOLID_NONE)
		self:SetMoveType(MOVETYPE_NONE)
		self.DieTime = CurTime() + math.Rand(5.5, 7.5)
		self.NextBurnTick = 0
		self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 74, math.random(95, 115), 0.7)
	end

	function ENT:Think()
		if CurTime() >= self.DieTime then
			self:Remove()
			return
		end

		if CurTime() >= self.NextBurnTick then
			self.NextBurnTick = CurTime() + 0.35
			local pos = self:GetPos()
			local attacker = IsValid(self.FireOwner) and self.FireOwner or self

			for _, ent in ipairs(ents.FindInSphere(pos, 72)) do
				if IsValid(ent) and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "prop_ragdoll") then
					local skipFriendlyFlame = ent:IsNPC() and (ent == attacker or (ent.ThingSpecialistRole == "combine_flameteam" and IsValid(attacker) and attacker.ThingSpecialistRole == "combine_flameteam"))
					if not skipFriendlyFlame then
						local dmg = DamageInfo()
						dmg:SetDamage(9)
						dmg:SetDamageType(DMG_BURN)
						dmg:SetAttacker(attacker)
						dmg:SetInflictor(self)
						dmg:SetDamagePosition(ent:WorldSpaceCenter())
						ent:TakeDamageInfo(dmg)
						if not ent:IsOnFire() then
							ent:Ignite(4)
						end
					end
				end
			end
		end

		self:NextThink(CurTime() + 0.15)
		return true
	end
end

if CLIENT then
	function ENT:Initialize()
		self.Emitter = ParticleEmitter(self:GetPos())
		self.NextPuff = 0
	end

	function ENT:Think()
		local pos = self:GetPos()

		-- Warm flickering fire light
		local dlight = DynamicLight(self:EntIndex())
		if dlight then
			dlight.pos = pos + Vector(0, 0, 18)
			dlight.r = 255
			dlight.g = math.random(115, 155)
			dlight.b = 30
			dlight.brightness = 2.2
			dlight.Decay = 600
			dlight.Size = 185
			dlight.DieTime = CurTime() + 0.15
		end

		if self.Emitter and CurTime() >= self.NextPuff then
			self.NextPuff = CurTime() + 0.06
			for i = 1, 2 do
				local p = self.Emitter:Add("particles/flamelet" .. math.random(1, 5), pos + Vector(math.Rand(-26, 26), math.Rand(-26, 26), 4))
				if p then
					p:SetVelocity(Vector(math.Rand(-22, 22), math.Rand(-22, 22), math.Rand(55, 110)))
					p:SetDieTime(math.Rand(0.35, 0.65))
					p:SetStartAlpha(230)
					p:SetEndAlpha(0)
					p:SetStartSize(math.Rand(14, 24))
					p:SetEndSize(math.Rand(4, 10))
					p:SetRoll(math.Rand(-180, 180))
					p:SetColor(255, math.random(120, 185), 40)
				end
			end
		end
	end

	function ENT:OnRemove()
		if self.Emitter then
			self.Emitter:Finish()
			self.Emitter = nil
		end
	end

	function ENT:Draw() end
end
