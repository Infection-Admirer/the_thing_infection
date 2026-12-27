AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Thing-Counter Computer"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

ENT.ScanCooldown = 12.0

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "EstimatedCount")
	self:NetworkVar("Bool", 0, "HasScanned")
	self:NetworkVar("Bool", 1, "IsPowered")
	self:NetworkVar("Float", 0, "LastScanTime")
	self:NetworkVar("Float", 1, "CooldownUntil")
end

if SERVER then
	function ENT:IsStationPowered()
		if string.lower(game.GetMap() or "") ~= "gm_outpost31" then
			return true
		end
		if THE_THING.CVars and THE_THING.CVars.OutpostSpecialFeatures and not THE_THING.CVars.OutpostSpecialFeatures:GetBool() then
			return true
		end
		return THE_THING.OutpostPowerOn ~= false
	end

	function ENT:SetPowerOnline(online)
		online = online == true
		if self:GetIsPowered() == online then return end
		self:SetIsPowered(online)
		if not online then
			self:SetHasScanned(false)
			self:SetCooldownUntil(0)
			self:EmitSound("ambient/energy/powerdown2.wav", 68, 95, 0.7)
		else
			self:EmitSound("buttons/blip1.wav", 68, 92, 0.7)
		end
	end

	function ENT:Initialize()
		self:SetModel("models/props_lab/monitor02.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
		end
		self:SetEstimatedCount(0)
		self:SetHasScanned(false)
		self:SetIsPowered(self:IsStationPowered())
		self:SetLastScanTime(0)
		self:SetCooldownUntil(0)
		self.NextUse = 0
		self.NextBeep = 0
	end

	function ENT:CountTotalThings()
		local total = 0
		for cls, _ in pairs(THE_THING.Config.ThingClasses) do
			for _, t in ipairs(ents.FindByClass(cls)) do
				if IsValid(t) and t:Health() > 0 then total = total + 1 end
			end
		end
		if THE_THING.InfectedNPCs then
			for ent, _ in pairs(THE_THING.InfectedNPCs) do
				if IsValid(ent) then total = total + 1 end
			end
		end
		if THE_THING.InfectedPlayers then
			for ply, _ in pairs(THE_THING.InfectedPlayers) do
				if IsValid(ply) and ply:Alive() then total = total + 1 end
			end
		end
		if THE_THING.DelayedInfections then
			for ent, _ in pairs(THE_THING.DelayedInfections) do
				if IsValid(ent) then total = total + 1 end
			end
		end
		return total
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end

		if not self:GetIsPowered() then
			if CurTime() < (self.NextBeep or 0) then return end
			self.NextBeep = CurTime() + 0.8
			self:EmitSound("buttons/button10.wav", 70, 82, 0.75)
			if THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(activator, "[BIO-SCANNER] OFFLINE — Restore Outpost 31 Main Generator power!", Color(255, 95, 75))
			end
			return
		end

		local rem = self:GetCooldownUntil() - CurTime()
		if rem > 0 then
			if CurTime() < (self.NextBeep or 0) then return end
			self.NextBeep = CurTime() + 0.7
			self:EmitSound("buttons/button2.wav", 68, 95, 0.7)
			return
		end

		if CurTime() < (self.NextUse or 0) then return end
		self.NextUse = CurTime() + 1.4

		self:EmitSound("buttons/blip1.wav", 74, 118, 0.85)
		timer.Simple(0.28, function()
			if IsValid(self) then
				self:EmitSound("ambient/machines/keyboard_fast1_1second.wav", 70, 100, 0.65)
			end
		end)

		local actual = self:CountTotalThings()
		local estimate = 0
		if actual > 0 then
			-- Approximate reading: e.g. actual 3 -> displays one of 2, 3, 4, 5!
			local choices = { math.max(1, actual - 1), actual, actual + 1, actual + 2 }
			estimate = choices[math.random(#choices)]
		end

		self:SetEstimatedCount(estimate)
		self:SetHasScanned(true)
		self:SetLastScanTime(CurTime())
		self:SetCooldownUntil(CurTime() + (self.ScanCooldown or 12.0))
	end
end

if CLIENT then
	local COL_OFF_BG = Color(10, 10, 14, 248)
	local COL_OFF_BORDER = Color(175, 45, 45, 115)
	local COL_OFF_TEXT_MAIN = Color(255, 75, 65)
	local COL_OFF_TEXT_SUB = Color(220, 95, 85)
	local COL_OFF_TEXT_DIM = Color(175, 85, 80)

	local COL_ON_BG = Color(6, 22, 12, 245)
	local COL_ON_BORDER = Color(55, 225, 110, 140)
	local COL_ON_HEADER = Color(95, 255, 145)
	local COL_ON_LINE = Color(55, 225, 110, 90)
	local COL_ON_STANDBY = Color(115, 255, 155)
	local COL_ON_PROMPT = Color(85, 225, 130)
	local COL_ON_SUB = Color(75, 195, 110)
	local COL_ON_LABEL = Color(130, 255, 165)
	local COL_ON_WARN = Color(255, 185, 65)
	local COL_ON_MARGIN = Color(185, 225, 145)
	local COL_ON_RESCAN = Color(85, 235, 135)
	local COL_CD_TEXT = Color(255, 195, 85)
	local COL_CD_BG = Color(28, 42, 24, 220)
	local COL_CD_FILL = Color(255, 190, 75, 230)

	local LOCAL_SCREEN_POS = Vector(11.85, 0, 13.8)
	local LOCAL_SCREEN_ANG = Angle(0, 90, 83.8)

	function ENT:Draw()
		self:DrawModel()

		-- Retro 1982 Outpost 31 CRT phosphor overlay aligned cleanly on monitor02 glass face!
		local pos = self:LocalToWorld(LOCAL_SCREEN_POS)
		local ang = self:LocalToWorldAngles(LOCAL_SCREEN_ANG)
		local t = CurTime()

		cam.Start3D2D(pos, ang, 0.062)
			if not self:GetIsPowered() then
				draw.RoundedBox(4, -145, -108, 290, 216, COL_OFF_BG)
				surface.SetDrawColor(COL_OFF_BORDER)
				surface.DrawOutlinedRect(-138, -101, 276, 202, 2)

				-- Lightweight animated analog CRT static bars (no table allocations)
				for i = 0, 17 do
					local phase = t * 14.0 + i * 3.71
					local barY = -98 + ((i * 11 + math.floor(t * 24 + i * 5) % 9) % 192)
					local barH = 2 + (math.floor(math.abs(math.sin(phase * 1.9)) * 4))
					local alpha = 15 + math.floor((math.sin(phase) * 0.5 + 0.5) * 33)
					local isRed = (i % 6 == 0)
					if isRed then
						surface.SetDrawColor(195, 65, 65, alpha)
					else
						surface.SetDrawColor(215, 220, 228, alpha)
					end
					surface.DrawRect(-136, barY, 272, barH)
				end

				if math.sin(t * 7) > -0.25 then
					draw.SimpleText("NO SIGNAL", "Trebuchet24", 0, -24, COL_OFF_TEXT_MAIN, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText("MAIN POWER OFFLINE", "DermaDefaultBold", 0, 14, COL_OFF_TEXT_SUB, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText("RESTORE GENERATOR", "DermaDefault", 0, 40, COL_OFF_TEXT_DIM, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				end
			else
				draw.RoundedBox(4, -145, -108, 290, 216, COL_ON_BG)
				surface.SetDrawColor(COL_ON_BORDER)
				surface.DrawOutlinedRect(-138, -101, 276, 202, 2)

				draw.SimpleText("OUTPOST 31 BIO-SCAN", "DermaDefaultBold", 0, -78, COL_ON_HEADER, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				surface.SetDrawColor(COL_ON_LINE)
				surface.DrawLine(-122, -62, 122, -62)

				if not self:GetHasScanned() then
					draw.SimpleText("STANDBY", "Trebuchet24", 0, -12, COL_ON_STANDBY, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText("PRESS [E] TO RUN", "DermaDefaultBold", 0, 26, COL_ON_PROMPT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText("CELLULAR ESTIMATE", "DermaDefault", 0, 48, COL_ON_SUB, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				else
					local est = self:GetEstimatedCount()
					local col = (est > 0) and COL_ON_WARN or COL_ON_HEADER
					draw.SimpleText("ESTIMATED THINGS:", "DermaDefaultBold", 0, -38, COL_ON_LABEL, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText(tostring(est), "DermaLarge", 0, 6, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText("MARGIN OF ERROR: -1 / +2", "DermaDefault", 0, 44, COL_ON_MARGIN, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

					local rem = math.max(0, self:GetCooldownUntil() - t)
					if rem > 0 then
						local frac = 1 - math.Clamp(rem / (self.ScanCooldown or 12.0), 0, 1)
						draw.SimpleText("RECALIBRATING... " .. math.ceil(rem) .. "s", "DermaDefaultBold", 0, 68, COL_CD_TEXT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
						surface.SetDrawColor(COL_CD_BG)
						surface.DrawRect(-100, 84, 200, 6)
						surface.SetDrawColor(COL_CD_FILL)
						surface.DrawRect(-100, 84, math.floor(200 * frac), 6)
					else
						draw.SimpleText("[PRESS E TO RESCAN]", "DermaDefaultBold", 0, 74, COL_ON_RESCAN, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					end
				end
			end
		cam.End3D2D()
	end
end
