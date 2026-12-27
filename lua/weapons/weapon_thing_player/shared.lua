AddCSLuaFile()

SWEP.PrintName = "Playable Thing"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "Disguised: LMB = Silent Assimilate | Reload = Mimic Target Model | RMB = Erupt!\nTransformed: LMB = Tentacle Slash | RMB = Infection Fluid (-15% slow) | Reload = Eject Spider-Head | Shift+Reload = Re-Disguise"
SWEP.Category = "The Thing"

SWEP.Spawnable = true
SWEP.AdminOnly = false

SWEP.Primary.ClipSize = -1
SWEP.Primary.DefaultClip = -1
SWEP.Primary.Automatic = false
SWEP.Primary.Ammo = "none"

SWEP.Secondary.ClipSize = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic = false
SWEP.Secondary.Ammo = "none"

SWEP.Weight = 7
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 0
SWEP.SlotPos = 4
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.ViewModel = Model("models/weapons/c_arms.mdl")
SWEP.WorldModel = ""
SWEP.UseHands = true

function SWEP:Initialize()
	self:SetHoldType("normal")
	self.NextReloadTime = 0
	self.NextSpiderTime = 0
end

function SWEP:IsTransformed()
	local owner = self:GetOwner()
	if not IsValid(owner) then return false end
	return owner:GetNWBool("TheThing_PlayerTransformed", false)
end

