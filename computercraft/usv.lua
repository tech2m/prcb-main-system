local scriptDirectory = fs.getDir(shell.getRunningProgram())
local config = dofile(fs.combine(scriptDirectory, "config.lua"))
local pollInterval = config.pollInterval or 1

local function readState()
	local batteryRow1 = redstone.getAnalogInput(config.inputs.batteryRow1)
	local batteryRow2 = redstone.getAnalogInput(config.inputs.batteryRow2)
	local batteryLevel = math.floor(((batteryRow1 + batteryRow2) / 30) * 100 + 0.5)

	return {
		deviceId = config.deviceId,
		inUse = redstone.getInput(config.inputs.inUse),
		batteryLevel = batteryLevel,
	}
end

local function statesMatch(first, second)
	return first ~= nil
		and second ~= nil
		and first.inUse == second.inUse
		and first.batteryLevel == second.batteryLevel
end

local lastSentState = nil
local pendingState = nil
local retryTimer = nil
local pollTimer = nil

local function scheduleRetry()
	if retryTimer == nil then
		retryTimer = os.startTimer(config.retryDelay)
	end
end

local function sendState(state)
	local requestOk, response, requestError = pcall(
		http.post,
		config.apiUrl,
		textutils.serializeJSON(state),
		{
			["Content-Type"] = "application/json",
			["Accept"] = "application/json",
		}
	)

	if not requestOk then
		print("USV API request failed: " .. tostring(response))
		return false
	end

	if response == nil then
		print("USV API request failed: " .. tostring(requestError))
		return false
	end

	local statusCode = response.getResponseCode()
	response.close()

	if statusCode < 200 or statusCode >= 300 then
		print("USV API returned HTTP " .. tostring(statusCode))
		return false
	end

	print("USV state sent (HTTP " .. tostring(statusCode) .. ")")
	return true
end

local function publish(state)
	if sendState(state) then
		lastSentState = state
		pendingState = nil
		if retryTimer ~= nil then
			os.cancelTimer(retryTimer)
			retryTimer = nil
		end
	else
		pendingState = state
		scheduleRetry()
	end
end

local function checkState()
	local currentState = readState()
	if statesMatch(currentState, lastSentState) then
		pendingState = nil
		if retryTimer ~= nil then
			os.cancelTimer(retryTimer)
			retryTimer = nil
		end
	elseif not statesMatch(currentState, pendingState) then
		publish(currentState)
	end
end

if http == nil or http.post == nil then
	error("ComputerCraft HTTP is disabled; enable it in the server configuration")
end

publish(readState())
pollTimer = os.startTimer(pollInterval)

while true do
	local event, eventValue = os.pullEvent()

	if event == "redstone" then
		checkState()
	elseif event == "timer" and eventValue == pollTimer then
		pollTimer = os.startTimer(pollInterval)
		checkState()
	elseif event == "timer" and eventValue == retryTimer then
		retryTimer = nil
		if pendingState ~= nil then
			publish(pendingState)
		end
	end
end
