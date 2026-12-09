local record ffi
	record CData
		metamethod __index: function(CData, integer): CData
	end

	os: string
	arch: string

	cdef: function(string)
	load: function(string, ? boolean): any
	new: function(string, ...: any): CData
	string: function(CData, ? any): string
end

return ffi
