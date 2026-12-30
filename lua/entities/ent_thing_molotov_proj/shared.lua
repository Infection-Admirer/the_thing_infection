AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Molotov Cocktail Projectile"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

if SERVER then
	function ENT:Initialize()
		local mdl = "models/the_thing/w_thing_molotov.mdl"
		if not util.IsValidModel(mdl) then mdl = "models/props_junk/glassbottle01a.mdl" end
		self:SetModel(mdl)
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetColor(Color(255, 255, 255))
		self:Ignite(8)
		self.HasShattered = false
		self.SpawnTime = CurTime()

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetMass(1.5)
			phys:Wake()
		end
	end

	function ENT:Shatter(hitPos)
		if self.HasShattered then return end
		self.HasShattered = true

		local pos = hitPos or self:GetPos()
		local owner = IsValid(self.ThrowOwner) and self.ThrowOwner or self

		self:EmitSound("physics/glass/glass_bottle_break1.wav", 92, math.random(92, 108), 1.0)
		self:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 96, math.random(88, 105), 1.0)

		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetScale(1.2)
		util.Effect("ManhackSparks", ed, true, true)

		-- Immediate splash burn & ignition + trigger unlit dynamite/fuel in splash!
		for _, ent in ipairs(ents.FindInSphere(pos, 175)) do
			if IsValid(ent) and ent ~= self then
				if ent:GetClass() == "ent_thing_dynamite_stick" and ent.Detonate and not ent.HasExploded then
					ent:Detonate(owner)
				elseif THE_THING.IsThingCorpseEntity and THE_THING.IsThingCorpseEntity(ent) then
					THE_THING.BurnCorpseEntity(ent, 6)
				elseif ent:IsNPC() or ent:IsPlayer() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "ent_thing_fuelcan" then
					local skipSelfNPC = ent:IsNPC() and (ent == owner or (ent.ThingSpecialistRole == "combine_flameteam" and IsValid(owner) and owner.ThingSpecialistRole == "combine_flameteam"))
					if not skipSelfNPC then
						local dmg = DamageInfo()
						dmg:SetDamage(38)
						dmg:SetDamageType(DMG_BURN)
						dmg:SetAttacker(owner)
						dmg:SetInflictor(self)
						dmg:SetDamagePosition(ent:WorldSpaceCenter())
						ent:TakeDamageInfo(dmg)
						if ent.Ignite and not ent:IsOnFire() then
							ent:Ignite(6)
						end
					end
				end
			end
		end

		-- Spawn 5 spreading napalm fire patches around impact
		local offsets = {
			Vector(0, 0, 0),
			Vector(48, 0, 0),
			Vector(-48, 0, 0),
			Vector(0, 48, 0),
			Vector(0, -48, 0),
		}
		for _, off in ipairs(offsets) do
			local tr = util.TraceLine({
				start = pos + off + Vector(0, 0, 26),
				endpos = pos + off - Vector(0, 0, 128),
				filter = self,
				mask = MASK_SOLID_BRUSHONLY,
			})
			if tr.Hit then
				local patch = ents.Create("ent_thing_fire_patch")
				if IsValid(patch) then
					patch:SetPos(tr.HitPos + Vector(0, 0, 2))
					patch.FireOwner = owner
					patch:Spawn()
				end
			end
		end

		self:Remove()
	end

	function ENT:PhysicsCollide(data, phys)
		if data.Speed > 80 or (CurTime() - (self.SpawnTime or 0)) > 0.25 then
			self:Shatter(data.HitPos)
		end
	end

	function ENT:Think()
		if CurTime() - (self.SpawnTime or 0) > 6 then
			self:Shatter(self:GetPos())
		end
	end
end

if CLIENT then
	function ENT:Draw()
		if not self._HidStaticFlame and THE_THING and THE_THING.HideStaticFlameSubMat then
			THE_THING.HideStaticFlameSubMat(self)
			self._HidStaticFlame = true
		end
		self:DrawModel()
		if THE_THING and THE_THING.DrawMolotovFire and THE_THING.GetLocalBonePoint then
			local wickPos = THE_THING.GetLocalBonePoint(self, 0, Vector(1.8, 0.4, 8.7))
			THE_THING.DrawMolotovFire(wickPos, 1.25, self:EntIndex(), -self:GetVelocity() * 0.006, true, self)
		end
	end
end
