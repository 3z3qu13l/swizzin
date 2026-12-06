// DB-IP's licence (CC BY 4.0) asks for a link on the pages that show its data: the geoip plugin's countries.
// Also on small screens, where ruTorrent hides the bottom bar's other cells
if (thePlugins.isInstalled("geoip")) {
	plugin.addPaneToStatusbar("geoip-dbip-pane",
		$("<div>").append($("<a>").attr({ href: "https://db-ip.com", target: "_blank", rel: "noopener noreferrer" })
			.text("IP Geolocation by DB-IP")), 0, true);
}

plugin.onRemove = function () {
	plugin.removePaneFromStatusbar("geoip-dbip-pane");
};
