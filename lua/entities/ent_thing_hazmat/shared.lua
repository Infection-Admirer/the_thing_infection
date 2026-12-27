AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "HL2 Hazmat Suit"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

if SERVER then
	function ENT:Initialize()
		local mdl = "models/Items/hevsuit.mdl"
		if not util.IsValidModel(mdl) then
			mdl = "models/props_c17/SuitCase001a.mdl"
		end
		self:SetModel(mdl)
		-- models/Items/hevsuit.mdl has no .phy mesh, so initialize an explicit physics box so +E Use traces, physgun, and NPC touch all work reliably!
		local mins, maxs = Vector(-14, -14, 0), Vector(14, 14, 66)
		self:PhysicsInitBox(mins, maxs)
		self:SetCollisionBounds(mins, maxs)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_BBOX)
		self:SetTrigger(true)
		self:SetColor(Color(242, 198, 48))
		self:SetUseType(SIMPLE_USE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:SetMass(24)
			phys:Wake()
		end
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end
		if THE_THING.HasHazmat(activator) then
			activator:ChatPrint("[HAZMAT] You are already wearing a Hazmat Suit (use 'thing_drop_hazmat' to take it off).")
			return
		end
		if THE_THING.EquipHazmat(activator, false) then
			self:Remove()
		end
	end

	-- Allow uninfected human NPCs bumped into or approaching a spare Hazmat Suit to equip it!
	function ENT:StartTouch(ent)
		if not IsValid(ent) or not ent:IsNPC() then return end
		if THE_THING.HasHazmat(ent) then return end
		if not THE_THING.CanInfectNPC(ent) then return end
		if ent:GetClass() == "npc_thing_husky" then return end
		local isCombine = (ent:GetClass() == "npc_combine_s" or ent:GetClass() == "npc_metropolice")
		if THE_THING.EquipHazmat(ent, isCombine) then
			self:Remove()
		end
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
		local ply = LocalPlayer()
		if IsValid(ply) and ply:GetPos():DistToSqr(self:GetPos()) < (220 * 220) then
			local pos = (self:GetPos() + Vector(0, 0, 52)):ToScreen()
			if pos.visible then
				cam.Start2D()
					draw.SimpleTextOutlined("[+E] HL2 HAZMAT SUIT", "DermaDefaultBold", pos.x, pos.y, Color(255, 215, 75), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
				cam.End2D()
			end
		end
	end
end