function SWEP:ApplyTransformation(owner, enable)
	if not SERVER or not IsValid(owner) then return end

	if not THE_THING.InfectedPlayers[owner] then
		THE_THING.InfectedPlayers[owner] = {
			biomass = 0,
			infectedAt = CurTime(),
			transformed = false,
			origModel = owner:GetModel(),
			origColor = owner:GetPlayerColor(),
		}
	end

	local rec = THE_THING.InfectedPlayers[owner]
	rec.transformed = enable

	if enable then
		owner:SetNWBool("TheThing_PlayerTransformed", true)
		THE_THING.BlowPlayerCover(owner, "Transforming blew your faction disguise!")
		self:SetHoldType("zombie")
		owner:SetWalkSpeed(255)
		owner:SetRunSpeed(470)
		owner:SetMaxHealth(320)
		owner:SetHealth(math.min(320, owner:Health() + 140))

		-- Procedural flesh patches & bone distortion on the player's model
		local mats = owner:GetMaterials()
		if mats and #mats > 0 then
			owner:SetSubMaterial(0, THE_THING.Config.Models.FleshMaterial)
		end

		local tweaks = {
			["ValveBiped.Bip01_Head1"] = { scale = Vector(1.22, 1.3, 1.2), ang = Angle(16, -12, 22) },
			["ValveBiped.Bip01_L_UpperArm"] = { scale = Vector(1.38, 0.85, 0.85), ang = Angle(-10, 18, 0) },
			["ValveBiped.Bip01_R_UpperArm"] = { scale = Vector(1.42, 0.85, 0.85), ang = Angle(12, -20, 0) },
			["ValveBiped.Bip01_L_Hand"] = { scale = Vector(1.6, 1.5, 1.5), ang = Angle(0, 0, 0) },
			["ValveBiped.Bip01_R_Hand"] = { scale = Vector(1.6, 1.5, 1.5), ang = Angle(0, 0, 0) },
		}
		for bName, data in pairs(tweaks) do
			local b = owner:LookupBone(bName)
			if b and b >= 0 then
				owner:ManipulateBoneScale(b, data.scale)
				owner:ManipulateBoneAngles(b, data.ang)
			end
		end

		THE_THING.SpawnBloodBurst(owner:WorldSpaceCenter(), 10, 1.3)
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.Erupt)
		if snd then owner:EmitSound(snd, 96, math.random(85, 105), 1.0) end
		util.ScreenShake(owner:GetPos(), 6, 5, 0.8, 400)
		THE_THING.AlertWitnessesToThing(owner, 950)
		if THE_THING.TriggerPackChainReveal then
			THE_THING.TriggerPackChainReveal(owner:GetPos(), nil, owner)
		end
	else
		THE_THING.ResetPlayerMutation(owner)
		self:SetHoldType("normal")
		local faction = THE_THING.DetectModelFaction(owner:GetModel())
		THE_THING.SetPlayerDisguiseFaction(owner, faction)
		local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.AssimilateQuiet)
		if snd then owner:EmitSound(snd, 68, 95, 0.8) end
	end

	net.Start("TheThing_PlayerStatus")
		net.WriteBool(true)
		net.WriteBool(enable)
		net.WriteUInt(math.Clamp(rec.biomass or 0, 0, 255), 8)
		net.WriteString("")
	net.Send(owner)
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if not self:IsTransformed() then
		-- DISGUISED MODE: Silent Assimilation
		self:SetNextPrimaryFire(CurTime() + 1.1)
		if not SERVER then return end

		local tr = util.TraceLine({
			start = owner:GetShootPos(),
			endpos = owner:GetShootPos() + owner:GetAimVector() * 100,
			filter = owner,
		})

		local target = tr.Entity
		if IsValid(target) and target:GetClass() == "ent_thing_barricade" then
			target:Use(owner)
			return
		end
		if not IsValid(target) then
			owner:ChatPrint("[THE THING] Get close to an isolated NPC or Player and press LMB to silently assimilate them.")
			return
		end

		if THE_THING.IsInfected(target) then
			owner:ChatPrint("[THE THING] This host is already assimilated.")
			return
		end

		if THE_THING.HasHazmat and THE_THING.HasHazmat(target) then
			owner:ChatPrint("[THE THING] Target's Hazmat Suit prevents silent assimilation! Erupt (RMB) and attack instead.")
			return
		end

		local witnesses = THE_THING.CountWitnesses(owner, target, THE_THING.CVars.WitnessRadius:GetFloat())
		-- Play silent Throat-Pierce / Forceful Vomit animation & quiet audio cue for player silent assimilation too!
		if THE_THING.PlaySilentAssimilateSequence then
			THE_THING.PlaySilentAssimilateSequence(owner, target, function()
				local assimilated = false
				if (target:IsNPC() or target:GetClass() == "npc_thing_husky") and THE_THING.CanInfectNPC(target) then
					assimilated = THE_THING.InfectNPC(target, owner, false)
				elseif target:IsPlayer() and target:Alive() and THE_THING.CVars.PlayerInfection:GetBool() then
					assimilated = THE_THING.InfectPlayer(target, owner, false)
				end

				if assimilated then
					local rec = THE_THING.InfectedPlayers[owner]
					if not rec then
						THE_THING.InfectPlayer(owner, owner, true)
						rec = THE_THING.InfectedPlayers[owner]
					end
					rec.biomass = (rec.biomass or 0) + 1
					owner:SetHealth(math.min(owner:GetMaxHealth(), owner:Health() + 25))

					if witnesses > 0 then
						THE_THING.BlowPlayerCover(owner, "Witnesses spotted your assimilation — cover blown!")
						owner:ChatPrint(string.format("[THE THING] Assimilated %s — WARNING: %d witness(es) saw you!", THE_THING.GetSubjectName(target), witnesses))
					else
						owner:ChatPrint(string.format("[THE THING] Silently assimilated %s (+1 Biomass). Nobody noticed.", THE_THING.GetSubjectName(target)))
					end

					net.Start("TheThing_PlayerStatus")
						net.WriteBool(true)
						net.WriteBool(false)
						net.WriteUInt(math.Clamp(rec.biomass, 0, 255), 8)
						net.WriteString("")
					net.Send(owner)
				end
			end)
		end
	else
		-- TRANSFORMED MODE: Heavy Tentacle Slash
		self:SetNextPrimaryFire(CurTime() + 0.65)
		owner:SetAnimation(PLAYER_ATTACK1)

		if SERVER then
			local snd = THE_THING.RandomFrom(THE_THING.Config.Sounds.FleshTear)
			if snd then owner:EmitSound(snd, 84, math.random(82, 108), 0.95) end

			local shootPos = owner:GetShootPos()
			local aimDir = owner:GetAimVector()
			local tr = util.TraceHull({
				start = shootPos,
				endpos = shootPos + aimDir * 108,
				mins = Vector(-18, -18, -18),
				maxs = Vector(18, 18, 18),
				filter = owner,
			})

			local target = tr.Entity
			if IsValid(target) and not THE_THING.IsThingMonster(target) then
				-- Allow Transformed Thing players to violently smash closed doors right off their hinges!
				if THE_THING.IsBreakableDoor and THE_THING.IsBreakableDoor(target) then
					if IsValid(target.ThingBarricade) and not target.ThingBarricade.IsBroken then
						target.ThingBarricade:Use(owner)
					else
						THE_THING.DamageAndBreakDoor(target, owner, 44, aimDir)
					end
					return
				end

				local dmg = DamageInfo()
				dmg:SetDamage(44)
				dmg:SetDamageType(DMG_SLASH)
				dmg:SetAttacker(owner)
				dmg:SetInflictor(self)
				dmg:SetDamagePosition(tr.HitPos)
				dmg:SetDamageForce(aimDir * 24000)
				target:TakeDamageInfo(dmg)

				THE_THING.SpawnBloodBurst(tr.HitPos, 5, 1.0)

				if target:IsPlayer() and target:Alive() and THE_THING.CVars.PlayerInfection:GetBool() then
					local roll = THE_THING.RollInfectionWithHazmat and THE_THING.RollInfectionWithHazmat(target, 0.4) or (math.Rand(0, 1) < 0.4)
					if roll then
						THE_THING.InfectPlayer(target, owner, false)
					end
				end
			end
		end
	end
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	if not self:IsTransformed() then
		-- Erupt into Monstrous Form!
		self:SetNextSecondaryFire(CurTime() + 1.5)
		if SERVER then
			self:ApplyTransformation(owner, true)
		end
	else
		-- Corrosive Acid Spit
		self:SetNextSecondaryFire(CurTime() + 2.4)
		if SERVER then
			local spit = ents.Create("ent_thing_acid_spit")
			if IsValid(spit) then
				local startPos = owner:GetShootPos() + owner:GetAimVector() * 24
				spit:SetPos(startPos)
				spit:SetAngles(owner:EyeAngles())
				spit:SetOwner(owner)
				spit.SpitOwner = owner
				spit:Spawn()
				spit:Activate()

				local phys = spit:GetPhysicsObject()
				if IsValid(phys) then
					phys:SetVelocity(owner:GetAimVector() * 900 + Vector(0, 0, 95))
				end

				local snd = file.Exists("sound/" .. THE_THING.Config.Sounds.AcidSpit, "GAME") and THE_THING.Config.Sounds.AcidSpit or THE_THING.Config.Sounds.AcidSpitFallback
				owner:EmitSound(snd, 82, 95, 0.9)
			end
		end
	end
