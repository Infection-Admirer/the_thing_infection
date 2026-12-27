AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Security Camera Console"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "IsPowered")
	self:NetworkVar("Int", 0, "OnlineCams")
	self:NetworkVar("Int", 1, "TotalCams")
	self:NetworkVar("String", 0, "LastAlert")
	self:NetworkVar("Float", 0, "AlertUntil")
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

	function ENT:Initialize()
		self:SetModel("models/props_lab/securitybank.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			if self.IsOutpostMapMonitor then
				phys:EnableMotion(false)
			else
				phys:Wake()
			end
		end

		self:SetIsPowered(self:IsStationPowered())
		self:SetOnlineCams(0)
		self:SetTotalCams(0)
		self:SetLastAlert("")
		self:SetAlertUntil(0)
		self.NextBeep = 0
		timer.Simple(0.1, function()
			if IsValid(self) and THE_THING.SyncMonitorCounts then
				THE_THING.SyncMonitorCounts()
			end
		end)
	end

	function ENT:SetPowerOnline(online)
		online = online == true
		if self:GetIsPowered() == online then return end
		self:SetIsPowered(online)
		if not online then
			self:SetAlertUntil(0)
			self:EmitSound("ambient/energy/powerdown2.wav", 68, 92, 0.7)
		else
			self:EmitSound("buttons/blip1.wav", 68, 102, 0.7)
		end
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end
		if not self:GetIsPowered() then
			if CurTime() < (self.NextBeep or 0) then return end
			self.NextBeep = CurTime() + 0.8
			self:EmitSound("buttons/button10.wav", 70, 82, 0.75)
			if THE_THING.NotifyPlayer then
				THE_THING.NotifyPlayer(activator, "[CCTV] OFFLINE — Restore Outpost 31 Main Generator power!", Color(255, 95, 75))
			end
			return
		end
		if THE_THING.StartViewingCameras then
			THE_THING.StartViewingCameras(activator, self)
		end
	end
end

if CLIENT then
	local COL_BG_OFF = Color(10, 10, 14, 248)
	local COL_BG_ON = Color(6, 20, 24, 246)
	local COL_BORDER_ON = Color(72, 210, 232, 165)
	local COL_BORDER_OFF = Color(185, 48, 48, 145)
	local COL_TITLE = Color(115, 240, 255)
	local COL_OK = Color(110, 255, 155)
	local COL_WARN = Color(255, 195, 85)
	local COL_ALERT = Color(255, 68, 62)
	local COL_SUB = Color(185, 225, 235)

	local LOCAL_SCREEN_POS = Vector(27.0, 0, 74)
	local LOCAL_SCREEN_ANG = Angle(0, 90, 90)

	function ENT:Draw()
		self:DrawModel()

		local pos = self:LocalToWorld(LOCAL_SCREEN_POS)
		local ang = self:LocalToWorldAngles(LOCAL_SCREEN_ANG)
		local t = CurTime()

		cam.Start3D2D(pos, ang, 0.14)
			if not self:GetIsPowered() then
				draw.RoundedBox(4, -210, -108, 420, 216, COL_BG_OFF)
				surface.SetDrawColor(COL_BORDER_OFF)
				surface.DrawOutlinedRect(-202, -100, 404, 200, 2)
				for i = 0, 16 do
					local by = -94 + ((i * 12 + math.floor(t * 28 + i * 5) % 10) % 184)
					local a = 18 + math.floor((math.sin(t * 15 + i * 2.7) * 0.5 + 0.5) * 32)
					surface.SetDrawColor(i % 5 == 0 and 190 or 205, i % 5 == 0 and 60 or 212, i % 5 == 0 and 60 or 220, a)
					surface.DrawRect(-198, by, 396, 3)
				end
				if math.sin(t * 7) > -0.25 then
					draw.SimpleText("NO POWER", "DermaLarge", 0, -24, COL_ALERT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText("RESTORE GENERATOR", "Trebuchet24", 0, 22, COL_WARN, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				end
			else
				local online = self:GetOnlineCams()
				local total = self:GetTotalCams()
				local isAlert = t < self:GetAlertUntil()
				if total > 0 and online == 0 then
					draw.RoundedBox(4, -210, -108, 420, 216, Color(0, 0, 0, 255))
					surface.SetDrawColor(COL_BORDER_OFF)
					surface.DrawOutlinedRect(-202, -100, 404, 200, 2)
					draw.SimpleText("ALL FEEDS LOST", "DermaLarge", 0, -22, COL_ALERT, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					draw.SimpleText("CAMERAS DESTROYED", "Trebuchet24", 0, 24, Color(165, 170, 178), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				else
					draw.RoundedBox(4, -210, -108, 420, 216, COL_BG_ON)
					surface.SetDrawColor(isAlert and math.sin(t * 12) > 0 and COL_ALERT or COL_BORDER_ON)
					surface.DrawOutlinedRect(-202, -100, 404, 200, 3)

					draw.SimpleText("OUTPOST 31 CCTV", "Trebuchet24", 0, -72, COL_TITLE, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					surface.SetDrawColor(COL_BORDER_ON)
					surface.DrawLine(-180, -48, 180, -48)

					local camCol = (total > 0 and online == total) and COL_OK or ((online > 0) and COL_WARN or COL_ALERT)
					draw.SimpleText(string.format("CAMERAS ONLINE: %d / %d", online, total), "Trebuchet24", 0, -18, camCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

					if isAlert then
						local pulse = math.sin(t * 12) > 0
						draw.SimpleText("! " .. (self:GetLastAlert() ~= "" and self:GetLastAlert() or "MOTION ALERT") .. " !", "DermaDefaultBold", 0, 24, pulse and COL_ALERT or COL_WARN, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					else
						draw.SimpleText("ALL SECTORS NOMINAL", "DermaDefaultBold", 0, 24, COL_OK, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
					end

					draw.SimpleText("[PRESS E TO VIEW LIVE FEEDS]", "DermaDefaultBold", 0, 68, COL_SUB, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
				end
			end
		cam.End3D2D()
	end
end
