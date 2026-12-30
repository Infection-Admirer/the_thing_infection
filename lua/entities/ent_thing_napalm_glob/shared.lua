AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Sticky Napalm Glob"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/spitball_medium.mdl")
		self:SetMaterial("models/flesh")
		self:SetColor(Color(255, 130, 30))
		self:SetModelScale(1.15, 0)
		self:PhysicsInitSphere(7, "flesh")
		self:SetCollisionBounds(Vector(-7, -7, -7), Vector(7, 7, 7))
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetCollisionGroup(COLLISION_GROUP_PROJECTILE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
			phys:SetMass(3)
			phys:EnableGravity(true)
			phys:EnableDrag(false)
			phys:SetBuoyancyRatio(0)
		end

		self.DieTime = CurTime() + 5.0
		self.HasDetonated = false
		self:Ignite(5, 0)
	end

	function ENT:Detonate(hitPos, hitNormal)
		if self.HasDetonated then return end
		self.HasDetonated = true

		hitPos = hitPos or self:GetPos()
		hitNormal = hitNormal or Vector(0, 0, 1)
		local owner = IsValid(self.FireOwner) and self.FireOwner or (IsValid(self:GetOwner()) and self:GetOwner() or self)
		local inflictor = IsValid(self.FireInflictor) and self.FireInflictor or self

		self:EmitSound(THE_THING.Config.Sounds.FlameIgnite or "ambient/fire/ignite.wav", 96, math.random(84, 98), 1.0)
		self:EmitSound("ambient/fire/gascan_ignite1.wav", 92, math.random(92, 108), 0.95)
		util.ScreenShake(hitPos, 6, 5, 0.55, 420)

		local ed = EffectData()
		ed:SetOrigin(hitPos)
		ed:SetNormal(hitNormal)
		ed:SetScale(1.1)
		util.Effect("HelicopterMegaBomb", ed, true, true)

		-- Roaring napalm splash damage, knockback & guaranteed Thing reveal/ignition
		for _, ent in ipairs(ents.FindInSphere(hitPos, 155)) do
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
						THE_THING.BurnCorpseEntity(ent, 7.5)
					else
						local dist = hitPos:Distance(center)
						local falloff = math.Clamp(1 - (dist / 170), 0.35, 1.0)
						local isThing = THE_THING.IsThingMonster(ent) or THE_THING.IsInfected(ent)
						local isSelf = (ent == owner)
						local baseDmg = isSelf and 10 or (isThing and 42 or 20)
						local pushDir = (center - hitPos)
						if pushDir:LengthSqr() > 1 then pushDir:Normalize() else pushDir = Vector(0, 0, 1) end

						local dmg = DamageInfo()
						dmg:SetDamage(baseDmg * falloff)
						dmg:SetDamageType(DMG_BURN)
						dmg:SetAttacker(owner)
						dmg:SetInflictor(inflictor)
						dmg:SetDamagePosition(center)
						dmg:SetDamageForce(pushDir * 28000)
						ent:TakeDamageInfo(dmg)

						if ent.Ignite then
							ent:Ignite(isThing and 7.5 or (isSelf and 1.5 or 3.0))
						end
						if ent.loco and not isSelf then
							ent.loco:SetVelocity(pushDir * 340 * falloff + Vector(0, 0, 150))
						end
					end
				end
			end
		end

		-- Scatter 3 clinging sticky napalm pools around impact
		for i = 1, 3 do
			local off = (i == 1) and vector_origin or Vector(math.Rand(-54, 54), math.Rand(-54, 54), 18)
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
				if patch.SetIsPlasma then patch:SetIsPlasma(false) end
				patch:Spawn()
				patch:Activate()
			end
		end

		self:Remove()
	end

	function ENT:PhysicsCollide(data, phys)
		if self.HasDetonated then return end
		local hitPos = data.HitPos or self:GetPos()
		local hitNorm = data.HitNormal and (-data.HitNormal) or Vector(0, 0, 1)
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
			dl.r = 255
			dl.g = 135
			dl.b = 30
			dl.brightness = 2.6
			dl.Decay = 900
			dl.Size = 210
			dl.DieTime = CurTime() + 0.12
		end

		if self.Emitter and CurTime() >= (self.NextTrail or 0) then
			self.NextTrail = CurTime() + 0.018
			self.Emitter:SetPos(pos)
			for i = 1, 2 do
				local p = self.Emitter:Add("particles/flamelet" .. math.random(1, 5), pos + VectorRand() * 4)
				if p then
					p:SetVelocity(VectorRand() * 35 + Vector(0, 0, 35))
					p:SetDieTime(math.Rand(0.22, 0.42))
					p:SetStartAlpha(245)
					p:SetEndAlpha(0)
					p:SetStartSize(math.Rand(10, 16))
					p:SetEndSize(math.Rand(3, 6))
					p:SetRoll(math.Rand(-180, 180))
					p:SetColor(255, math.random(120, 200), 30)
				end
			end
			if math.Rand(0, 1) < 0.55 then
				local sm = self.Emitter:Add("particle/smokesprites_000" .. math.random(1, 9), pos)
				if sm then
					sm:SetVelocity(VectorRand() * 18 + Vector(0, 0, 48))
					sm:SetDieTime(math.Rand(0.45, 0.75))
					sm:SetStartAlpha(105)
					sm:SetEndAlpha(0)
					sm:SetStartSize(7)
					sm:SetEndSize(22)
					sm:SetColor(28, 24, 22)
				end
			end
		end
	end

	function ENT:Draw()
		local pos = self:GetPos()
		render.SetMaterial(GLOW_MAT)
		render.DrawSprite(pos, 34, 34, Color(255, 145, 35, 240))
		render.DrawSprite(pos, 18, 18, Color(255, 235, 160, 255))
	end

	function ENT:OnRemove()
		if self.Emitter then
			self.Emitter:Finish()
			self.Emitter = nil
		end
	end
end
