AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Outpost Ammo Box"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

ENT.AmmoBundle = {}
ENT.BoxModel = "models/Items/BoxMRounds.mdl"
ENT.BoxColor = Color(255, 255, 255)
ENT.BoxLabel = "Ammo"

if SERVER then
	function ENT:Initialize()
		self:SetModel(self.BoxModel or "models/Items/BoxMRounds.mdl")
		self:SetColor(self.BoxColor or Color(255, 255, 255))
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)
		self:SetTrigger(true)
		self.PickedUp = false
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:Wake() end
	end

	function ENT:GiveBundle(ply)
		if self.PickedUp or not IsValid(ply) or not ply:IsPlayer() or not ply:Alive() then return end
		local total = 0
		for ammoName, amt in pairs(self.AmmoBundle or {}) do
			total = total + (THE_THING.GiveCustomAmmo(ply, ammoName, amt) or 0)
		end
		if total > 0 then
			self.PickedUp = true
			ply:EmitSound("items/ammo_pickup.wav", 78, math.random(96, 108), 0.9)
			ply:ChatPrint(string.format("[AMMO] Picked up %s bundle.", self.BoxLabel))
			self:Remove()
		end
	end

	function ENT:Use(activator) self:GiveBundle(activator) end
	function ENT:StartTouch(ent) self:GiveBundle(ent) end
end
