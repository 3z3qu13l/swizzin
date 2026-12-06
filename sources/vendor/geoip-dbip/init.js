// DB-IP's licence (CC BY 4.0) asks for a link on the pages that show its data: the geoip plugin's countries
if (thePlugins.isInstalled("geoip")) {
	plugin.addPaneToStatusbar("geoip-dbip-pane",
		$("<div>").append($("<a>").attr({ href: "https://db-ip.com", target: "_blank", rel: "noopener noreferrer" })
			.text("IP Geolocation by DB-IP")));
}

plugin.onRemove = function () {
	plugin.removePaneFromStatusbar("geoip-dbip-pane");
};
