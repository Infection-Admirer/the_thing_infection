AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Door / Window Barricade"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = false

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "BarricadeType") -- "door" (14s), "window" (8s), or "vent" (6s)
	self:NetworkVar("Float", 0, "BreachDuration")
	self:NetworkVar("Float", 1, "BreachProgress") -- 0.0 -> 1.0
	self:NetworkVar("Entity", 0, "TargetPortal")
	self:NetworkVar("Entity", 1, "Breacher")
end

if SERVER then
	function ENT:Initialize()
		self:SetModel("models/props_debris/wood_board06a.mdl")
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_NONE)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetColor(Color(215, 190, 155))
		self:SetUseType(SIMPLE_USE)

		if self:GetBarricadeType() == "" then
			self:SetBarricadeType("door")
		end
		local isWindow = (self:GetBarricadeType() == "window")
		self:SetBreachDuration(isWindow and 8.0 or 14.0)
		self:SetBreachProgress(0)
		self.MaxBarricadeHP = isWindow and 160 or 280
		self.BarricadeHP = self.MaxBarricadeHP
		self.NextBreachSound = 0

		self:EmitSound("physics/wood/wood_crate_impact_hard" .. math.random(1, 5) .. ".wav", 84, math.random(92, 108), 0.95)
	end

	function ENT:AttachToPortal(portal, kind, ventKey)
		kind = kind or "door"
		self:SetBarricadeType(kind)
		local isWindow = (kind == "window")
		local isVent = (kind == "vent")
		self:SetBreachDuration(isVent and 6.0 or (isWindow and 8.0 or 14.0))
		self.MaxBarricadeHP = isVent and 140 or (isWindow and 160 or 280)
		self.BarricadeHP = self.MaxBarricadeHP
		self:SetTargetPortal(portal or NULL)

		if isVent then
			-- Compact 48x48 plank fit over Outpost 31 vent mouths!
			self:SetModelScale(0.62, 0)
			if ventKey and ventKey ~= "" then
				self.VentPortalKey = ventKey
				THE_THING.VentBarricades = THE_THING.VentBarricades or {}
				THE_THING.VentBarricades[ventKey] = self
			end
		end

		if IsValid(portal) and kind == "door" then
			portal.ThingBarricade = self
			portal:Fire("Close", "", 0)
			portal:Fire("Lock", "", 0.05)
		elseif IsValid(portal) then
			portal.ThingBarricade = self
		end
	end

	function ENT:ReleasePortal(blastOpen)
		if self.VentPortalKey and THE_THING.VentBarricades and THE_THING.VentBarricades[self.VentPortalKey] == self then
			THE_THING.VentBarricades[self.VentPortalKey] = nil
		end
		local portal = self:GetTargetPortal()
		if IsValid(portal) then
			if portal.ThingBarricade == self then
				portal.ThingBarricade = nil
			end
			if self:GetBarricadeType() == "door" then
				portal:Fire("Unlock", "", 0)
				if blastOpen then
					portal:Fire("Open", "", 0.05)
				end
			elseif blastOpen and (portal:GetClass() == "func_breakable" or portal:GetClass() == "func_breakable_surf") then
				portal:Fire("Break", "", 0)
			end
		end
	end

	function ENT:ShatterBarricade(breacher)
		if self.IsBroken then return end
		self.IsBroken = true

		local pos = self:GetPos()
		if IsValid(breacher) and (breacher:IsPlayer() or breacher:IsNPC()) and not THE_THING.IsThingMonster(breacher) and THE_THING.BroadcastWitnessedTrust then
			THE_THING.BroadcastWitnessedTrust(breacher, pos, 680, -25, "Broke a barricade", true)
		end
		self:EmitSound("physics/wood/wood_plank_break" .. math.random(1, 4) .. ".wav", 96, math.random(88, 106), 1.0)
		util.ScreenShake(pos, 5, 5, 0.5, 380)

		local ed = EffectData()
		ed:SetOrigin(pos)
		ed:SetScale(1.4)
		util.Effect("GlassImpact", ed, true, true)

		self:ReleasePortal(true)
		self:Remove()
	end

	function ENT:AddBreachWork(breacher, dt)
		if self.IsBroken then return true end
		self:SetBreacher(breacher or NULL)
		local dur = math.max(1.0, self:GetBreachDuration())
		local nextProg = math.min(1.0, self:GetBreachProgress() + (dt / dur))
		self:SetBreachProgress(nextProg)

		if CurTime() >= (self.NextBreachSound or 0) then
			self.NextBreachSound = CurTime() + 1.15
			self:EmitSound("physics/wood/wood_strain" .. math.random(2, 7) .. ".wav", 86, math.random(92, 112), 0.9)
			self:EmitSound("physics/wood/wood_crate_impact_hard" .. math.random(1, 5) .. ".wav", 82, math.random(86, 105), 0.85)
			if THE_THING.AlertThingsToNoise then
				THE_THING.AlertThingsToNoise(self:GetPos(), 680, breacher, "barricade")
			end
		end

		if nextProg >= 1.0 then
			self:ShatterBarricade(breacher)
			return true
		end
		return false
	end

	function ENT:ClearBreacher(ent)
		if self:GetBreacher() == ent then
			self:SetBreacher(NULL)
		end
	end

	-- Infected players can press +E on a barricade to start the cancelable 20s (door) / 8s (window) breach animation!
	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() or not activator:Alive() then return end
		if THE_THING.IsInfected(activator) then
			if self.PlayerBreacher == activator then
				self.PlayerBreacher = nil
				self:ClearBreacher(activator)
				activator:SetNWEntity("TheThing_BreachingBarricade", NULL)
				activator:ChatPrint("[BARRICADE] Canceled breach.")
			else
				self.PlayerBreacher = activator
				self:SetBreacher(activator)
				activator:SetNWEntity("TheThing_BreachingBarricade", self)
				activator:ChatPrint(string.format("[BARRICADE] Breaching %s barricade (%.0fs) — move, jump, or press attack/E to cancel!", self:GetBarricadeType(), self:GetBreachDuration()))
			end
		else
			activator:ChatPrint(string.format("[BARRICADE] %s barricade reinforced (%.0f%% intact). Use Barricade Hammer [R] to dismantle.", string.upper(self:GetBarricadeType()), (1 - self:GetBreachProgress()) * 100))
		end
	end

	function ENT:Think()
		if self.IsBroken then return end

		-- Progress active infected-player breach (easily canceled by moving away, jumping, attacking, or dying!)
		local ply = self.PlayerBreacher
		if IsValid(ply) then
			local canceled = (not ply:Alive())
				or (not THE_THING.IsInfected(ply))
				or (ply:GetPos():DistToSqr(self:GetPos()) > (110 * 110))
				or ply:KeyDown(IN_JUMP)
				or ply:KeyDown(IN_ATTACK)
				or ply:KeyDown(IN_FORWARD)
				or ply:KeyDown(IN_BACK)
				or ply:KeyDown(IN_MOVELEFT)
				or ply:KeyDown(IN_MOVERIGHT)

			if canceled then
				self.PlayerBreacher = nil
				self:ClearBreacher(ply)
				ply:SetNWEntity("TheThing_BreachingBarricade", NULL)
			else
				ply:SetAnimation(PLAYER_ATTACK1)
				if self:AddBreachWork(ply, 0.15) then
					ply:SetNWEntity("TheThing_BreachingBarricade", NULL)
					return
				end
			end
		elseif self.PlayerBreacher ~= nil then
			self.PlayerBreacher = nil
			self:SetBreacher(NULL)
		end

		self:NextThink(CurTime() + 0.15)
		return true
	end

	function ENT:OnTakeDamage(dmginfo)
		if self.IsBroken then return end
		local dmg = dmginfo:GetDamage()
		local attacker = dmginfo:GetAttacker()

		-- Things MUST use the timed 20s / 8s breach animation instead of 2-shotting barricades with claws
		if IsValid(attacker) and THE_THING.IsThingMonster(attacker) then
			self:AddBreachWork(attacker, 0.35)
			return
		end

		if dmginfo:IsDamageType(DMG_BLAST) or dmginfo:IsDamageType(DMG_BLAST_SURFACE) then
			dmg = dmg * 2.5
		elseif dmginfo:IsDamageType(DMG_BURN) then
			dmg = dmg * 1.4
		end

		self.BarricadeHP = self.BarricadeHP - dmg
		self:SetBreachProgress(math.Clamp(1 - (self.BarricadeHP / math.max(1, self.MaxBarricadeHP)), 0, 1))
		self:EmitSound("physics/wood/wood_crate_impact_hard" .. math.random(1, 5) .. ".wav", 78, math.random(90, 115), 0.8)

		if self.BarricadeHP <= 0 then
			self:ShatterBarricade(attacker)
		end
	end

	function ENT:OnRemove()
		if IsValid(self.PlayerBreacher) then
			self.PlayerBreacher:SetNWEntity("TheThing_BreachingBarricade", NULL)
		end
		if not self.IsBroken then
			self:ReleasePortal(false)
		end
	end
