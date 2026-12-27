AddCSLuaFile()

-- Spawnmenu preset entity: immediately spawns a native Citizen pre-infected as a Disguised Imitation NPC
ENT.Type = "point"
ENT.Base = "base_point"
ENT.PrintName = "Disguised Imitation (Stealth)"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

if SERVER then
	function ENT:Initialize()
		local pos = self:GetPos()
		local ang = self:GetAngles()

		timer.Simple(0, function()
			if not IsValid(self) then return end

			local npc = ents.Create("npc_citizen")
			if IsValid(npc) then
				-- Explicitly snap spawn position to the exact floor surface
				local tr = util.TraceHull({
					start = pos + Vector(0, 0, 24),
					endpos = pos - Vector(0, 0, 512),
					mins = Vector(-16, -16, 0),
					maxs = Vector(16, 16, 72),
					filter = self,
					mask = MASK_NPCSOLID_BRUSHONLY,
				})
				local spawnPos = tr.Hit and tr.HitPos or pos

				local mdl = THE_THING.RandomFrom(THE_THING.Config.Models.ImitationPresets)
				npc:SetPos(spawnPos)
				npc:SetAngles(Angle(0, ang.y, 0))
				npc:SetKeyValue("citizentype", "4") -- Unique: honors custom model cleanly
				npc:SetKeyValue("spawnflags", "4") -- SF_NPC_FALL_TO_GROUND
				if mdl and util.IsValidModel(mdl) then
					npc:SetKeyValue("model", mdl)
				end
				npc:Spawn()
				npc:Activate()
				npc:DropToFloor()
				if npc.SetSchedule then
					npc:SetSchedule(SCHED_IDLE_WANDER)
				end

				-- Quietly register as a disguised Imitation NPC & transfer Sandbox Undo (Z) ownership!
				THE_THING.InfectNPC(npc, nil, true)
				if THE_THING.TransferUndoOwnership then
					THE_THING.TransferUndoOwnership(self, npc)
				end
			end

			self:Remove()
		end)
	end
end
