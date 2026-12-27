AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Planted Remote Dynamite"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

if SERVER then
	function ENT:Initialize()
		local mdl = "models/the_thing/ent_thing_dynamite_c4.mdl"
		if util.IsValidModel(mdl) then
			self:SetModel(mdl)
			self:SetColor(Color(255, 255, 255))
		else
			self:SetModel("models/weapons/w_slam.mdl")
			self:SetColor(Color(205, 52, 42))
		end
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)
		self.HasExploded = false
		self.ArmedAt = CurTime()
		self:EmitSound("weapons/c4/c4_plant.wav", 75, 100, 0.9)
	end

	function ENT:Detonate(attackerOverride)
		if self.HasExploded then return end
		self.HasExploded = true

		local pos = self:GetPos()
		local owner = IsValid(attackerOverride) and attackerOverride or (IsValid(self.ChargeOwner) and self.ChargeOwner or self)
		self:EmitSound("weapons/explode" .. math.random(3, 5) .. ".wav", 108, math.random(88, 102), 1.0)
		THE_THING.CreateThingExplosion(pos, 330, 220, owner, self, 3)
		self:Remove()
	end

	function ENT:OnTakeDamage(dmginfo)
		if self.HasExploded then return end
		if dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BURN) or dmginfo:GetDamage() >= 15 then
			self:Detonate(dmginfo:GetAttacker())
		end
	end
end

if CLIENT then
	local GLOW_MAT = Material("sprites/glow04_noz")
	function ENT:Draw()
		self:DrawModel()
		if math.floor(CurTime() * 3) % 2 == 0 then
			render.SetMaterial(GLOW_MAT)
			render.DrawSprite(self:GetPos() + self:GetUp() * 3, 9, 9, Color(255, 45, 35, 230))
		end
	end
end