end

function SWEP:Reload()
	if CurTime() < (self.NextReloadTime or 0) then return end
	self.NextReloadTime = CurTime() + 1.1

	local owner = self:GetOwner()
	if not IsValid(owner) or not SERVER then return end

	if not self:IsTransformed() then
		-- DISGUISED: Copy model of NPC/Player you're looking at, or revert to original
		local tr = util.TraceLine({
			start = owner:GetShootPos(),
			endpos = owner:GetShootPos() + owner:GetAimVector() * 340,
			filter = owner,
		})

		local rec = THE_THING.InfectedPlayers[owner]
		if not rec then
			THE_THING.InfectPlayer(owner, owner, true)
			rec = THE_THING.InfectedPlayers[owner]
		end

		if IsValid(tr.Entity) and (tr.Entity:IsNPC() or tr.Entity:IsPlayer()) then
			local mdl = tr.Entity:GetModel()
			if mdl and util.IsValidModel(mdl) then
				-- CRITICAL: Catch ALL NPC witnesses who see you shift disguises right in front of them BEFORE changing skin/faction!
				local seenCount = 0
				local pEye = owner:WorldSpaceCenter()
				for _, witness in ipairs(ents.FindInSphere(pEye, 760)) do
					if IsValid(witness) and witness:IsNPC() and witness:Health() > 0 and witness:GetClass() ~= "npc_bullseye"
						and not THE_THING.IsInfected(witness) and not THE_THING.IsThingMonster(witness) then
						local canSee = THE_THING.HasClearSight and THE_THING.HasClearSight(witness:EyePos(), pEye, { witness, owner })
						if canSee then
							seenCount = seenCount + 1
							if THE_THING.RememberExposedPlayer then
								THE_THING.RememberExposedPlayer(witness, owner, "Witnessed disguise shift!")
							end
						end
					end
				end

				owner:SetModel(mdl)
				owner:SetSkin(tr.Entity:GetSkin() or 0)
				local faction = THE_THING.DetectModelFaction(mdl)
				THE_THING.SetPlayerDisguiseFaction(owner, faction)
				owner:EmitSound("physics/flesh/flesh_squishy_impact_hard1.wav", 62, 105, 0.7)
				if seenCount > 0 then
					owner:ChatPrint(string.format("[THE THING] Disguise shifted in front of %d witness(es)! They saw you transform and will STAY HOSTILE!", seenCount))
				else
					local factionMsg = (faction == "combine") and " (Unseen Combine forces now view you as friendly!)" or ""
					owner:ChatPrint("[THE THING] Cellular disguise shifted to match " .. THE_THING.GetSubjectName(tr.Entity) .. "." .. factionMsg)
				end
			end
		elseif rec and rec.origModel and util.IsValidModel(rec.origModel) then
			owner:SetModel(rec.origModel)
			THE_THING.SetPlayerDisguiseFaction(owner, nil)
			owner:ChatPrint("[THE THING] Reverted to original human appearance.")
		end
	else
		-- TRANSFORMED: Shift+Reload sheds form back to disguised; Reload alone ejects a Spider-Head minion!
		if owner:KeyDown(IN_SPEED) then
			local pCenter = owner:WorldSpaceCenter()
			for _, witness in ipairs(ents.FindInSphere(pCenter, 760)) do
				if IsValid(witness) and witness:IsNPC() and witness:Health() > 0 and witness:GetClass() ~= "npc_bullseye"
					and not THE_THING.IsInfected(witness) and not THE_THING.IsThingMonster(witness) then
					if THE_THING.HasClearSight and THE_THING.HasClearSight(witness:EyePos(), pCenter, { witness, owner }) then
						if THE_THING.RememberExposedPlayer then
							THE_THING.RememberExposedPlayer(witness, owner, "Witnessed Thing re-disguise!")
						end
					end
				end
			end
			self:ApplyTransformation(owner, false)
			owner:ChatPrint("[THE THING] Re-assumed human disguise.")
			return
		end

		if CurTime() < (self.NextSpiderTime or 0) then
			owner:ChatPrint(string.format("[THE THING] Spider-Head budding ready in %.0fs (Hold Shift+R to re-disguise).", self.NextSpiderTime - CurTime()))
			return
		end

		self.NextSpiderTime = CurTime() + 14
		self:SetNWFloat("SpiderReadyAt", self.NextSpiderTime)
		THE_THING.TrySpawnSpiderHead(owner:GetPos() + owner:GetAimVector() * 36, owner:EyeAngles(), nil, false, true)
		owner:ChatPrint("[THE THING] Ejected Norris Spider-Head minion!")
	end
