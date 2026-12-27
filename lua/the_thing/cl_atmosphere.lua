-- The Thing: Outpost 31 Infection
-- Toggleable indoor-safe Antarctic blizzard, cold fog, breath vapor, and Ennio Morricone / John Carpenter heartbeat tension cues

THE_THING = THE_THING or {}

local HeartbeatIntensity = 0
local NextHeartbeatTime = 0
local SnowEmitter = nil
local NextSnowTick = 0
local NextBreathTick = 0
local WindSound = nil
local PlayerIsIndoors = false
local NextIndoorCheck = 0

net.Receive("TheThing_HeartbeatState", function()
	HeartbeatIntensity = math.Clamp(net.ReadFloat(), 0, 1)
end)

local function IsPointUnderSky(pos, ignoreEnt)
	if util.PointContents(pos) == CONTENTS_SOLID then return false end
	local tr = util.TraceLine({
		start = pos,
		endpos = pos + Vector(0, 0, 2048),
		filter = ignoreEnt,
		mask = MASK_SOLID_BRUSHONLY,
	})
	return tr.HitSky == true
end

-- Antarctic whiteout fog (only active when thing_cl_blizzard == 1; attenuated indoors!)
hook.Add("SetupWorldFog", "TheThing_AntarcticWorldFog", function()
	if not THE_THING.ClientCVars or not THE_THING.ClientCVars.Blizzard:GetBool() then return end

	render.FogMode(MATERIAL_FOG_LINEAR)
	if PlayerIsIndoors then
		render.FogStart(750)
		render.FogEnd(3200)
		render.FogMaxDensity(0.32)
	else
		render.FogStart(180)
		render.FogEnd(1650)
		render.FogMaxDensity(0.84)
	end
	render.FogColor(186, 202, 218)
	return true
end)

hook.Add("SetupSkyboxFog", "TheThing_AntarcticSkyFog", function(scale)
	if not THE_THING.ClientCVars or not THE_THING.ClientCVars.Blizzard:GetBool() then return end

	render.FogMode(MATERIAL_FOG_LINEAR)
	render.FogStart(180 * scale)
	render.FogEnd(1650 * scale)
	render.FogMaxDensity(0.88)
	render.FogColor(186, 202, 218)
	return true
end)

-- Subtle icy color grading when Blizzard is enabled (skipped if Hide All Overlays is enabled!)
hook.Add("RenderScreenspaceEffects", "TheThing_AntarcticColorGrade", function()
	if not THE_THING.ClientCVars or not THE_THING.ClientCVars.Blizzard:GetBool() then return end
	if THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end

	DrawColorModify({
		["$pp_colour_addr"] = 0,
		["$pp_colour_addg"] = 0.01,
		["$pp_colour_addb"] = 0.035,
		["$pp_colour_brightness"] = -0.02,
		["$pp_colour_contrast"] = 1.06,
		["$pp_colour_colour"] = 0.84,
		["$pp_colour_mulr"] = 0,
		["$pp_colour_mulg"] = 0,
		["$pp_colour_mulb"] = 0,
	})
end)

local function OnSnowCollide(part)
	part:SetDieTime(0)
end

