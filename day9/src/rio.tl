local ffi = require("ffi")

ffi.cdef[[
typedef int32_t rio_status;
typedef struct rio_read_options rio_read_options;
typedef struct rio_file_data rio_file_data;

const char* rio_status_name(rio_status status);
const char* rio_last_error_message(void);

rio_status rio_read(const char* path, const rio_read_options* options, rio_file_data** out);
void*      rio_file_data_bytes(rio_file_data* data);
size_t     rio_file_data_size(const rio_file_data* data);
void       rio_file_data_free(rio_file_data* data);
]]

local type CData = ffi.CData

local record Lib
	rio_status_name: function(integer): CData
	rio_last_error_message: function(): CData
	rio_read: function(string, CData, CData): integer
	rio_file_data_bytes: function(CData): CData
	rio_file_data_size: function(CData): CData
	rio_file_data_free: function(CData)
end

local record rio
	VERSION: string
	OK: integer
end

rio.VERSION = "0.1.0"
rio.OK = 0

local function default_library(): string
	local here = debug.getinfo(1, "S").source:match("^@(.*[/\\])") or "./"
	local root = here .. "../vendor/rio-" .. rio.VERSION
	if ffi.os == "Windows" then
		return root .. "-windows-shared-portable/bin/rio.dll"
	end
	return root .. "-linux-shared-portable/lib/librio.so"
end

local lib = ffi.load(os.getenv("RIO_LIB") or default_library()) as Lib

local function last_error(status: integer): string
	local message = ffi.string(lib.rio_last_error_message())
	if message == "" then
		return ffi.string(lib.rio_status_name(status))
	end
	return message
end

function rio.read_file(path: string): string, string
	local out = ffi.new("rio_file_data*[1]")
	local status = lib.rio_read(path, nil, out)
	if status ~= rio.OK then
		return nil, last_error(status)
	end

	local data = out[0]
	local text = ffi.string(lib.rio_file_data_bytes(data), lib.rio_file_data_size(data))
	lib.rio_file_data_free(data)
	return text
end

return rio
