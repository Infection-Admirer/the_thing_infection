AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Combine Incendiary Plasma Orb"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/Combine_Helicopter/helicopter_bomb01.mdl")
		self:SetModelScale(0.28, 0)
		self:SetNoDraw(true)
		self:PhysicsInitSphere(8, "metal")
		self:SetCollisionBounds(Vector(-8, -8, -8), Vector(8, 8, 8))
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetCollisionGroup(COLLISION_GROUP_PROJECTILE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
			phys:SetMass(2)
			phys:EnableGravity(false)
			phys:EnableDrag(false)
			phys:SetBuoyancyRatio(0)
		end

		self.DieTime = CurTime() + 3.2
		self.Bounces = 0
		self.MaxBounces = 1
		self.HasDetonated = false
		self.HumSound = CreateSound(self, "weapons/physcannon/energy_sing_loop4.wav")
		self.HumSound:PlayEx(0.75, 132)
	end

	function ENT:StopHum()
		if self.HumSound then
			self.HumSound:Stop()
			self.HumSound = nil
		end
	end

	function ENT:Detonate(hitPos, hitNormal)
		if self.HasDetonated then return end
		self.HasDetonated = true
		self:StopHum()

		hitPos = hitPos or self:GetPos()
		hitNormal = hitNormal or Vector(0, 0, 1)
		local owner = IsValid(self.FireOwner) and self.FireOwner or (IsValid(self:GetOwner()) and self:GetOwner() or self)
		local inflictor = IsValid(self.FireInflictor) and self.FireInflictor or self

		self:EmitSound("weapons/physcannon/energy_disintegrate4.wav", 98, math.random(96, 110), 1.0)
		self:EmitSound("weapons/ar2/ar2_altfire.wav", 90, 82, 0.85)
		util.ScreenShake(hitPos, 8, 6, 0.65, 520)

		local ed = EffectData()
		ed:SetOrigin(hitPos)
		ed:SetNormal(hitNormal)
		ed:SetScale(2.0)
		ed:SetMagnitude(3)
		util.Effect("cball_explode", ed, true, true)
		util.Effect("AR2Explosion", ed, true, true)

		-- High-energy Combine Plasma-Incendiary shockwave
		for _, ent in ipairs(ents.FindInSphere(hitPos, 150)) do
			local isCorpse = IsValid(ent) and THE_THING.IsThingCorpseEntity and THE_THING.IsThingCorpseEntity(ent)
			if IsValid(ent) and ent ~= self and (ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or isCorpse or ent:GetClass() == "ent_thing_fuelcan" or ent:GetClass() == "ent_thing_dynamite_stick") then
				local center = ent:WorldSpaceCenter()
				local vis = util.TraceLine({
					start = hitPos + hitNormal * 6,
					endpos = center,
					filter = { self, ent },
					mask = MASK_SOLID_BRUSHONLY,
				})
				if not vis.Hit then
					if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
						ent:Detonate(owner)
					elseif isCorpse then
						THE_THING.BurnCorpseEntity(ent, 8.0)
					else
						local dist = hitPos:Distance(center)
						local falloff = math.Clamp(1 - (dist / 165), 0.35, 1.0)
						local isThing = THE_THING.IsThingMonster(ent) or THE_THING.IsInfected(ent)
						local isSelf = (ent == owner)
						local baseDmg = isSelf and 12 or (isThing and 58 or 28)
						local pushDir = (center - hitPos)
						if pushDir:LengthSqr() > 1 then pushDir:Normalize() else pushDir = Vector(0, 0, 1) end

						local dmg = DamageInfo()
						dmg:SetDamage(baseDmg * falloff)
						dmg:SetDamageType(bit.bor(DMG_BURN, DMG_PLASMA))
						dmg:SetAttacker(owner)
						dmg:SetInflictor(inflictor)
						dmg:SetDamagePosition(center)
						dmg:SetDamageForce(pushDir * 34000)
						ent:TakeDamageInfo(dmg)

						if ent.Ignite then
							ent:Ignite(isThing and 8.0 or (isSelf and 1.5 or 3.2))
						end
						if ent.loco and not isSelf then
							ent.loco:SetVelocity(pushDir * 380 * falloff + Vector(0, 0, 175))
						end
					end
				end
			end
		end

		-- Leave 2 scorching cyan-blue plasma fire patches
		for i = 1, 2 do
			local off = (i == 1) and vector_origin or Vector(math.Rand(-44, 44), math.Rand(-44, 44), 16)
			local tr = util.TraceLine({
				start = hitPos + hitNormal * 8 + off,
				endpos = hitPos + off - Vector(0, 0, 110),
				filter = self,
				mask = MASK_SOLID_BRUSHONLY,
			})
			local patch = ents.Create("ent_thing_fire_patch")
			if IsValid(patch) then
				patch:SetPos(tr.Hit and (tr.HitPos + tr.HitNormal * 4) or (hitPos + hitNormal * 4))
				patch:SetOwner(owner)
				patch.FireOwner = owner
				if patch.SetIsPlasma then patch:SetIsPlasma(true) end
				patch:Spawn()
				patch:Activate()
			end
		end

		self:Remove()
	end

	function ENT:PhysicsCollide(data, phys)
		if self.HasDetonated then return end
		local hitEnt = data.HitEntity
		local hitPos = data.HitPos or self:GetPos()
		local hitNorm = data.HitNormal and (-data.HitNormal) or Vector(0, 0, 1)

		-- Direct hit on a living target / Thing / corpse / explosive detonates immediately!
		local isWorld = (not IsValid(hitEnt)) or hitEnt:IsWorld() or hitEnt:GetClass() == "prop_static"
		if isWorld and self.Bounces < self.MaxBounces then
			self.Bounces = self.Bounces + 1
			local oldVel = data.OurOldVelocity or Vector(0, 0, 0)
			local spd = math.max(oldVel:Length(), 680)
			local refDir = (oldVel - 2 * oldVel:Dot(data.HitNormal) * data.HitNormal):GetNormalized()
			timer.Simple(0, function()
				if IsValid(self) and not self.HasDetonated then
					local p = self:GetPhysicsObject()
					if IsValid(p) then p:SetVelocity(refDir * spd) end
				end
			end)
			self:EmitSound("weapons/physcannon/energy_bounce1.wav", 88, math.random(106, 122), 0.95)
			local ed = EffectData()
			ed:SetOrigin(hitPos)
			ed:SetNormal(hitNorm)
			util.Effect("cball_bounce", ed, true, true)
			return
		end

		timer.Simple(0, function()
			if IsValid(self) and not self.HasDetonated then
				self:Detonate(hitPos, hitNorm)
			end
		end)
	end

	function ENT:Think()
		if CurTime() >= (self.DieTime or 0) then
			self:Detonate(self:GetPos(), Vector(0, 0, 1))
			return
		end
		self:NextThink(CurTime() + 0.08)
		return true
	end

	function ENT:OnRemove()
		self:StopHum()
	end
end

if CLIENT then
	local GLOW_MAT = Material("sprites/light_glow02_add")

	function ENT:Initialize()
		self.Emitter = ParticleEmitter(self:GetPos())
		self.NextTrail = 0
	end

	function ENT:Think()
		local pos = self:GetPos()
		local dl = DynamicLight(self:EntIndex())
		if dl then
			dl.pos = pos
			dl.r = 95
			dl.g = 210
			dl.b = 255
			dl.brightness = 3.2
			dl.Decay = 1000
			dl.Size = 250
			dl.DieTime = CurTime() + 0.12
		end

		if self.Emitter and CurTime() >= (self.NextTrail or 0) then
			self.NextTrail = CurTime() + 0.015
			self.Emitter:SetPos(pos)
			for i = 1, 2 do
				local p = self.Emitter:Add("particles/flamelet" .. math.random(1, 5), pos + VectorRand() * 3)
				if p then
					p:SetVelocity(VectorRand() * 48)
					p:SetDieTime(math.Rand(0.18, 0.34))
					p:SetStartAlpha(255)
					p:SetEndAlpha(0)
					p:SetStartSize(math.Rand(9, 15))
					p:SetEndSize(math.Rand(2, 5))
					p:SetRoll(math.Rand(-180, 180))
					if i == 1 then
						p:SetColor(115, 225, 255)
					else
						p:SetColor(255, 195, 90)
					end
				end
			end
			if math.Rand(0, 1) < 0.65 then
				local sp = self.Emitter:Add("effects/spark", pos + VectorRand() * 5)
				if sp then
					sp:SetVelocity(VectorRand() * 95)
					sp:SetDieTime(math.Rand(0.14, 0.28))
					sp:SetStartAlpha(255)
					sp:SetEndAlpha(0)
					sp:SetStartSize(2.5)
					sp:SetEndSize(0.5)
					sp:SetStartLength(10)
					sp:SetEndLength(2)
					sp:SetColor(175, 240, 255)
				end
			end
		end
	end

	function ENT:Draw()
		local pos = self:GetPos()
		local pulse = 1.0 + math.sin(CurTime() * 36) * 0.16
		render.SetMaterial(GLOW_MAT)
		render.DrawSprite(pos, 48 * pulse, 48 * pulse, Color(85, 200, 255, 225))
		render.DrawSprite(pos, 26 * pulse, 26 * pulse, Color(255, 220, 130, 235))
		render.DrawSprite(pos, 15 * pulse, 15 * pulse, Color(245, 252, 255, 255))
	end

	function ENT:OnRemove()
		if self.Emitter then
			self.Emitter:Finish()
			self.Emitter = nil
		end
	end
end