-- Main client Think: indoor-safe falling snow, cold breath, attenuated polar wind, and heartbeat tension cues
hook.Add("Think", "TheThing_AtmosphereThink", function()
	local ply = LocalPlayer()
	if not IsValid(ply) then return end
	local now = CurTime()

	-- 1. Toggleable Indoor-Safe Antarctic Blizzard
	local blizzardOn = THE_THING.ClientCVars and THE_THING.ClientCVars.Blizzard:GetBool()
	if blizzardOn then
		local eyePos = ply:EyePos()

		if now >= NextIndoorCheck then
			NextIndoorCheck = now + 0.35
			local trUp = util.TraceLine({
				start = eyePos,
				endpos = eyePos + Vector(0, 0, 420),
				filter = ply,
				mask = MASK_SOLID_BRUSHONLY,
			})
			PlayerIsIndoors = (trUp.Hit and not trUp.HitSky)
		end

		-- Howling polar wind loop (muffled indoors!)
		if not WindSound then
			WindSound = CreateSound(ply, THE_THING.Config.Sounds.WindLoop)
			WindSound:PlayEx(PlayerIsIndoors and 0.09 or 0.24, PlayerIsIndoors and 82 or 92)
		else
			WindSound:ChangeVolume(PlayerIsIndoors and 0.09 or 0.24, 0.35)
			WindSound:ChangePitch(PlayerIsIndoors and 82 or 92, 0.35)
		end

		if not SnowEmitter then
			SnowEmitter = ParticleEmitter(eyePos)
		end

		if SnowEmitter and now >= NextSnowTick then
			NextSnowTick = now + 0.05
			SnowEmitter:SetPos(eyePos)

			-- Spawn snow ONLY at positions open directly to the sky (never inside rooms, under roofs, or inside walls!)
			for _ = 1, 10 do
				local spawnPos = eyePos + Vector(math.Rand(-540, 540), math.Rand(-540, 540), math.Rand(120, 360))
				if IsPointUnderSky(spawnPos, ply) then
					local p = SnowEmitter:Add("particle/snow", spawnPos)
					if p then
						p:SetVelocity(Vector(math.Rand(85, 165), math.Rand(-40, 40), math.Rand(-220, -145)))
						p:SetDieTime(math.Rand(2.0, 3.2))
						p:SetStartAlpha(180)
						p:SetEndAlpha(0)
						p:SetStartSize(math.Rand(2, 4.5))
						p:SetEndSize(math.Rand(1, 3))
						p:SetRoll(math.Rand(0, 360))
						p:SetColor(235, 245, 255)
						p:SetCollide(true)
						p:SetBounce(0)
						p:SetCollideCallback(OnSnowCollide)
					end
				end
			end
		end

		-- Subtle cold breath vapor puffs in front of nearby players & NPCs
		if SnowEmitter and now >= NextBreathTick then
			NextBreathTick = now + 2.6
			for _, ent in ipairs(ents.FindInSphere(eyePos, 500)) do
				if IsValid(ent) and (ent:IsNPC() or (ent:IsPlayer() and ent ~= ply and ent:Alive())) then
					local mouthPos = ent:EyePos() - Vector(0, 0, 5) + ent:GetForward() * 8
					local p = SnowEmitter:Add("particle/smokesprites_000" .. math.random(1, 9), mouthPos)
					if p then
						p:SetVelocity(ent:GetForward() * 24 + Vector(18, 0, 12))
						p:SetDieTime(1.1)
						p:SetStartAlpha(55)
						p:SetEndAlpha(0)
						p:SetStartSize(3)
						p:SetEndSize(11)
						p:SetColor(225, 235, 245)
					end
				end
			end
		end
	else
		if WindSound then
			WindSound:Stop()
			WindSound = nil
		end
		if SnowEmitter then
			SnowEmitter:Finish()
			SnowEmitter = nil
		end
		PlayerIsIndoors = false
	end

	-- 2. John Carpenter / Ennio Morricone Low-Bass Tension Heartbeat
	local audioOn = THE_THING.ClientCVars and THE_THING.ClientCVars.TensionAudio:GetBool()
	if audioOn and HeartbeatIntensity > 0.08 and ply:Alive() and now >= NextHeartbeatTime then
		local interval = Lerp(HeartbeatIntensity, 1.35, 0.58)
		NextHeartbeatTime = now + interval
		local vol = Lerp(HeartbeatIntensity, 0.16, 0.52)
		local pitch = math.floor(Lerp(HeartbeatIntensity, 62, 78))
		ply:EmitSound(THE_THING.Config.Sounds.Heartbeat, 45, pitch, vol)
	end
end)
