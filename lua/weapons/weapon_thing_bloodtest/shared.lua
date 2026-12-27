AddCSLuaFile()

SWEP.PrintName = "Copper-Wire Blood Test Kit"
SWEP.Author = "Outpost 31"
SWEP.Instructions = "LMB on NPC/Player: Draw blood into a labeled Petri Dish | RMB: Heat copper wire red-hot | LMB on Petri Dish: Dip wire to test!"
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

SWEP.Weight = 5
SWEP.AutoSwitchTo = false
SWEP.AutoSwitchFrom = false

SWEP.Slot = 4
SWEP.SlotPos = 1
SWEP.DrawAmmo = false
SWEP.DrawCrosshair = true

SWEP.ViewModel = "models/the_thing/v_thing_bloodtest.mdl"
SWEP.WorldModel = "models/the_thing/w_thing_bloodtest.mdl"
SWEP.ViewModelFOV = 64
SWEP.UseHands = false

function SWEP:Initialize()
	self:SetHoldType("slam")
end

function SWEP:IsWireHot()
	return self:GetNWFloat("WireHeatEnd", 0) > CurTime()
end

function SWEP:PrimaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	self:SetNextPrimaryFire(CurTime() + 0.55)

	local tr = util.TraceLine({
		start = owner:GetShootPos(),
		endpos = owner:GetShootPos() + owner:GetAimVector() * 115,
		filter = owner,
	})

	local target = tr.Entity
	if not IsValid(target) then
		if SERVER then
			owner:ChatPrint("[BLOOD TEST] Aim closely at an NPC/Player to draw blood, or at a Petri Dish to test it.")
		end
		return
	end

	-- Case 1: Dip heated copper wire into a physical Petri Dish
	if target:GetClass() == "ent_thing_petridish" then
		if SERVER then
			if not self:IsWireHot() then
				owner:EmitSound("buttons/button10.wav", 68, 95)
				owner:ChatPrint("[BLOOD TEST] The copper wire is COLD! Press Right-Click (RMB) to heat it red-hot first.")
				return
			end

			if target:GetTestState() ~= 0 then
				owner:ChatPrint("[BLOOD TEST] This Petri Dish has already been tested.")
				return
			end

			self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
			target:RunCopperWireTest(owner)
		end
		return
	end

	-- Case 2: Draw blood from an NPC, Husky, or Player
	if target:IsNPC() or target:IsPlayer() or target:GetClass() == "npc_thing_husky" or THE_THING.IsThingMonster(target) then
		if SERVER then
			self:SendWeaponAnim(ACT_VM_PRIMARYATTACK)
			local drawSnd = file.Exists("sound/" .. THE_THING.Config.Sounds.BloodDraw, "GAME") and THE_THING.Config.Sounds.BloodDraw or THE_THING.Config.Sounds.BloodDrawFallback
			owner:EmitSound(drawSnd, 72, math.random(105, 120), 0.85)
			THE_THING.SpawnBloodBurst(tr.HitPos, 2, 0.45)

			local subjectName = THE_THING.GetSubjectName(target)
			local infected = THE_THING.IsInfected(target)

			-- Optional Quick-Test Mode ConVar
			if THE_THING.CVars.BloodTestQuick:GetBool() then
				owner:ChatPrint(string.format("[BLOOD TEST] Heating wire & testing %s directly...", subjectName))
				timer.Simple(1.1, function()
					if not IsValid(owner) then return end
					if infected then
						local shriek = THE_THING.RandomFrom(THE_THING.Config.Sounds.Shriek)
						if shriek then owner:EmitSound(shriek, 92, 130, 1.0) end
						THE_THING.BroadcastRadio(
							string.format("[BLOOD TEST] POSITIVE REACTION! %s IS THE THING!", string.upper(subjectName)),
							Color(255, 70, 65)
						)
						if IsValid(target) and target:IsNPC() and THE_THING.InfectedNPCs[target] then
							THE_THING.EruptEntity(target, owner)
						elseif IsValid(target) and target:GetClass() == "npc_thing_dog" and target.TriggerEruption then
							target:TriggerEruption(owner)
						end
					else
						owner:EmitSound(THE_THING.Config.Sounds.WireSizzle, 74, 120, 0.75)
						owner:ChatPrint(string.format("[BLOOD TEST] %s — CLEAN (Human blood).", subjectName))
						if IsValid(target) then
							THE_THING.ClearedSubjects = THE_THING.ClearedSubjects or {}
							THE_THING.ClearedSubjects[target] = true
							if THE_THING.BroadcastWitnessedTrust then
								THE_THING.BroadcastWitnessedTrust(target, target:WorldSpaceCenter(), 760, 35, "Passed blood test", false)
							end
						end
					end
				end)
				return
			end

			-- Authentic Two-Step World Test: spawn physical labeled Petri Dish
			local dish = ents.Create("ent_thing_petridish")
			if IsValid(dish) then
				local spawnPos = owner:GetShootPos() + owner:GetAimVector() * 44 - Vector(0, 0, 14)
				local downTr = util.TraceLine({
					start = spawnPos + Vector(0, 0, 12),
					endpos = spawnPos - Vector(0, 0, 72),
					filter = { owner, target },
				})
				if downTr.Hit and downTr.Fraction < 0.75 then
					spawnPos = downTr.HitPos + Vector(0, 0, 3)
				end

				dish:SetPos(spawnPos)
				dish:SetAngles(Angle(0, owner:EyeAngles().y, 0))
				dish:Spawn()
				dish:Activate()
				dish:AssignSubject(target, subjectName, infected)

				owner:ChatPrint(string.format("[BLOOD TEST] Sample drawn from %s. Press RMB to heat copper wire, then LMB the Petri Dish!", subjectName))
			end
		end
	end
