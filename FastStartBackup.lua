-- This is a template for a custom code extension for the Ironmon Tracker.
-- To use, first rename both this top-most function and the return value at the bottom: "CodeExtensionTemplate" -> "YourFileNameHere"
-- Then fill in each function you want to use with the code you want executed during Tracker runtime.
-- The name, author, and description attribute fields are used by the Tracker to identify this extension, please always include them.
-- You can safely remove unused functions; they won't be called.

local function FastStart()
	-- Define descriptive attributes of the custom extension that are displayed on the Tracker settings
	local self = {}
	self.version = "1.2"
	self.name = "FastStart"
	self.author = "Eko"
	self.description = "This extension speeds up the start of the game for FRLG"
	local appliedNameChange = false
	local savestateLoaded = false
	-- List of other extension keys required to be enabled in order to use this extension; aka, dependencies. (i.e. Roguemon requires "NatDexExtension")
	self.requiredExtKeys = {}

	-- Replace "MyUsername" and "ExtensionRepo" to match your GitHub repo url, if any
	self.github = "cv-eko/IronMonFireRedSoulLink"

	-- Remove this attribute if no host website available for this extension
	self.url = string.format("https://github.com/%s", self.github or "")

	local bitlib = bit or bit32

	local bitlib = bit or bit32

	local G_SAVE_BLOCK_1_PTR = 0x03005008
	local G_SAVE_BLOCK_2_PTR = 0x0300500C
	local G_BATTLE_OUTCOME   = 0x02023E8A
	local G_BAG_POCKETS      = 0x0203988C
	local G_BATTLE_TYPE_FLAGS = 0x02022B4C
	local BATTLE_TYPE_FIRST_BATTLE = 0x0010

	-- FireRed/LeafGreen SaveBlock1 offsets.
	-- These are the common FRLG decomp offsets, but verify if your hack changed SaveBlock1.
	local EVENT_FLAGS_OFFSET = 0x0EE0
	local EVENT_VARS_OFFSET  = 0x1000

	-- SaveBlock2 encryption key is normally the final u32 in SaveBlock2.
	local ENCRYPTION_KEY_OFFSET = 0x0F20

	-- ============================================================================
	-- FILL THESE IN FROM include/constants/vars.h / flags.h / items.h
	-- ============================================================================

	local VAR_MAP_SCENE_VIRIDIAN_CITY_MART              = 0x4057 -- TODO
	local VAR_MAP_SCENE_PALLET_TOWN_PROFESSOR_OAKS_LAB  = 0x4055 -- TODO
	local VAR_MAP_SCENE_POKEMON_CENTER_TEALA            = 0x407C -- TODO
	local VAR_MAP_SCENE_VIRIDIAN_CITY_OLD_MAN           = 0x4051 -- TODO
	local VAR_MAP_SCENE_PALLET_TOWN_RIVALS_HOUSE        = 0x4058 -- TODO
	local VAR_MAP_SCENE_ROUTE22                         = 0x4054 -- TODO

	local FLAG_SYS_POKEDEX_GET = 0x0829 -- TODO

	local ITEM_OAKS_PARCEL = 349 -- TODO
	local ITEM_POKE_BALL   = 0x0004 -- TODO
	local ITEM_TEACHY_TV   = 366 -- TODO

	-- Bag pocket indexes in FRLG.
	local POCKET_ITEMS     = 0
	local POCKET_KEY_ITEMS = 1
	local POCKET_POKE_BALLS = 2

	local S_TRAINER_BATTLE_MODE = 0x020386AC
	local S_RIVAL_BATTLE_FLAGS  = 0x020386CC

	local TRAINER_BATTLE_EARLY_RIVAL = 9
	local RIVAL_BATTLE_TUTORIAL = 3

	-- ============================================================================
	-- Level cap code
	-- ============================================================================
	local G_PLAYER_PARTY_COUNT = 0x02024029
	local G_PLAYER_PARTY       = 0x02024284

	local MON_SIZE = 100

	local MON_CHECKSUM_OFFSET = 28
	local MON_SECURE_OFFSET   = 32
	local MON_LEVEL_OFFSET    = 84
	local MON_HP_OFFSET       = 86
	local MON_MAX_HP_OFFSET   = 88
	local MON_ATTACK_OFFSET   = 90
	local MON_DEFENSE_OFFSET  = 92
	local MON_SPEED_OFFSET    = 94
	local MON_SPATK_OFFSET    = 96
	local MON_SPDEF_OFFSET    = 98

	-- Badge flags: fill these from constants/flags.h
	local FLAG_BADGE01_GET = 0x0820 -- Boulder Badge
	local FLAG_BADGE02_GET = 0x0821 -- Cascade Badge
	local FLAG_BADGE03_GET = 0x0822 -- Thunder Badge
	local FLAG_BADGE04_GET = 0x0823 -- Rainbow Badge
	local FLAG_BADGE05_GET = 0x0824 -- Soul Badge
	local FLAG_BADGE06_GET = 0x0825 -- Marsh Badge
	local FLAG_BADGE07_GET = 0x0826 -- Volcano Badge
	local FLAG_BADGE08_GET = 0x0827 -- Earth Badge

	-- Elite Four / Champion flags: fill these from constants/flags.h
	local FLAG_DEFEATED_LORELEI  = 0x4B8 -- TODO
	local FLAG_DEFEATED_BRUNO    = 0x4B9 -- TODO
	local FLAG_DEFEATED_AGATHA   = 0x4BA -- TODO
	local FLAG_DEFEATED_LANCE    = 0x4BB -- TODO
	local FLAG_DEFEATED_CHAMPION = 0x4BC -- TODO, if available

	local LEVEL_CAPS = {
		BROCK     = 14,
		MISTY     = 21,
		LT_SURGE  = 24,
		ERIKA     = 29,
		KOGA      = 43,
		SABRINA   = 43,
		BLAINE    = 47,
		GIOVANNI  = 50,

		LORELEI   = 54,
		BRUNO     = 56,
		AGATHA    = 58,
		LANCE     = 60,
		CHAMPION  = 63,
	}

	-- ============================================================================
	-- Helper functions
	-- ============================================================================

	local cappedExpSnapshots = {}

	-- Gen 3 Pokémon secure-data substruct order.
	-- 0 = Growth, 1 = Attacks, 2 = EVs/Contest, 3 = Misc
	local SUBSTRUCT_ORDERS = {
		{0, 1, 2, 3}, -- GAEM
		{0, 1, 3, 2}, -- GAME
		{0, 2, 1, 3}, -- GEAM
		{0, 2, 3, 1}, -- GEMA
		{0, 3, 1, 2}, -- GMAE
		{0, 3, 2, 1}, -- GMEA

		{1, 0, 2, 3}, -- AGEM
		{1, 0, 3, 2}, -- AGME
		{1, 2, 0, 3}, -- AEGM
		{1, 2, 3, 0}, -- AEMG
		{1, 3, 0, 2}, -- AMGE
		{1, 3, 2, 0}, -- AMEG

		{2, 0, 1, 3}, -- EGAM
		{2, 0, 3, 1}, -- EGMA
		{2, 1, 0, 3}, -- EAGM
		{2, 1, 3, 0}, -- EAMG
		{2, 3, 0, 1}, -- EMGA
		{2, 3, 1, 0}, -- EMAG

		{3, 0, 1, 2}, -- MGAE
		{3, 0, 2, 1}, -- MGEA
		{3, 1, 0, 2}, -- MAGE
		{3, 1, 2, 0}, -- MAEG
		{3, 2, 0, 1}, -- MEGA
		{3, 2, 1, 0}, -- MEAG
	}

	local function getPartyCount()
		return memory.read_u8(G_PLAYER_PARTY_COUNT, "System Bus")
	end

	local function getMonAddr(slot)
		return G_PLAYER_PARTY + slot * MON_SIZE
	end

	local function getMonKey(monAddr)
		local personality = memory.read_u32_le(monAddr, "System Bus")
		local otId = memory.read_u32_le(monAddr + 4, "System Bus")
		return personality ~ otId
	end

	local function getGrowthSubstructOffset(monAddr)
		local personality = memory.read_u32_le(monAddr, "System Bus")
		local orderIndex = (personality % 24) + 1
		local order = SUBSTRUCT_ORDERS[orderIndex]

		for i = 1, 4 do
			if order[i] == 0 then -- Growth substruct
				return MON_SECURE_OFFSET + ((i - 1) * 12)
			end
		end

		return nil
	end

	local function readMonExp(monAddr)
		local key = getMonKey(monAddr)
		local growthOffset = getGrowthSubstructOffset(monAddr)

		if growthOffset == nil then
			return 0
		end

		local encryptedExp = memory.read_u32_le(monAddr + growthOffset + 4, "System Bus")
		return encryptedExp ~ key
	end

	local function recalculateMonChecksum(monAddr)
		local key = getMonKey(monAddr)
		local checksum = 0

		for i = 0, 44, 4 do
			local encryptedWord = memory.read_u32_le(monAddr + MON_SECURE_OFFSET + i, "System Bus")
			local decryptedWord = encryptedWord ~ key

			checksum = checksum + (decryptedWord & 0xFFFF)
			checksum = checksum + ((decryptedWord >> 16) & 0xFFFF)
			checksum = checksum & 0xFFFF
		end

		memory.write_u16_le(monAddr + MON_CHECKSUM_OFFSET, checksum, "System Bus")
	end

	local function writeMonExp(monAddr, exp)
		local key = getMonKey(monAddr)
		local growthOffset = getGrowthSubstructOffset(monAddr)

		if growthOffset == nil then
			return
		end

		local encryptedExp = exp ~ key
		memory.write_u32_le(monAddr + growthOffset + 4, encryptedExp, "System Bus")

		recalculateMonChecksum(monAddr)
	end

	local function read8(addr)
		return memory.read_u8(addr, "System Bus")
	end

	local function read16(addr)
		return memory.read_u16_le(addr, "System Bus")
	end

	local function read32(addr)
		return memory.read_u32_le(addr, "System Bus")
	end

	local function write16(addr, value)
		memory.write_u16_le(addr, value, "System Bus")
	end

	local function getSaveBlock1()
		return read32(G_SAVE_BLOCK_1_PTR)
	end

	local function getSaveBlock2()
		return read32(G_SAVE_BLOCK_2_PTR)
	end


	local function getEncryptionKey16()
		local saveBlock2 = getSaveBlock2()

		if saveBlock2 == 0 or saveBlock2 == 0xFFFFFFFF then
			console.log("ERROR: gSaveBlock2Ptr not ready")
			return 0
		end

		local key = memory.read_u32_le(saveBlock2 + ENCRYPTION_KEY_OFFSET, "System Bus")
		return key & 0xFFFF
	end

	local function encodeQuantity(quantity)
		return quantity ~ getEncryptionKey16()
	end

	local function getBagPocket(pocketIndex)
		local pocketAddr = G_BAG_POCKETS + pocketIndex * 8

		local slotsPtr = memory.read_u32_le(pocketAddr, "System Bus")
		local capacity = memory.read_u8(pocketAddr + 4, "System Bus")

		return slotsPtr, capacity
	end

	local function getItemSlot(slotsPtr, slotIndex)
		return slotsPtr + slotIndex * 4
	end

	local function addItemToPocket(itemId, quantity, pocketIndex)
		if itemId == 0x0000 then
			console.log("ERROR: addItemToPocket called with item 0x0000. Fill in your ITEM constants.")
			return false
		end

		local slotsPtr, capacity = getBagPocket(pocketIndex)

		if slotsPtr == 0 or slotsPtr == 0xFFFFFFFF or capacity == 0 then
			console.log(string.format(
				"ERROR: bag pocket %d not ready. slotsPtr=0x%08X capacity=%d",
				pocketIndex,
				slotsPtr,
				capacity
			))
			return false
		end

		local firstEmpty = nil

		for i = 0, capacity - 1 do
			local slot = getItemSlot(slotsPtr, i)
			local existingItem = memory.read_u16_le(slot, "System Bus")

			if existingItem == itemId then
				local currentQtyEncoded = memory.read_u16_le(slot + 2, "System Bus")
				local currentQty = currentQtyEncoded ~ getEncryptionKey16()
				local newQty = currentQty + quantity

				memory.write_u16_le(slot + 2, encodeQuantity(newQty), "System Bus")

				console.log(string.format(
					"Added %d to existing item 0x%04X, new qty %d",
					quantity,
					itemId,
					newQty
				))

				return true
			elseif existingItem == 0 and firstEmpty == nil then
				firstEmpty = slot
			end
		end

		if firstEmpty ~= nil then
			memory.write_u16_le(firstEmpty, itemId, "System Bus")
			memory.write_u16_le(firstEmpty + 2, encodeQuantity(quantity), "System Bus")

			console.log(string.format(
				"Added item 0x%04X x%d to pocket %d",
				itemId,
				quantity,
				pocketIndex
			))

			return true
		end

		console.log(string.format("No bag space for item 0x%04X in pocket %d", itemId, pocketIndex))
		return false
	end


	local function clearRivalBattleTutorial()
		local trainerBattleMode = memory.read_u16_le(S_TRAINER_BATTLE_MODE, "System Bus")
		local rivalBattleFlags = memory.read_u16_le(S_RIVAL_BATTLE_FLAGS, "System Bus")

		if trainerBattleMode == TRAINER_BATTLE_EARLY_RIVAL
			and (rivalBattleFlags & RIVAL_BATTLE_TUTORIAL) ~= 0 then

			local newFlags = rivalBattleFlags & (~RIVAL_BATTLE_TUTORIAL)

			memory.write_u16_le(S_RIVAL_BATTLE_FLAGS, newFlags, "System Bus")

			console.log(string.format(
				"Cleared rival tutorial flags: mode=%d flags=0x%04X -> 0x%04X",
				trainerBattleMode,
				rivalBattleFlags,
				newFlags
			))
		end
	end

	local function getVar(varId)
		if varId == 0x0000 then
			console.log("ERROR: getVar called with 0x0000. Fill in your VAR constants.")
			return 0
		end

		local saveBlock1 = getSaveBlock1()

		if saveBlock1 == 0 or saveBlock1 == 0xFFFFFFFF then
			console.log("ERROR: gSaveBlock1Ptr not ready")
			return 0
		end

		local index = varId - 0x4000
		local addr = saveBlock1 + EVENT_VARS_OFFSET + index * 2

		return read16(addr)
	end

	local function setVar(varId, value)
		if varId == 0x0000 then
			console.log("ERROR: setVar called with 0x0000. Fill in your VAR constants.")
			return
		end

		local saveBlock1 = getSaveBlock1()

		if saveBlock1 == 0 or saveBlock1 == 0xFFFFFFFF then
			console.log("ERROR: gSaveBlock1Ptr not ready")
			return
		end

		local index = varId - 0x4000
		local addr = saveBlock1 + EVENT_VARS_OFFSET + index * 2

		write16(addr, value)

		console.log(string.format("Set var 0x%04X = %d", varId, value))
	end

	local function getFlag(flagId)
		if flagId == 0x0000 then
			console.log("ERROR: getFlag called with 0x0000. Fill in your FLAG constant.")
			return false
		end

		local saveBlock1 = getSaveBlock1()

		if saveBlock1 == 0 or saveBlock1 == 0xFFFFFFFF then
			console.log("ERROR: gSaveBlock1Ptr not ready")
			return false
		end

		local byteOffset = math.floor(flagId / 8)
		local bitOffset = flagId % 8
		local addr = saveBlock1 + EVENT_FLAGS_OFFSET + byteOffset

		local value = memory.read_u8(addr, "System Bus")

		return (value & (1 << bitOffset)) ~= 0
	end

	local function setFlag(flagId)
		if flagId == 0x0000 then
			console.log("ERROR: setFlag called with 0x0000. Fill in your FLAG constant.")
			return
		end

		local saveBlock1 = getSaveBlock1()

		if saveBlock1 == 0 or saveBlock1 == 0xFFFFFFFF then
			console.log("ERROR: gSaveBlock1Ptr not ready")
			return
		end

		local byteOffset = math.floor(flagId / 8)
		local bitOffset = flagId % 8
		local addr = saveBlock1 + EVENT_FLAGS_OFFSET + byteOffset

		local value = memory.read_u8(addr, "System Bus")
		value = value | (1 << bitOffset)

		memory.write_u8(addr, value, "System Bus")

		console.log(string.format("Set flag 0x%04X at 0x%08X", flagId, addr))
	end

	local function getNextLevelCap()
		-- Before first badge: Brock
		if not getFlag(FLAG_BADGE01_GET) then
			return LEVEL_CAPS.BROCK
		end

		-- Before second badge: Misty
		if not getFlag(FLAG_BADGE02_GET) then
			return LEVEL_CAPS.MISTY
		end

		-- Before third badge: Lt. Surge
		if not getFlag(FLAG_BADGE03_GET) then
			return LEVEL_CAPS.LT_SURGE
		end

		-- Before fourth badge: Erika
		if not getFlag(FLAG_BADGE04_GET) then
			return LEVEL_CAPS.ERIKA
		end

		-- Before fifth badge: Koga
		if not getFlag(FLAG_BADGE05_GET) then
			return LEVEL_CAPS.KOGA
		end

		-- Before sixth badge: Sabrina
		if not getFlag(FLAG_BADGE06_GET) then
			return LEVEL_CAPS.SABRINA
		end

		-- Before seventh badge: Blaine
		if not getFlag(FLAG_BADGE07_GET) then
			return LEVEL_CAPS.BLAINE
		end

		-- Before eighth badge: Giovanni
		if not getFlag(FLAG_BADGE08_GET) then
			return LEVEL_CAPS.GIOVANNI
		end

		-- After all badges: Elite Four / Champion sequence.
		if not getFlag(FLAG_DEFEATED_LORELEI) then
			return LEVEL_CAPS.LORELEI
		end

		if not getFlag(FLAG_DEFEATED_BRUNO) then
			return LEVEL_CAPS.BRUNO
		end

		if not getFlag(FLAG_DEFEATED_AGATHA) then
			return LEVEL_CAPS.AGATHA
		end

		if not getFlag(FLAG_DEFEATED_LANCE) then
			return LEVEL_CAPS.LANCE
		end

		if not getFlag(FLAG_DEFEATED_CHAMPION) then
			return LEVEL_CAPS.CHAMPION
		end

		-- Post-game fallback.
		return LEVEL_CAPS.CHAMPION
	end

	local function snapshotCappedMons()
		cappedExpSnapshots = {}

		local cap = getNextLevelCap()
		local partyCount = getPartyCount()

		console.log("Current level cap = " .. tostring(cap))

		for slot = 0, partyCount - 1 do
			local monAddr = getMonAddr(slot)
			local level = memory.read_u8(monAddr + MON_LEVEL_OFFSET, "System Bus")

			if level >= cap then
				cappedExpSnapshots[slot] = {
					exp = readMonExp(monAddr),
					level = level,
					maxHp = memory.read_u16_le(monAddr + MON_MAX_HP_OFFSET, "System Bus"),
					attack = memory.read_u16_le(monAddr + MON_ATTACK_OFFSET, "System Bus"),
					defense = memory.read_u16_le(monAddr + MON_DEFENSE_OFFSET, "System Bus"),
					speed = memory.read_u16_le(monAddr + MON_SPEED_OFFSET, "System Bus"),
					spAtk = memory.read_u16_le(monAddr + MON_SPATK_OFFSET, "System Bus"),
					spDef = memory.read_u16_le(monAddr + MON_SPDEF_OFFSET, "System Bus"),
				}

				console.log(string.format(
					"Level cap snapshot: slot %d level %d cap %d exp %d",
					slot + 1,
					level,
					cap,
					cappedExpSnapshots[slot].exp
				))
			end
		end
	end

	local function restoreCappedMons()
		for slot, snapshot in pairs(cappedExpSnapshots) do
			local monAddr = getMonAddr(slot)

			writeMonExp(monAddr, snapshot.exp)

			-- Restore level/stats in case the game already processed a level-up.
			memory.write_u8(monAddr + MON_LEVEL_OFFSET, snapshot.level, "System Bus")
			memory.write_u16_le(monAddr + MON_MAX_HP_OFFSET, snapshot.maxHp, "System Bus")
			memory.write_u16_le(monAddr + MON_ATTACK_OFFSET, snapshot.attack, "System Bus")
			memory.write_u16_le(monAddr + MON_DEFENSE_OFFSET, snapshot.defense, "System Bus")
			memory.write_u16_le(monAddr + MON_SPEED_OFFSET, snapshot.speed, "System Bus")
			memory.write_u16_le(monAddr + MON_SPATK_OFFSET, snapshot.spAtk, "System Bus")
			memory.write_u16_le(monAddr + MON_SPDEF_OFFSET, snapshot.spDef, "System Bus")

			-- Clamp current HP if max HP was restored lower.
			local currentHp = memory.read_u16_le(monAddr + MON_HP_OFFSET, "System Bus")
			if currentHp > snapshot.maxHp then
				memory.write_u16_le(monAddr + MON_HP_OFFSET, snapshot.maxHp, "System Bus")
			end

			console.log(string.format(
				"Level cap restored: slot %d level %d exp %d",
				slot + 1,
				snapshot.level,
				snapshot.exp
			))
		end

		cappedExpSnapshots = {}
	end


	local function applyPostRivalProgression()
		console.log("Applying post-rival Oak progression...")

		-- Equivalent of:
		-- setvar VAR_MAP_SCENE_VIRIDIAN_CITY_MART, 1
		setVar(VAR_MAP_SCENE_VIRIDIAN_CITY_MART, 1)

		-- Equivalent of receiving Oak's Parcel, then immediately removing it.
		-- Since the result is "no Oak's Parcel", just remove it if present.
		-- removeItemEverywhere(ITEM_OAKS_PARCEL)

		-- Equivalent of:
		-- setflag FLAG_SYS_POKEDEX_GET
		-- special SetUnlockedPokedexFlags
		--
		-- The menu unlock is mainly this flag. The full special may set extra dex internals,
		-- but for basic gameplay this is usually enough.
		setFlag(FLAG_SYS_POKEDEX_GET)

		-- Equivalent of later scene progression.
		setVar(VAR_MAP_SCENE_POKEMON_CENTER_TEALA, 1)
		setVar(VAR_MAP_SCENE_PALLET_TOWN_PROFESSOR_OAKS_LAB, 6)
		setVar(VAR_MAP_SCENE_VIRIDIAN_CITY_MART, 2)
		setVar(VAR_MAP_SCENE_VIRIDIAN_CITY_OLD_MAN, 2)
		setVar(VAR_MAP_SCENE_PALLET_TOWN_RIVALS_HOUSE, 1)
		setVar(VAR_MAP_SCENE_ROUTE22, 1)

		-- Equivalent of:
		-- giveitem_msg ..., ITEM_POKE_BALL, 5
		-- addItemToPocket(ITEM_POKE_BALL, 5, POCKET_POKE_BALLS)

		-- Equivalent of:
		-- giveitem ITEM_TEACHY_TV
		addItemToPocket(ITEM_TEACHY_TV, 1, POCKET_KEY_ITEMS)

		console.log("Post-rival Oak progression applied.")
	end

	--------------------------------------
	-- INTENRAL TRACKER FUNCTIONS BELOW
	-- Add any number of these below functions to your extension that you want to use.
	-- If you don't need a function, don't add it at all; leave ommitted for faster code execution.
	-- IMPORTANT: To repeat, do NOT use all of these functions. Comment out or omit them. Otherwise performance will suffer.
	--------------------------------------

	-- Executed when the user clicks the "Options" button while viewing the extension details within the Tracker's UI
	-- Remove this function if you choose not to include a way for the user to configure options for your extension
	-- NOTE: You'll need to implement a way to save & load changes for your extension options, similar to Tracker's Settings.ini file
	function self.configureOptions()
		-- [ADD CODE HERE]
	end

	-- Executed when the user clicks the "Check for Updates" button while viewing the extension details within the Tracker's UI
	-- The existence of this function will allow the Tracker to automatically update & install your extension if an update is available
	-- Your extension needs to define the `self.github` and `self.url` value in order for this auto-update to work
	-- Returns [true, downloadUrl] if an update is available (downloadUrl auto opens in browser for user); otherwise returns [false, downloadUrl]
	function self.checkForUpdates()
		-- Update the pattern below to match your version. You can check what this looks like by visiting the latest release url on your repo
		local versionResponsePattern = '"tag_name":%s+"%w+(%d+%.%d+)"' -- matches "1.0" in "tag_name": "v1.0"
		local versionCheckUrl = string.format("https://api.github.com/repos/%s/releases/latest", self.github or "")
		local downloadUrl = string.format("%s/releases/latest", self.url or "")
		local compareFunc = function(a, b) return a ~= b and not Utils.isNewerVersion(a, b) end -- if current version is *older* than online version
		local isUpdateAvailable = Utils.checkForVersionUpdate(versionCheckUrl, self.version, versionResponsePattern, compareFunc)
		return isUpdateAvailable, downloadUrl
	end

	-- Executed when the user clicks the "Check for Updates" or "Update All Extensions" button
	-- NOTE: Only add this function to your extension if you need to override how the update is performed.
	-- Defining this function is optional. The below code is the default code the Tracker uses for all extensions that have a `self.github` or `self.url` value defined.
	-- Returns [true] if the auto-update is successful; false otherwise
	function self.downloadAndInstallUpdate()
		-- Note: After the extension files are downloaded from Github and unzipped, you may have extra files in there that aren't needed for the extension to work
		-- Refer to the documentation in TrackerAPI to learn more about how to exclude these files/folders, as well as how to download from a specific release branch
		local extensionFilenameKey = "CodeExtensionTemplate" -- REPLACE WITH FILENAME OF EXTENSION
		local success = TrackerAPI.updateExtension(extensionFilenameKey)
		return success
	end

	-- Executed only once: When the Tracker first starts up but before any data about the game is loaded (even before game version is detected).
	-- CAUTION: Use only for additions to GameSettings.RomVersions and custom address JSON imports.
	function self.beforeGameDataLoad()
		-- [ADD CODE HERE]
        console.log("Loaded Ekos Fast Start")
	end

	-- Executed only once: When the extension is enabled by the user, and/or when the Tracker first starts up, after it loads all other required files and code
	function self.startup()
		-- [ADD CODE HERE]
		if not savestateLoaded then
			console.log("START pressed - loading Oak Lab savestate")

			-- Load savestate slot 1.
			-- In most BizHawk builds this works:
			savestate.loadslot(1)

			savestateLoaded = true
    	end
	end

	-- Executed only once: When the extension is disabled by the user, necessary to undo any customizations, if able
	function self.unload()
		-- [ADD CODE HERE]
	end

	-- Executed once every 30 frames, after most data from game memory is read in
	function self.afterProgramDataUpdate()
		-- [ADD CODE HERE]
		local G_SAVE_BLOCK_1_PTR = 0x03005008
		local G_SAVE_BLOCK_2_PTR = 0x0300500C
		local PLAYER_NAME_OFFSET = 0x0000

		local AOD = {
			0xBB, -- A
			0xE3, -- o
			0xBE, -- D
			0xFF,
			0xFF,
			0xFF,
			0xFF,
			0xFF
		}
		local RIVAL_NAME_OFFSET = 0x3A4C

		local SURRYZ = {
			0xCD, -- S
			0xE9, -- u
			0xE6, -- r
			0xE6, -- r
			0xED, -- y
			0xEE, -- z
			0xFF,
			0xFF
		}



		if not appliedNameChange then
			local saveBlock1 = memory.read_u32_le(G_SAVE_BLOCK_1_PTR, "System Bus")

			if saveBlock1 ~= 0 and saveBlock1 ~= 0xFFFFFFFF then
				local rivalNameAddr = saveBlock1 + RIVAL_NAME_OFFSET

				for i = 1, #SURRYZ do
					memory.write_u8(rivalNameAddr + i - 1, SURRYZ[i], "System Bus")
				end

				console.log(string.format("Set rival name to Surryz at 0x%08X", rivalNameAddr))

				local saveBlock2 = memory.read_u32_le(G_SAVE_BLOCK_2_PTR, "System Bus")

				if saveBlock2 ~= 0 and saveBlock2 ~= 0xFFFFFFFF then
					local playerNameAddr = saveBlock2 + PLAYER_NAME_OFFSET

					for i = 1, #AOD do
						memory.write_u8(playerNameAddr + i - 1, AOD[i], "System Bus")
					end

					console.log(string.format("Set player name to AoD at 0x%08X", playerNameAddr))
					applied = true
				end

				appliedNameChange = true
			end
		end
	end

	-- Executed once every 30 frames, after any battle related data from game memory is read in
	local appliedPostRivalProgression = false

	-- Executed once every 30 frames or after any redraw event is scheduled (i.e. most button presses)
	function self.afterRedraw()
		-- [ADD CODE HERE]
	end

	-- Executed before a button's onClick() is processed, and only once per click per button
	-- Param: button: the button object being clicked
	function self.onButtonClicked(button)
		-- [ADD CODE HERE]
	end

	-- Executed after a new battle begins (wild or trainer), and only once per battle
	function self.afterBattleBegins()
		-- [ADD CODE HERE]
		local labScene = getVar(VAR_MAP_SCENE_PALLET_TOWN_PROFESSOR_OAKS_LAB)
		console.log("Battle Begins")
		snapshotCappedMons()

		if labScene < 6 then
			clearRivalBattleTutorial()
		end
		

	end

	-- Executed after a battle ends, and only once per battle
	function self.afterBattleEnds()
		-- [ADD CODE HERE]
		restoreCappedMons()

		console.log("Battle Ends")
		if appliedPostRivalProgression then
			return
		end

		local labScene = getVar(VAR_MAP_SCENE_PALLET_TOWN_PROFESSOR_OAKS_LAB)
		console.log("Labscene: " .. labScene)
		-- Adjust this depending on what scene value the game has after the starter battle.
		if labScene < 6 then
			applyPostRivalProgression()
			console.log("Just finished rival Battle")
			appliedPostRivalProgression = true
		end
	end

	-- [Bizhawk only] Executed each frame (60 frames per second)
	-- CAUTION: Avoid unnecessary calculations here, as this can easily affect performance.
	function self.inputCheckBizhawk()
		-- Uncomment to use, otherwise leave commented out
			-- local mouseInput = input.getmouse() -- lowercase 'input' pulls directly from Bizhawk API
			-- local joypadButtons = Input.getJoypadInputFormatted() -- uppercase 'Input' uses Tracker formatted input
		-- [ADD CODE HERE]
	end

	-- [MGBA only] Executed each frame (60 frames per second)
	-- CAUTION: Avoid unnecessary calculations here, as this can easily affect performance.
	function self.inputCheckMGBA()
		-- Uncomment to use, otherwise leave commented out
			-- local joypadButtons = Input.getJoypadInputFormatted()
		-- [ADD CODE HERE]
	end

	-- Executed each frame of the game loop, after most data from game memory is read in but before any natural redraw events occur
	-- CAUTION: Avoid code here if possible, as this can easily affect performance. Most Tracker updates occur at 30-frame intervals, some at 10-frame.
	function self.afterEachFrame()
		-- [ADD CODE HERE]
		local labScene = getVar(VAR_MAP_SCENE_PALLET_TOWN_PROFESSOR_OAKS_LAB)

		if labScene < 6 then
			clearRivalBattleTutorial()
		end
	end

	return self
end
return FastStart