ProjName = "wib_m1";
ProjModules = [
	"src/main",
	"src/wib_video",
	"src/wib_font6x8",
	"src/wib_screen",
];
LibModules = [ "system", "bios", "vdp" ];
Machine = "2";
Target = "DOS2";
AddSources = [ "../../../src/wib_render_z80.s" ];
