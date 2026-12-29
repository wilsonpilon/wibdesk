ProjName = "wibbench";
ProjModules = [
	"bench",
	"..\\wib_desktop\\src\\wib_video",
	"..\\wib_desktop\\src\\wib_font6x8",
	"..\\wib_desktop\\src\\wib_screen",
];
LibModules = [ "system", "bios", "vdp" ];
Machine = "2";
Target = "DOS2";
AddSources = [ "..\\..\\..\\src\\wib_render_z80.s" ];
