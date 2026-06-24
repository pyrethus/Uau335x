local addonName, ns = ...
local XShowcase = ns.addon

XShowcase.testSuites = XShowcase.testSuites or {}
XShowcase.testSuiteOrder = XShowcase.testSuiteOrder or {}
XShowcase.lastResults = XShowcase.lastResults or {}

local function NowMs()
	if debugprofilestop then
		return debugprofilestop()
	end
	if GetTime then
		return GetTime() * 1000
	end
	return 0
end

local function NormalizeResult(test, result)
	result = result or {}
	result.id = result.id or test.id
	result.name = result.name or test.name or test.id
	result.status = result.status or "fail"
	result.message = result.message or "No result returned."
	return result
end

function XShowcase:RegisterTestSuite(suite)
	if not suite or not suite.id then
		return
	end
	if not self.testSuites[suite.id] then
		self.testSuiteOrder[#self.testSuiteOrder + 1] = suite.id
	end
	suite.tests = suite.tests or {}
	self.testSuites[suite.id] = suite
end

function XShowcase:Pass(message, details)
	return { status = "pass", message = message or "OK", details = details }
end

function XShowcase:Fail(message, details)
	return { status = "fail", message = message or "Failed", details = details }
end

function XShowcase:Skip(message, details)
	return { status = "skip", message = message or "Skipped", details = details }
end

function XShowcase:RunTestCase(suite, test)
	local started = NowMs()
	local ok, result = pcall(test.run, self, test, suite)
	local elapsed = NowMs() - started

	if ok then
		result = NormalizeResult(test, result)
	else
		result = {
			id = test.id,
			name = test.name or test.id,
			status = "fail",
			message = "Lua error while running test.",
			details = tostring(result),
		}
	end

	result.suiteId = suite.id
	result.suiteName = suite.name or suite.id
	result.elapsedMs = elapsed
	return result
end

function XShowcase:RunSuite(suiteId)
	local suite = self.testSuites[suiteId]
	local results = {}
	if not suite then
		results[1] = { id = tostring(suiteId or ""), name = "Unknown suite", suiteId = tostring(suiteId or ""), suiteName = "Unknown suite", status = "fail", message = "Unknown test suite." }
		self.lastResults = results
		return results
	end

	if self.RefreshRuntime then
		self:RefreshRuntime()
	end

	for i = 1, #suite.tests do
		results[#results + 1] = self:RunTestCase(suite, suite.tests[i])
	end

	self.lastResults = results
	return results
end

function XShowcase:RunTest(testId)
	local results = {}
	if self.RefreshRuntime then
		self:RefreshRuntime()
	end

	for i = 1, #self.testSuiteOrder do
		local suite = self.testSuites[self.testSuiteOrder[i]]
		for j = 1, #(suite.tests or {}) do
			local test = suite.tests[j]
			if test.id == testId then
				results[#results + 1] = self:RunTestCase(suite, test)
				self.lastResults = results
				return results
			end
		end
	end

	results[1] = { id = tostring(testId or ""), name = "Unknown test", suiteId = "unknown", suiteName = "Unknown", status = "fail", message = "Unknown test id." }
	self.lastResults = results
	return results
end

function XShowcase:RunAllTests()
	local results = {}
	if self.RefreshRuntime then
		self:RefreshRuntime()
	end

	for i = 1, #self.testSuiteOrder do
		local suite = self.testSuites[self.testSuiteOrder[i]]
		for j = 1, #(suite.tests or {}) do
			results[#results + 1] = self:RunTestCase(suite, suite.tests[j])
		end
	end

	self.lastResults = results
	return results
end

function XShowcase:SummarizeResults(results)
	local summary = { pass = 0, fail = 0, skip = 0, total = 0 }
	results = results or self.lastResults or {}
	for i = 1, #results do
		local status = results[i].status or "fail"
		summary[status] = (summary[status] or 0) + 1
		summary.total = summary.total + 1
	end
	return summary
end

function XShowcase:BuildReport(results)
	results = results or self.lastResults or {}
	local runtime = self:GetRuntime()
	local summary = self:SummarizeResults(results)
	local lines = {}

	lines[#lines + 1] = "XShowcase Report"
	lines[#lines + 1] = "Addon version: " .. tostring(self.version)
	lines[#lines + 1] = "Runtime loaded: " .. (runtime.loaded and "yes" or "no")
	lines[#lines + 1] = "Client type: " .. tostring(runtime.clientType or "unknown")
	lines[#lines + 1] = "Uau335x version: " .. tostring(runtime.version or "n/a")
	lines[#lines + 1] = string.format("Feature mask: 0x%08X", tonumber(runtime.featureMask) or 0)
	lines[#lines + 1] = "Features: " .. tostring(runtime.featureText or "none")
	lines[#lines + 1] = string.format("Summary: %d total, %d pass, %d fail, %d skip", summary.total, summary.pass or 0, summary.fail or 0, summary.skip or 0)
	lines[#lines + 1] = ""

	for i = 1, #results do
		local r = results[i]
		lines[#lines + 1] = string.format("[%s] %s :: %s - %s", string.upper(r.status or "fail"), tostring(r.suiteId or "?"), tostring(r.id or "?"), tostring(r.message or ""))
		if r.details and r.details ~= "" then
			lines[#lines + 1] = "  details: " .. tostring(r.details)
		end
	end

	return table.concat(lines, "\n")
end

function XShowcase:ListTestIds()
	local lines = {}
	for i = 1, #self.testSuiteOrder do
		local suite = self.testSuites[self.testSuiteOrder[i]]
		lines[#lines + 1] = "Suite: " .. suite.id .. " — " .. (suite.name or suite.id)
		for j = 1, #(suite.tests or {}) do
			local test = suite.tests[j]
			lines[#lines + 1] = "  " .. test.id .. " — " .. (test.name or test.id)
		end
	end
	return table.concat(lines, "\n")
end
