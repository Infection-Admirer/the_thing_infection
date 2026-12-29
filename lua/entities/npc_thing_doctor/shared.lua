AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Outpost Doctor"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false -- Registered via list.Set("NPC", "npc_thing_doctor", ...)

if SERVER then
	function ENT:Initialize()
		local npc = THE_THING.SpawnSpecialistNPC and THE_THING.SpawnSpecialistNPC("doctor", self:GetPos(), self:GetAngles()) or nil
		if IsValid(npc) and THE_THING.TransferUndoOwnership then
			THE_THING.TransferUndoOwnership(self, npc)
		end
		self:Remove()
	end
end