end

function SWEP:OnRemove()
	if SERVER then
		local owner = self:GetOwner()
		if IsValid(owner) and owner:GetNWBool("TheThing_PlayerTransformed", false) then
			THE_THING.ResetPlayerMutation(owner)
		end
	end
end

if CLIENT then
	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local w, h = ScrW(), ScrH()
		local transformed = self:IsTransformed()

		local boxW, boxH = 380, 62
		local bx, by = w * 0.5 - boxW * 0.5, h - 104
		draw.RoundedBox(6, bx, by, boxW, boxH, Color(20, 10, 12, 215))

		if transformed then
			local readyRem = math.max(0, self:GetNWFloat("SpiderReadyAt", 0) - CurTime())
			local spiderStr = readyRem > 0 and string.format("Spider-Head: %.0fs", readyRem) or "R: Eject Spider-Head"
			draw.SimpleText("THE THING — MONSTROUS FORM", "DermaDefaultBold", w * 0.5, by + 16, Color(255, 78, 72), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			draw.SimpleText("LMB: Slash | RMB: Acid Spit | " .. spiderStr .. " | Shift+R: Disguise", "DermaDefault", w * 0.5, by + 40, Color(235, 200, 195), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		else
			draw.SimpleText("THE THING — DISGUISED", "DermaDefaultBold", w * 0.5, by + 16, Color(240, 185, 85), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			draw.SimpleText("LMB: Silent Assimilate | R: Copy Appearance | RMB: Erupt", "DermaDefault", w * 0.5, by + 40, Color(220, 225, 230), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end
	end
end
