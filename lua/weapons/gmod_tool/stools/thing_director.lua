-- The Thing: Outpost 31 Infection
-- Sandbox Toolgun: Infection Director

TOOL.Category = "The Thing"
TOOL.Name = "#tool.thing_director.name"

if CLIENT then
	language.Add("tool.thing_director.name", "Infection Director")
	language.Add("tool.thing_director.desc", "Secretly infect, force-reveal, cure, or bio-scan NPCs and players.")
	language.Add("tool.thing_director.0", "LMB: Infect | RMB: Erupt (Shift+RMB: Cure) | Reload: Bio-Scan (Shift+Reload: Swap NPC Faction)")
end

function TOOL:LeftClick(trace)
	local target = trace.Entity
	if not IsValid(target) then return false end
	if CLIENT then return true end

	local ply = self:GetOwner()
	if target:IsNPC() or target:GetClass() == "npc_thing_husky" then
		if THE_THING.IsInfected(target) then
			ply:ChatPrint("[DIRECTOR] " .. THE_THING.GetSubjectName(target) .. " is already infected.")
			return true
		end
		if THE_THING.InfectNPC(target, ply, true) then
			ply:ChatPrint("[DIRECTOR] Secretly infected " .. THE_THING.GetSubjectName(target) .. " (Disguised Imitation).")
			return true
		else
			ply:ChatPrint("[DIRECTOR] Cannot infect this NPC class (" .. target:GetClass() .. ").")
			return false
		end
	elseif target:IsPlayer() then
		if THE_THING.InfectPlayer(target, ply, false) then
			ply:ChatPrint("[DIRECTOR] Secretly infected player " .. target:Nick() .. ".")
			return true
		end
	end

	return false
end

function TOOL:RightClick(trace)
	local target = trace.Entity
	if not IsValid(target) then return false end
	if CLIENT then return true end

	local ply = self:GetOwner()
	local cureMode = ply:KeyDown(IN_SPEED)

	if cureMode then
		if THE_THING.CureEntity(target) then
			ply:ChatPrint("[DIRECTOR] Cured " .. THE_THING.GetSubjectName(target) .. ".")
			return true
		else
			ply:ChatPrint("[DIRECTOR] Target was not infected.")
			return false
		end
	else
		if target:GetClass() == "npc_thing_dog" and target.TriggerEruption then
			target:TriggerEruption(ply)
			ply:ChatPrint("[DIRECTOR] Forced Kennel/Dog-Thing eruption!")
			return true
		end

		if (target:IsNPC() or target:GetClass() == "npc_thing_husky") and THE_THING.InfectedNPCs[target] then
			THE_THING.EruptEntity(target, ply)
			ply:ChatPrint("[DIRECTOR] Forced violent Thing eruption!")
			return true
		end

		ply:ChatPrint("[DIRECTOR] Target is not a disguised Imitation (Hold Shift+RMB to cure players).")
		return false
	end
end

function TOOL:Reload(trace)
	local target = trace.Entity
	if not IsValid(target) then return false end
	if CLIENT then return true end

	local ply = self:GetOwner()
	local name = THE_THING.GetSubjectName(target)

	-- Shift+Reload swaps any humanoid NPC between Resistance & Combine sides!
	if ply:KeyDown(IN_SPEED) and target:IsNPC() and target:Health() > 0 and not THE_THING.IsThingMonster(target) then
		local isCombine = (target:GetClass() == "npc_combine_s" or target:GetClass() == "npc_metropolice")
		local newClass = isCombine and "npc_citizen" or "npc_combine_s"
		local swap = ents.Create(newClass)
		if IsValid(swap) then
			swap:SetPos(target:GetPos())
			swap:SetAngles(target:GetAngles())
			if isCombine then
				swap:SetKeyValue("citizentype", "3")
				swap:SetKeyValue("additionalequipment", "weapon_smg1")
			else
				swap:SetKeyValue("additionalequipment", "weapon_ar2")
			end
			swap:Spawn()
			swap:Activate()
			if THE_THING.IsInfected(target) then
				THE_THING.InfectNPC(swap, ply, true, name)
			end
			if THE_THING.TransferUndoOwnership then
				THE_THING.TransferUndoOwnership(target, swap)
			end
			target:Remove()
			ply:ChatPrint(string.format("[DIRECTOR] Swapped %s to %s faction!", name, isCombine and "RESISTANCE" or "COMBINE"))
			return true
		end
	end

	if THE_THING.IsThingMonster(target) then
		local bio = target.GetBiomass and target:GetBiomass() or 0
		ply:ChatPrint(string.format("[BIO-SCAN] %s | Active Thing (%s) | Biomass: %d | HP: %d/%d", name, target:GetClass(), bio, target:Health(), target:GetMaxHealth()))
	elseif THE_THING.IsInfected(target) then
		local rec = THE_THING.GetInfectionData(target)
		local bio = rec and (rec.biomass or 0) or 0
		ply:ChatPrint(string.format("[BIO-SCAN] %s | INFECTED (Disguised Imitation) | Biomass: %d", name, bio))
	elseif target:IsNPC() or target:IsPlayer() then
		ply:ChatPrint(string.format("[BIO-SCAN] %s | CLEAN (Uninfected Human)", name))
	else
		return false
	end

	return true
end

function TOOL.BuildCPanel(panel)
	panel:Help("Use the Infection Director Toolgun to orchestrate Outpost 31 scenarios in Sandbox:")
	panel:Help("• Left-Click: Secretly turn a humanoid NPC or Player into a disguised Thing Imitation.")
	panel:Help("• Right-Click: Force a hidden Imitation (or docile Dog-Thing) to violently erupt.")
	panel:Help("• Shift + Right-Click: Cure an infected NPC or Player.")
	panel:Help("• Reload: Bio-Scan any NPC or Player to inspect infection status and biomass.")
	panel:CheckBox("Admin Infection ESP Overlay", "thing_cl_admin_esp")
	panel:CheckBox("Aggressive Outbreak Mode (Skip Stealth)", "thing_aggressive_mode")
end
