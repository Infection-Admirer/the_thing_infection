AddCSLuaFile()
ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Combine Flameteam"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false
if SERVER then
	function ENT:Initialize()
		self:SetModel("models/Combine_Super_Soldier.mdl")
		self:SetNoDraw(true)
		local pos, ang = self:GetPos(), self:GetAngles()
		timer.Simple(0, function()
			if not IsValid(self) then return end
			local npc = THE_THING.SpawnSpecialistNPC and THE_THING.SpawnSpecialistNPC("combine_flameteam", pos, ang) or nil
			if IsValid(npc) and THE_THING.TransferUndoOwnership then THE_THING.TransferUndoOwnership(self, npc) end
			self:Remove()
		end)
	end
end