end

function SWEP:SecondaryAttack()
	local owner = self:GetOwner()
	if not IsValid(owner) then return end

	self:SetNextSecondaryFire(CurTime() + 1.0)

	if SERVER then
		self:SetNWFloat("WireHeatEnd", CurTime() + 9.0)
		owner:EmitSound(THE_THING.Config.Sounds.WireHeat, 78, math.random(95, 115), 0.9)
		owner:EmitSound(THE_THING.Config.Sounds.FlameIgnite, 72, 130, 0.65)
		owner:ChatPrint("[BLOOD TEST] Copper wire heated RED-HOT (9s). Dip into a Petri Dish with LMB!")
	end
end

if CLIENT then
	function SWEP:Think()
		if self:IsWireHot() then
			local owner = self:GetOwner()
			if IsValid(owner) then
				local dlight = DynamicLight(self:EntIndex() + 2048)
				if dlight then
					dlight.pos = owner:GetShootPos() + owner:GetAimVector() * 24 + owner:GetRight() * 8 - owner:GetUp() * 6
					dlight.r = 255
					dlight.g = 90
					dlight.b = 25
					dlight.brightness = 1.6
					dlight.Decay = 600
					dlight.Size = 115
					dlight.DieTime = CurTime() + 0.1
				end
			end
		end
	end

	local GLOW_SPRITE = Material("sprites/light_glow02_add")

	function SWEP:PostDrawViewModel(vm, wep, ply)
		if not IsValid(vm) then return end
		local isHot = self:IsWireHot()
		local now = CurTime()

		-- Flickering blue propane blowtorch flame right at the brass micro-torch nozzle!
		local attTorch = vm:GetAttachment(2)
		if attTorch then
			local tPos = attTorch.Pos + attTorch.Ang:Forward() * 1.2
			local fl = (isHot and 4.6 or 2.8) + math.sin(now * 28) * 0.8
			render.SetMaterial(GLOW_SPRITE)
			render.DrawSprite(tPos, fl * 1.9, fl * 1.9, Color(65, 175, 255, 215))
			render.DrawSprite(tPos, fl * 0.9, fl * 0.9, Color(220, 245, 255, 255))
		end

		-- Red-hot incandescent glow on the copper wire loop whenever heated!
		if isHot then
			local attWire = vm:GetAttachment(1)
			if attWire then
				local wPos = attWire.Pos
				local glow = 4.4 + math.sin(now * 16) * 0.7
				render.SetMaterial(GLOW_SPRITE)
				render.DrawSprite(wPos, glow * 2.2, glow * 2.2, Color(255, 95, 25, 225))
				render.DrawSprite(wPos, glow * 1.0, glow * 1.0, Color(255, 225, 145, 255))
			end
		end
	end

	function SWEP:DrawHUD()
		if THE_THING.ClientCVars and THE_THING.ClientCVars.HideOverlays and THE_THING.ClientCVars.HideOverlays:GetBool() then return end
		local owner = self:GetOwner()
		if not IsValid(owner) then return end

		local w, h = ScrW(), ScrH()
		local heatRem = math.max(0, self:GetNWFloat("WireHeatEnd", 0) - CurTime())
		local isHot = heatRem > 0

		-- Wire temperature indicator bar
		local boxW, boxH = 270, 56
		local bx, by = w * 0.5 - boxW * 0.5, h - 102
		draw.RoundedBox(6, bx, by, boxW, boxH, Color(14, 18, 22, 210))

		if isHot then
			local frac = math.Clamp(heatRem / 9.0, 0, 1)
			local pulse = math.abs(math.sin(CurTime() * 8)) * 60
			draw.SimpleText(string.format("COPPER WIRE: RED-HOT (%.1fs)", heatRem), "DermaDefaultBold", w * 0.5, by + 16, Color(255, 110 + pulse, 45), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			surface.SetDrawColor(45, 22, 18, 220)
			surface.DrawRect(bx + 14, by + 30, boxW - 28, 14)
			surface.SetDrawColor(255, 85 + math.floor(frac * 90), 30, 245)
			surface.DrawRect(bx + 16, by + 32, (boxW - 32) * frac, 10)
		else
			draw.SimpleText("COPPER WIRE: COLD", "DermaDefaultBold", w * 0.5, by + 17, Color(150, 185, 215), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
			draw.SimpleText("Press RMB to heat wire | LMB NPC to draw blood", "DermaDefault", w * 0.5, by + 38, Color(205, 210, 215), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		end

		-- Context reticle hint
		local tr = util.TraceLine({
			start = owner:GetShootPos(),
			endpos = owner:GetShootPos() + owner:GetAimVector() * 115,
			filter = owner,
		})
		if IsValid(tr.Entity) then
			local hint = nil
			local col = Color(235, 240, 245)
			if tr.Entity:GetClass() == "ent_thing_petridish" then
				local st = tr.Entity:GetTestState()
				if st == 0 then
					hint = isHot and "[LMB] Dip Red-Hot Wire into Sample" or "[RMB First] Heat Wire Before Testing"
					col = isHot and Color(255, 170, 70) or Color(165, 200, 235)
				end
			elseif tr.Entity:IsNPC() or tr.Entity:IsPlayer() or tr.Entity:GetClass() == "npc_thing_husky" or THE_THING.IsThingMonster(tr.Entity) then
				hint = "[LMB] Draw Blood Sample"
				col = Color(245, 130, 120)
			end

			if hint then
				draw.SimpleTextOutlined(hint, "DermaDefaultBold", w * 0.5, h * 0.5 + 28, col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 1, Color(0, 0, 0, 220))
			end
		end
	end
end
