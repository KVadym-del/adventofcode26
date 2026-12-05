module rio;

alias Status = int;
const Status OK                      = 0;
const Status ERROR_FILE_NOT_FOUND    = 1;
const Status ERROR_FILE_IS_DIRECTORY = 2;
const Status ERROR_FILE_TOO_LARGE    = 3;
const Status ERROR_OUT_OF_MEMORY     = 4;
const Status ERROR_READ_FAILED       = 5;
const Status ERROR_WRITE_FAILED      = 6;
const Status ERROR_MAP_FAILED        = 7;
const Status ERROR_IO_RING_FAILED    = 8;
const Status ERROR_INVALID_ARGUMENT  = 9;
const Status ERROR_UNKNOWN           = 10;

alias Strategy = int;
const Strategy STRATEGY_AUTO   = 0;
const Strategy STRATEGY_SMALL  = 1;
const Strategy STRATEGY_MEDIUM = 2;
const Strategy STRATEGY_MAPPED = 3;
const Strategy STRATEGY_HUGE   = 4;
const Strategy STRATEGY_BATCH  = 5;

alias Access = int;
const Access ACCESS_SEQUENTIAL = 0;
const Access ACCESS_RANDOM     = 1;
const Access ACCESS_REUSE      = 2;

alias DirectIo = int;
const DirectIo DIRECT_IO_AUTO   = 0;
const DirectIo DIRECT_IO_ALWAYS = 1;
const DirectIo DIRECT_IO_NEVER  = 2;

struct ReadOptions
{
	uint     struct_size;
	Strategy strategy;
	Access   access;
	DirectIo direct_io;
	ulong    small_max;
	ulong    huge_min;
	ulong    direct_min;
	ulong    batch_min_files;
	ulong    chunk_size;
	uint     queue_depth;
	uint     reserved;
}

// Opaque `rio_file_data*`.
typedef FileData = void*;

extern fn void read_options_init(ReadOptions* options) @cname("rio_read_options_init");

extern fn uint version() @cname("rio_version");
extern fn ZString version_string() @cname("rio_version_string");
extern fn ZString status_name(Status status) @cname("rio_status_name");
extern fn ZString strategy_name(Strategy strategy) @cname("rio_strategy_name");

extern fn Status last_error_code() @cname("rio_last_error_code");
extern fn ZString last_error_message() @cname("rio_last_error_message");
extern fn int last_error_os_code() @cname("rio_last_error_os_code");
extern fn void clear_error() @cname("rio_clear_error");

extern fn Status read(ZString path, ReadOptions* options, FileData* out) @cname("rio_read");
extern fn void* file_data_bytes(FileData data) @cname("rio_file_data_bytes");
extern fn usz file_data_size(FileData data) @cname("rio_file_data_size");
extern fn Strategy file_data_strategy(FileData data) @cname("rio_file_data_strategy");
extern fn void file_data_free(FileData data) @cname("rio_file_data_free");

faultdef READ_FAILED;


fn File? read_file(String path)
{
	FileData data;
	Status status;
	@pool()
	{
		status = read(path.zstr_tcopy(), null, &data);
	};
	if (status != OK) return READ_FAILED~;
	return { data };
}

fn char[] File.bytes(&self)
{
	return ((char*)file_data_bytes(self.data))[:file_data_size(self.data)];
}

fn String File.text(&self) => (String)self.bytes();

fn void File.free(&self)
{
	file_data_free(self.data);
	self.data = (FileData)null;
}
