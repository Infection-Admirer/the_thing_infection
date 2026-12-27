AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Napalm Fuel Canister"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

if SERVER then
	function ENT:Initialize()
		self:SetModel(THE_THING.Config.Models.FuelCan)
		self:SetColor(Color(230, 85, 45))
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		self.FuelHP = 25
		self.Detonated = false

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
		end
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end

		local wep = activator:GetWeapon("weapon_thing_flamethrower")
		if IsValid(wep) then
			if self.Detonated then return end
			self.Detonated = true
			local curReserve = activator:GetAmmoCount(wep:GetPrimaryAmmoType())
			activator:SetAmmo(math.min(curReserve + 100, 300), wep:GetPrimaryAmmoType())
			wep:SetClip1(wep:GetMaxClip1())
			activator:EmitSound("items/ammo_pickup.wav", 75, 95)
			activator:ChatPrint("[OUTPOST 31] M2 Flamethrower refueled (+100 Napalm).")
			self:Remove()
		else
			activator:ChatPrint("[OUTPOST 31] Equip the M2 Flamethrower to refuel, or shoot this canister to detonate!")
		end
	end

	function ENT:Detonate(attacker)
		if self.Detonated then return end
		self.Detonated = true

		local pos = self:GetPos()
		local owner = IsValid(attacker) and attacker or self

		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetScale(1.6)
		util.Effect("Explosion", ed, true, true)

		self:EmitSound("weapons/explode3.wav", 105, math.random(92, 108), 1.0)
		util.BlastDamage(self, owner, pos, 210, 110)
		util.ScreenShake(pos, 10, 6, 1.1, 650)

		-- Ignite everything in blast radius (including dormant Thing corpses!)
		for _, ent in ipairs(ents.FindInSphere(pos, 220)) do
			if IsValid(ent) and (ent:IsNPC() or THE_THING.IsThingMonster(ent) or ent:GetClass() == "prop_ragdoll" or (ent:IsPlayer() and ent:GetPos():Distance(pos) < 130)) then
				ent:Ignite(6)
			end
		end

		-- Scatter lingering napalm fire patches
		for i = 1, 5 do
			local offset = Vector(math.Rand(-95, 95), math.Rand(-95, 95), 16)
			local tr = util.TraceLine({
				start = pos + offset,
				endpos = pos + offset - Vector(0, 0, 140),
				filter = self,
				mask = MASK_SOLID_BRUSHONLY,
			})
			local patch = ents.Create("ent_thing_fire_patch")
			if IsValid(patch) then
				patch:SetPos(tr.Hit and (tr.HitPos + Vector(0, 0, 2)) or (pos + offset))
				patch:SetOwner(owner)
				patch.FireOwner = owner
				patch:Spawn()
				patch:Activate()
			end
		end

		self:Remove()
	end

	function ENT:OnTakeDamage(dmginfo)
		if self.Detonated then return end
		self.FuelHP = self.FuelHP - dmginfo:GetDamage()
		if self.FuelHP <= 0 or dmginfo:IsDamageType(DMG_BURN) or dmginfo:IsExplosionDamage() then
			self:Detonate(dmginfo:GetAttacker())
		end
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
	end
end
