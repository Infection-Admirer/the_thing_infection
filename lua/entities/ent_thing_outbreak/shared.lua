AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Kennel / Outbreak Spawner"
ENT.Author = "Outpost 31"
ENT.Category = "The Thing"
ENT.Spawnable = true
ENT.AdminOnly = false

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Active")
	self:NetworkVar("Int", 0, "WaveCount")
end

if SERVER then
	function ENT:Initialize()
		local mdl = THE_THING.Config.Models.OutbreakSpawner
		if not util.IsValidModel(mdl) then
			mdl = THE_THING.Config.Models.OutbreakSpawnerFallback
		end
		self:SetModel(mdl)
		self:SetColor(Color(185, 130, 125))
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetUseType(SIMPLE_USE)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then
			phys:Wake()
		end

		self:SetActive(true)
		self:SetWaveCount(0)
		self.NextPulse = CurTime() + 6
	end

	function ENT:Use(activator)
		if not IsValid(activator) or not activator:IsPlayer() then return end
		local nextState = not self:GetActive()
		self:SetActive(nextState)
		self:EmitSound("buttons/button14.wav", 70, nextState and 110 or 80)
		activator:ChatPrint("[OUTBREAK SPAWNER] " .. (nextState and "ACTIVE — Infecting nearby NPCs & spawning Things." or "PAUSED."))
	end

	function ENT:Think()
		if self:GetActive() and CurTime() >= (self.NextPulse or 0) then
			self.NextPulse = CurTime() + 20

			local pos = self:GetPos()
			local infectedOne = false

			-- First try silently infecting a nearby uninfected humanoid NPC
			for _, ent in ipairs(ents.FindInSphere(pos, 900)) do
				if IsValid(ent) and ent:IsNPC() and THE_THING.CanInfectNPC(ent) and not THE_THING.IsInfected(ent) then
					if THE_THING.InfectNPC(ent, self, true) then
						infectedOne = true
						self:SetWaveCount(self:GetWaveCount() + 1)
						self:EmitSound("npc/barnacle/barnacle_gulp2.wav", 72, 82, 0.7)
						break
					end
				end
			end

			-- Otherwise spawn a fresh Kennel/Dog-Thing or Assimilator in a guaranteed clear spot outside the spawner hull!
			if not infectedOne and THE_THING.CountActiveThings() < THE_THING.CVars.MaxThings:GetInt() then
				local spawnPos = nil
				local spawnYaw = math.random(0, 359)
				local baseYaw = self:GetAngles().y
				local mins, maxs = Vector(-18, -18, 4), Vector(18, 18, 72)

				for _, dist in ipairs({ 96, 128, 160 }) do
					for step = 0, 11 do
						local ang = Angle(0, baseYaw + step * 30, 0)
						local dir = ang:Forward()
						local probe = pos + dir * dist + Vector(0, 0, 28)

						-- Do NOT filter out self on the arrival hull check so we never spawn inside the kennel spawner!
						local trWall = util.TraceLine({
							start = pos + Vector(0, 0, 28),
							endpos = probe,
							filter = self,
							mask = MASK_SOLID_BRUSHONLY,
						})
						if not trWall.Hit then
							local trFloor = util.TraceLine({
								start = probe,
								endpos = probe - Vector(0, 0, 128),
								mask = MASK_SOLID_BRUSHONLY,
							})
							if trFloor.Hit then
								local cand = trFloor.HitPos + Vector(0, 0, 4)
								local trFit = util.TraceHull({
									start = cand,
									endpos = cand,
									mins = mins,
									maxs = maxs,
									mask = MASK_NPCSOLID,
								})
								if not trFit.Hit and not trFit.StartSolid then
									spawnPos = cand
									spawnYaw = ang.y
									break
								end
							end
						end
					end
					if spawnPos then break end
				end

				if spawnPos then
					local spawnClass = (math.random(1, 2) == 1) and "npc_thing_dog" or "npc_thing_assimilator"
					local thing = ents.Create(spawnClass)
					if IsValid(thing) then
						thing:SetPos(spawnPos)
						thing:SetAngles(Angle(0, spawnYaw, 0))
						thing:Spawn()
						thing:Activate()

						self:SetWaveCount(self:GetWaveCount() + 1)
						THE_THING.SpawnBloodBurst(spawnPos + Vector(0, 0, 20), 6, 1.0)
						local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.DogGrowl)
						if snd then self:EmitSound(snd, 84, 90, 0.85) end
					end
				end
			end
		end

		self:NextThink(CurTime() + 0.5)
		return true
	end
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()

		local ply = LocalPlayer()
		if not IsValid(ply) or ply:GetPos():Distance(self:GetPos()) > 380 then return end

		local active = self:GetActive()
		local topZ = self:OBBMaxs().z + 18
		local labelPos = self:GetPos() + Vector(0, 0, topZ)
		local eyeAng = (ply:EyePos() - labelPos):Angle()

		cam.Start3D2D(labelPos, Angle(0, eyeAng.y + 90, 90), 0.12)
			draw.RoundedBox(6, -155, -32, 310, 64, Color(16, 14, 18, 215))
			draw.SimpleText("OUTBREAK KENNEL SPAWNER", "DermaDefaultBold", 0, -12, Color(245, 190, 95), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			local status = active and ("ACTIVE [Press E to Pause] — Waves: " .. self:GetWaveCount()) or "PAUSED [Press E to Resume]"
			draw.SimpleText(status, "DermaDefault", 0, 12, active and Color(255, 95, 85) or Color(175, 185, 195), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		cam.End3D2D()
	end
end
