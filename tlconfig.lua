-- For teal-language-server, which only reads tlconfig.lua from the folder the
-- editor opened. Builds use each day's own tlconfig.lua (make runs in there).
return {
	include_dir = { "day8/src", "day8/types" },
	gen_target = "5.1",
	gen_compat = "off",
}
