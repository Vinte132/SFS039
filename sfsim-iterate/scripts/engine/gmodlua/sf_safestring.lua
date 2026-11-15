-- copied by tools/gen_gmodlib_map.py from StarfallEx lua/starfall/sflib.lua (SF.SafeStringLib)
	local function checkregex(data, pattern)
		local limits = {[0] = 50000000, 15000, 500, 150, 70, 40} -- Worst case is about 200ms
		local stripped, nrepl, nrepl2
		-- strip escaped things
		stripped, nrepl = string.gsub(pattern, "%%.", "")
		-- strip bracketed things
		stripped, nrepl2 = string.gsub(stripped, "%[.-%]", "")
		-- strip captures
		stripped = string.gsub(stripped, "[()]", "")
		-- Find extenders
		local n = 0 for i in string.gmatch(stripped, "[%+%-%*]") do n = n + 1 end
		local msg
		if n<=#limits then
			if #data*(#stripped + nrepl - n + nrepl2)>limits[n] then msg = n.." ext search length too long ("..limits[n].." max)" else return end
		else
			msg = "too many extenders"
		end
		SF.Throw("Regex is too complex! " .. msg, 3)
	end
	SF.CheckPattern = checkregex

	local checkluatype = SF.CheckLuaType
	local string_library = {}
	string_library.byte = string.byte
	string_library.char = string.char
	string_library.comma = string.Comma string_library.Comma = string.Comma
	string_library.dump = string.dump
	string_library.endsWith = string.EndsWith string_library.EndsWith = string.EndsWith
	function string_library.format(s, ...)
		checkluatype(s, TYPE_STRING)
		for i=1, select("#",...) do
			if istable(select(i, ...)) then SF.Throw("Cannot use table in string.format!", 2) end
		end
		return string.format(s, ...)
	end
	string_library.formattedTime = string.FormattedTime string_library.FormattedTime = string.FormattedTime
	string_library.getChar = string.GetChar string_library.GetChar = string.GetChar
	string_library.getExtensionFromFilename = string.GetExtensionFromFilename string_library.GetExtensionFromFilename = string.GetExtensionFromFilename
	string_library.getFileFromFilename = string.GetFileFromFilename string_library.GetFileFromFilename = string.GetFileFromFilename
	string_library.getPathFromFilename = string.GetPathFromFilename string_library.GetPathFromFilename = string.GetPathFromFilename
	function string_library.explode(pattern, data, withpattern)
		if withpattern then
			checkluatype(data, TYPE_STRING)
			checkluatype(pattern, TYPE_STRING)
			checkregex(data, pattern)
		end
		return string.Explode(pattern, data, withpattern)
	end
	string_library.Explode = string_library.explode
	function string_library.find(data, pattern, start, noPatterns)
		if not noPatterns then
			checkluatype(data, TYPE_STRING)
			checkluatype(pattern, TYPE_STRING)
			checkregex(data, pattern)
		end
		return string.find(data, pattern, start, noPatterns)
	end
	function string_library.match(data, pattern, start)
		checkluatype(data, TYPE_STRING)
		checkluatype(pattern, TYPE_STRING)
		checkregex(data, pattern)
		return string.match(data, pattern, start)
	end
	function string_library.gmatch(data, pattern)
		checkluatype(data, TYPE_STRING)
		checkluatype(pattern, TYPE_STRING)
		checkregex(data, pattern)
		return string.gmatch(data, pattern)
	end
	string_library.gfind = string_library.gmatch
	function string_library.gsub(data, pattern, replacement, max)
		if debug.getinfo(128) then error("stack overflow") end
		checkluatype(data, TYPE_STRING)
		checkluatype(pattern, TYPE_STRING)
		checkregex(data, pattern)
		return string.gsub(data, pattern, replacement, max)
	end
	string_library.implode = string.Implode string_library.Implode = string.Implode
	local function javascriptSafe(str)
		checkluatype(str, TYPE_STRING)
		return string.JavascriptSafe(str)
	end
	string_library.replace = string.Replace string_library.Replace = string.Replace
	string_library.javascriptSafe = javascriptSafe string_library.JavascriptSafe = javascriptSafe
	string_library.left = string.Left string_library.Left = string.Left
	string_library.len = string.len
	string_library.lower = string.lower
	string_library.niceSize = string.NiceSize string_library.NiceSize = string.NiceSize
	string_library.niceTime = string.NiceTime string_library.NiceTime = string.NiceTime
	local function patternSafe(str)
		checkluatype(str, TYPE_STRING)
		return string.PatternSafe(str)
	end
	string_library.patternSafe = patternSafe string_library.PatternSafe = patternSafe
	string_library.reverse = string.reverse
	string_library.right = string.Right string_library.Right = string.Right
	string_library.setChar = string.SetChar string_library.SetChar = string.SetChar
	string_library.split = string.Split string_library.Split = string.Split
	string_library.startWith = string.StartWith string_library.StartWith = string.StartWith
	string_library.startsWith = string.StartsWith string_library.StartsWith = string.StartsWith
	string_library.stripExtension = string.StripExtension string_library.StripExtension = string.StripExtension
	string_library.sub = string.sub
	string_library.toMinutesSeconds = string.ToMinutesSeconds string_library.ToMinutesSeconds = string.ToMinutesSeconds
	string_library.toMinutesSecondsMilliseconds = string.ToMinutesSecondsMilliseconds string_library.ToMinutesSecondsMilliseconds = string.ToMinutesSecondsMilliseconds
	string_library.toTable = string.ToTable string_library.ToTable = string.ToTable
	function string_library.trim(str, c)
		if c~=nil then checkluatype(c, TYPE_STRING) c=c.."*" else c="%s*" end checkregex(str, c)
		local _, start = string.find(str, "^"..c)
		local stop = string.find(str, c.."$")
		return string.sub(str, start + 1, stop - 1)
	end
	string_library.Trim = string_library.trim
	function string_library.trimLeft(str, c)
		if c~=nil then checkluatype(c, TYPE_STRING) c=c.."*" else c="%s*" end checkregex(str, c)
		local _, start = string.find(str, "^"..c)
		return string.sub(str, start + 1)
	end
	string_library.TrimLeft = string_library.trimLeft
	function string_library.trimRight(str, c)
		if c~=nil then checkluatype(c, TYPE_STRING) c=c.."*" else c="%s*" end checkregex(str, c)
		local stop = string.find(str, c.."$")
		return string.sub(str, 1, stop - 1)
	end
	string_library.TrimRight = string_library.trimRight
	string_library.upper = string.upper
	string_library.normalizePath = SF.NormalizePath

	--UTF8 part
	string_library.utf8char = utf8.char
	string_library.utf8codepoint = utf8.codepoint
	string_library.utf8codes = utf8.codes
	string_library.utf8force = utf8.force
	string_library.utf8len = utf8.len
	string_library.utf8offset = utf8.offset

	local max_rep = 1000000
	function string_library.rep(str, rep, sep)
		if #str*rep+(sep and #sep or 0)*rep > max_rep then SF.Throw("Max string.rep length is " .. max_rep, 2) end

		return string.rep(str, rep, sep)
	end
	SF.SafeStringLib = string_library
