-- The Thing: Outpost 31 Infection
-- Master shared loader

THE_THING = THE_THING or {}
THE_THING.Version = "1.1.0"

if SERVER then
	-- Network strings
	util.AddNetworkString("TheThing_SyncAdminESP")
	util.AddNetworkString("TheThing_SyncTrustESP")
	util.AddNetworkString("TheThing_BloodTestFX")
	util.AddNetworkString("TheThing_DirectorAction")
	util.AddNetworkString("TheThing_PlayerStatus")
	util.AddNetworkString("TheThing_HeartbeatState")
	util.AddNetworkString("TheThing_RadioNotice")
	util.AddNetworkString("TheThing_OutpostLighting")
	util.AddNetworkString("TheThing_TendrilBeam")
	util.AddNetworkString("TheThing_SpiderQTE")
	util.AddNetworkString("TheThing_SilentAssimilateFX")
	util.AddNetworkString("TheThing_CorpseReviveFX")
	util.AddNetworkString("TheThing_NPCFlameFX")
	util.AddNetworkString("TheThing_CameraCmd")
	util.AddNetworkString("TheThing_CameraAlert")
	util.AddNetworkString("TheThing_MergeSplitFX")
	util.AddNetworkString("TheThing_TrueFormBossHUD")
	util.AddNetworkString("TheThing_TrueFormFX")
	util.AddNetworkString("TheThing_DeathPrompt")
	util.AddNetworkString("TheThing_DeathPromptChoice")
	util.AddNetworkString("TheThing_HandsSeveredFX")

	-- Send shared & client files to clients
	AddCSLuaFile("the_thing/sh_config.lua")
	AddCSLuaFile("the_thing/sh_convars.lua")
	AddCSLuaFile("the_thing/sh_ammo.lua")
	AddCSLuaFile("the_thing/sh_thing_anims.lua")
	AddCSLuaFile("the_thing/cl_visuals_hud.lua")
	AddCSLuaFile("the_thing/cl_atmosphere.lua")
	AddCSLuaFile("the_thing/cl_spawnmenu.lua")
	AddCSLuaFile("the_thing/cl_cameras.lua")
	AddCSLuaFile("the_thing/cl_guide_menu.lua")
end

-- Shared modules (order matters: config -> convars -> ammo -> anims)
include("the_thing/sh_config.lua")
include("the_thing/sh_convars.lua")
include("the_thing/sh_ammo.lua")
include("the_thing/sh_thing_anims.lua")

if SERVER then
	include("the_thing/sv_hazmat.lua")
	include("the_thing/sv_infection_manager.lua")
	include("the_thing/sv_trust_system.lua")
	include("the_thing/sv_combat_hooks.lua")
	include("the_thing/sv_npc_tactics.lua")
	include("the_thing/sv_specialists.lua")
	include("the_thing/sv_revival.lua")
	include("the_thing/sv_outbreak_director.lua")
	include("the_thing/sv_cameras.lua")
	include("the_thing/sv_outpost31_map.lua")
	include("the_thing/sv_vent_crawler.lua")
end

if CLIENT then
	include("the_thing/cl_visuals_hud.lua")
	include("the_thing/cl_atmosphere.lua")
	include("the_thing/cl_spawnmenu.lua")
	include("the_thing/cl_cameras.lua")
	include("the_thing/cl_guide_menu.lua")
end
