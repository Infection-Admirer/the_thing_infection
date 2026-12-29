AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Outpost Universal Ammo Crate"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/Items/ammocrate_smg1.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)
		self.NextUse = 0
		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:Wake() end
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() or not activator:Alive() then return end
		if CurTime() < (self.NextUse or 0) then return end
		self.NextUse = CurTime() + 0.65

		local given, label = THE_THING.RefillActiveWeaponAmmo(activator)
		if given and given > 0 then
			self:EmitSound("items/ammo_pickup.wav", 80, math.random(95, 108), 0.95)
			activator:ChatPrint(string.format("[AMMO CRATE] +%d %s", given, label))
		else
			self:EmitSound("buttons/button10.wav", 68, 95, 0.65)
			activator:ChatPrint(label ~= "" and ("[AMMO CRATE] " .. label .. " is already full.") or "[AMMO CRATE] Equip an Outpost 31 weapon to refill its active ammo type.")
		end
	end
end
