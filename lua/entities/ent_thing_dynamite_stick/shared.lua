AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Dynamite Stick"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "IsLit")
	self:NetworkVar("Float", 0, "DetonateAt")
	self:NetworkVar("Float", 1, "FuseTotal")
end

if SERVER then
	function ENT:Initialize()
		local mdl = "models/the_thing/w_thing_dynamite.mdl"
		if util.IsValidModel(mdl) then
			self:SetModel(mdl)
			self:SetColor(Color(255, 255, 255))
		else
			self:SetModel("models/props_junk/PopCan01a.mdl")
			self:SetModelScale(1.45, 0)
			self:SetColor(Color(195, 32, 26))
			self:SetMaterial("models/props_pipes/pipeset_metal")
		end
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)
		self.HasExploded = false

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetMass(2.0)
			phys:Wake()
		end
	end

	function ENT:LightFuse(duration, lighter, totalDuration)
		if self:GetIsLit() or self.HasExploded then return end
		local dur = duration or 3.8
		self:SetIsLit(true)
		self:SetDetonateAt(CurTime() + dur)
		self:SetFuseTotal(totalDuration or dur)
		if IsValid(lighter) then self.ThrowOwner = lighter end
		self:EmitSound("ambient/fire/mtov_flame2.wav", 78, math.random(108, 126), 0.9)
	end

	function ENT:Detonate(attackerOverride)
		if self.HasExploded then return end
		self.HasExploded = true

		local pos = self:GetPos()
		local owner = IsValid(attackerOverride) and attackerOverride or (IsValid(self.ThrowOwner) and self.ThrowOwner or self)
		self:EmitSound("weapons/explode" .. math.random(3, 5) .. ".wav", 105, math.random(92, 108), 1.0)
		THE_THING.CreateThingExplosion(pos, 290, 185, owner, self, 2)
		self:Remove()
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end
		if not self:GetIsLit() then
			self:LightFuse(3.8, activator)
		end
	end

	function ENT:OnTakeDamage(dmginfo)
		if self.HasExploded then return end
		local isFireOrBlast = dmginfo:IsDamageType(DMG_BURN)
			or dmginfo:IsDamageType(DMG_SLOWBURN)
			or dmginfo:IsDamageType(DMG_BLAST)
			or dmginfo:IsDamageType(DMG_BLAST_SURFACE)
			or dmginfo:IsDamageType(DMG_PLASMA)
		if isFireOrBlast or dmginfo:GetDamage() >= 8 then
			self:Detonate(dmginfo:GetAttacker())
		end
	end

	function ENT:StartTouch(ent)
		if self.HasExploded or not IsValid(ent) then return end
		if ent:IsOnFire() or ent:GetClass() == "ent_thing_fire_patch" or ent:GetClass() == "entityflame" or ent:GetClass() == "env_fire" then
			self:Detonate(ent.FireOwner or self.ThrowOwner)
		end
	end

	function ENT:Think()
		if self.HasExploded then return end

		if self:GetIsLit() then
			if CurTime() >= self:GetDetonateAt() then
				self:Detonate()
				return
			end
			if CurTime() >= (self.NextSizzle or 0) then
				self.NextSizzle = CurTime() + 0.35
				self:EmitSound("ambient/energy/spark" .. math.random(1, 3) .. ".wav", 68, math.random(120, 145), 0.55)
			end
		else
			-- Unlit dynamite detonates immediately on contact with fire patches, flames, or burning entities!
			if self:IsOnFire() then
				self:Detonate()
				return
			end
			for _, ent in ipairs(ents.FindInSphere(self:GetPos(), 64)) do
				if IsValid(ent) and ent ~= self then
					local cls = ent:GetClass()
					if ent:IsOnFire() or cls == "ent_thing_fire_patch" or cls == "entityflame" or cls == "env_fire" then
						self:Detonate(ent.FireOwner or self.ThrowOwner)
						return
					end
				end
			end
		end

		self:NextThink(CurTime() + 0.1)
		return true
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
		if self:GetIsLit() and THE_THING and THE_THING.DrawDynamiteFuseFire and THE_THING.GetLocalBonePoint and THE_THING.GetDynamiteFusePoint then
			local total = math.max(0.5, self:GetFuseTotal())
			local frac = math.Clamp(1 - (self:GetDetonateAt() - CurTime()) / total, 0, 1)
			local fusePos = THE_THING.GetLocalBonePoint(self, 0, THE_THING.GetDynamiteFusePoint(frac))
			THE_THING.DrawDynamiteFuseFire(fusePos, 1.15, self:EntIndex(), true, self)
		end
	end
end
