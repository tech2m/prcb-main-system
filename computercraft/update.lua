local GITHUB_OWNER = "tech2m"
local GITHUB_REPOSITORY = "prcb-main-system"
local GITHUB_BRANCH = "main"

local FILES = {
	"usv.lua",
	"update.lua",
}

local DEFAULT_CONFIG = [[return {
	apiUrl = "https://your-server.example/api/usv",
	deviceId = "usv-1",
	retryDelay = 10,
	inputs = {
		inUse = "left",
		batteryRow1 = "back",
		batteryRow2 = "right",
	},
}
]]

if http == nil or http.get == nil then
	error("ComputerCraft HTTP is disabled; enable it in the server configuration")
end

if GITHUB_OWNER == "YOUR_GITHUB_USERNAME" then
	error("Set GITHUB_OWNER in update.lua to your GitHub username or organization")
end

local scriptDirectory = fs.getDir(shell.getRunningProgram())
local filesToWrite = {}

local function readLocalFile(path)
	if not fs.exists(path) then
		return nil
	end

	local handle = fs.open(path, "r")
	if handle == nil then
		error("Could not read " .. path)
	end
	local content = handle.readAll()
	handle.close()
	return content
end

local function downloadFile(filename)
	local url = "https://raw.githubusercontent.com/"
		.. GITHUB_OWNER
		.. "/"
		.. GITHUB_REPOSITORY
		.. "/"
		.. GITHUB_BRANCH
		.. "/computercraft/"
		.. filename

	local requestOk, response, requestError = pcall(http.get, url)
	if not requestOk then
		return nil, tostring(response)
	end
	if response == nil then
		return nil, tostring(requestError)
	end

	local statusCode = response.getResponseCode()
	local content = response.readAll()
	response.close()

	if statusCode < 200 or statusCode >= 300 then
		return nil, "GitHub returned HTTP " .. tostring(statusCode)
	end

	return content
end

local configPath = fs.combine(scriptDirectory, "config.lua")
if not fs.exists(configPath) then
	local configHandle = fs.open(configPath, "w")
	if configHandle == nil then
		error("Could not create " .. configPath)
	end
	configHandle.write(DEFAULT_CONFIG)
	configHandle.close()
	print("Created local config.lua; edit it before starting usv.lua")
end

for _, filename in ipairs(FILES) do
	local destination = fs.combine(scriptDirectory, filename)
	local content, downloadError = downloadFile(filename)
	if content == nil then
		error("Could not download " .. filename .. ": " .. tostring(downloadError))
	end

	if readLocalFile(destination) == content then
		print(filename .. " is already up to date")
	else
		table.insert(filesToWrite, {
			path = destination,
			content = content,
		})
	end
end

for _, file in ipairs(filesToWrite) do
	local handle = fs.open(file.path, "w")
	if handle == nil then
		error("Could not write " .. file.path)
	end
	handle.write(file.content)
	handle.close()
	print("Updated " .. file.path)
end

print("ComputerCraft files are up to date")
