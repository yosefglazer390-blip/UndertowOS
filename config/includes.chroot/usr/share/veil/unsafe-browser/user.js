// Undertow Unsafe Browser: a throwaway Firefox profile for signing in to Wi-Fi.
user_pref("browser.startup.homepage", "file:///usr/share/veil/unsafe-browser/start.html");
user_pref("browser.startup.page", 1);
user_pref("browser.newtabpage.enabled", false);
user_pref("browser.newtab.url", "about:blank");
user_pref("browser.privatebrowsing.autostart", true);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("trailhead.firstrun.didSeeAboutWelcome", true);
user_pref("datareporting.policy.dataSubmissionPolicyBypassNotification", true);
user_pref("datareporting.healthreport.uploadEnabled", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("toolkit.telemetry.enabled", false);
user_pref("app.shield.optoutstudies.enabled", false);
user_pref("app.normandy.enabled", false);
user_pref("app.update.enabled", false);
user_pref("extensions.update.enabled", false);
user_pref("browser.search.suggest.enabled", false);
user_pref("browser.urlbar.suggest.searches", false);
user_pref("signon.rememberSignons", false);
user_pref("browser.download.useDownloadDir", false);
// Straight out: no proxy, no DNS-over-HTTPS (Wi-Fi login pages need the network's DNS)
user_pref("network.proxy.type", 0);
user_pref("network.trr.mode", 5);
// Firefox's own "you need to log in to this network" detection is exactly what we want here
user_pref("network.captive-portal-service.enabled", true);
user_pref("network.connectivity-service.enabled", true);
// The red window frame (userChrome.css)
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);
user_pref("browser.theme.toolbar-theme", 0);