end

if CLIENT then
	function ENT:Initialize()
		self.ExtraPlanks = {}
		for i = 1, 2 do
			local cs = ClientsideModel("models/props_debris/wood_board06a.mdl", RENDERGROUP_OPAQUE)
			if IsValid(cs) then
				cs:SetNoDraw(true)
				cs:SetColor(Color(198, 172, 138))
				self.ExtraPlanks[i] = cs
			end
		end
	end

	function ENT:OnRemove()
		if self.ExtraPlanks then
			for _, cs in ipairs(self.ExtraPlanks) do
				if IsValid(cs) then cs:Remove() end
			end
			self.ExtraPlanks = nil
		end
	end

	function ENT:Draw()
		self:DrawModel()
		if self.ExtraPlanks then
			local pos = self:GetPos()
			local ang = self:GetAngles()
			local isVent = (self:GetBarricadeType() == "vent")
			local zOff = isVent and 11 or 17
			local pScale = isVent and 0.62 or 1.0
			local offsets = {
				{ p = Vector(0, 0, zOff), tilt = 6 },
				{ p = Vector(0, 0, -zOff), tilt = -7 },
			}
			for i, cs in ipairs(self.ExtraPlanks) do
				if IsValid(cs) then
					local cfg = offsets[i]
					local a = Angle(ang.p, ang.y, ang.r)
					a:RotateAroundAxis(ang:Forward(), cfg.tilt)
					cs:SetModelScale(pScale, 0)
					cs:SetPos(pos + cfg.p)
					cs:SetAngles(a)
					cs:DrawModel()
				end
			end
		end

		-- Show live breach progress indicator when being breached or looked at up close
		local prog = self:GetBreachProgress()
		local ply = LocalPlayer()
		local hideHUD = THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool()
		if not hideHUD and IsValid(ply) and ply:GetPos():DistToSqr(self:GetPos()) < (320 * 320) and (prog > 0.01 or IsValid(self:GetBreacher())) then
			local scr = (self:GetPos() + Vector(0, 0, 26)):ToScreen()
			if scr.visible then
				cam.Start2D()
					local w, h = 150, 14
					local x, y = scr.x - w * 0.5, scr.y
					surface.SetDrawColor(16, 16, 18, 220)
					surface.DrawRect(x, y, w, h)
					surface.SetDrawColor(235, 95, 55, 240)
					surface.DrawRect(x + 2, y + 2, math.floor((w - 4) * prog), h - 4)
					local label = string.format("BREACHING %s (%.0f%%)", string.upper(self:GetBarricadeType()), prog * 100)
					draw.SimpleTextOutlined(label, "DermaDefaultBold", scr.x, y - 10, Color(255, 190, 120), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
				cam.End2D()
			end
		end
	end
end
