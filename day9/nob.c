#define NOB_IMPLEMENTATION
#define NOB_STRIP_PREFIX
#include "nob.h"

#define SRC_DIR   "src"
#define BUILD_DIR "build"

#ifdef _WIN32
#    define DEFAULT_TL "tl.bat"
#else
#    define DEFAULT_TL "tl"
#endif

static const char *tool(const char *env, const char *fallback)
{
    const char *value = getenv(env);
    return value && *value ? value : fallback;
}

static bool list_sources(File_Paths *sources)
{
    File_Paths entries = {0};
    if (!read_entire_dir(SRC_DIR, &entries)) return false;
    for (size_t i = 0; i < entries.count; ++i) {
        String_View name = sv_from_cstr(entries.items[i]);
        if (sv_end_with(name, ".tl") && !sv_end_with(name, ".d.tl")) {
            da_append(sources, temp_sprintf("%s/%s", SRC_DIR, entries.items[i]));
        }
    }
    da_free(entries);
    if (sources->count == 0) {
        nob_log(ERROR, "no Teal sources found in %s/", SRC_DIR);
        return false;
    }
    return true;
}

static bool build(void)
{
    File_Paths sources = {0};
    if (!list_sources(&sources)) return false;
    if (!mkdir_if_not_exists(BUILD_DIR)) return false;

    File_Paths inputs = {0};
    da_append_many(&inputs, sources.items, sources.count);
    da_append(&inputs, "types/ffi.d.tl");
    da_append(&inputs, "tlconfig.lua");

    Cmd cmd = {0};
    bool ok = true;
    for (size_t i = 0; ok && i < sources.count; ++i) {
        const char *src = sources.items[i];
        const char *name = path_name(src);
        const char *out = temp_sprintf("%s/%.*s.lua", BUILD_DIR, (int)(strlen(name) - 3), name);

        int rebuild = needs_rebuild(out, inputs.items, inputs.count);
        if (rebuild < 0) { ok = false; break; }
        if (rebuild == 0) continue;

        cmd_append(&cmd, tool("TL", DEFAULT_TL), "gen", "--check", "-o", out, src);
        ok = cmd_run(&cmd);
    }

    cmd_free(cmd);
    da_free(inputs);
    da_free(sources);
    return ok;
}

static bool luajit(const char *script, const char *arg)
{
    Cmd cmd = {0};
    cmd_append(&cmd, tool("LUAJIT", "luajit"), script);
    if (arg) cmd_append(&cmd, arg);
    bool ok = cmd_run(&cmd);
    cmd_free(cmd);
    return ok;
}

static bool clean(void)
{
    if (!file_exists(BUILD_DIR)) return true;
    File_Paths entries = {0};
    if (!read_entire_dir(BUILD_DIR, &entries)) return false;
    bool ok = true;
    for (size_t i = 0; ok && i < entries.count; ++i) {
        const char *name = entries.items[i];
        if (strcmp(name, ".") == 0 || strcmp(name, "..") == 0) continue;
        ok = delete_file(temp_sprintf("%s/%s", BUILD_DIR, name));
    }
    da_free(entries);
    return ok && delete_file(BUILD_DIR);
}

static void usage(const char *program)
{
    fprintf(stderr, "usage: %s [build | run [input] | clean]\n", program);
}

int main(int argc, char **argv)
{
    GO_REBUILD_URSELF(argc, argv);

    const char *program = shift(argv, argc);
    const char *command = argc > 0 ? shift(argv, argc) : "build";

    if (strcmp(command, "build") == 0) {
        return build() ? 0 : 1;
    }
    if (strcmp(command, "run") == 0) {
        const char *input = argc > 0 ? shift(argv, argc) : NULL;
        return build() && luajit(BUILD_DIR "/main.lua", input) ? 0 : 1;
    }
    if (strcmp(command, "clean") == 0) {
        return clean() ? 0 : 1;
    }

    usage(program);
    return 1;
}
