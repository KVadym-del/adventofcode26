RIO_OK                      = 0
RIO_ERROR_FILE_NOT_FOUND    = 1
RIO_ERROR_FILE_IS_DIRECTORY = 2
RIO_ERROR_FILE_TOO_LARGE    = 3
RIO_ERROR_OUT_OF_MEMORY     = 4
RIO_ERROR_READ_FAILED       = 5
RIO_ERROR_WRITE_FAILED      = 6
RIO_ERROR_MAP_FAILED        = 7
RIO_ERROR_IO_RING_FAILED    = 8
RIO_ERROR_INVALID_ARGUMENT  = 9
RIO_ERROR_UNKNOWN           = 10

; rio_status rio_read(const char* path, const rio_read_options* options, rio_file_data** out);
extrn rio_read
; void* rio_file_data_bytes(rio_file_data* data);
extrn rio_file_data_bytes
; size_t rio_file_data_size(const rio_file_data* data);
extrn rio_file_data_size
; void rio_file_data_free(rio_file_data* data);
extrn rio_file_data_free
; const char* rio_last_error_message(void);
extrn rio_last_error_message
