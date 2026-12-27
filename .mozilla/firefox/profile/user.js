// Firefox user.js - Minimal essential privacy settings
// Copy this to ~/.mozilla/firefox/[profile-id]/user.js or run install_firefox.sh

// ─── Telemetry & Data Collection ────────────────────────────────────────────
user_pref("toolkit.telemetry.enabled", false);
user_pref("toolkit.telemetry.archive.enabled", false);
user_pref("toolkit.telemetry.reportingpolicy.firstRun", false);
user_pref("datareporting.policy.dataSubmissionPolicyAcceptedVersion", 2);
user_pref("datareporting.policy.dataSubmissionPolicyNotifiedTime", "1");
user_pref("app.shield.optoutstudies.enabled", false);
user_pref("app.normandy.enabled", false);

// ─── Sponsored Content ─────────────────────────────────────────────
user_pref("browser.newtabpage.activity-stream.showSponsored", false);
user_pref("browser.newtabpage.activity-stream.showSponsoredTopSites", false);

// ─── Security ────────────────────────────────────────────────────────────────
user_pref("dom.security.https_only_mode", true);
user_pref("privacy.trackingprotection.enabled", true);
user_pref("privacy.trackingprotection.socialtracking.enabled", true);

// ─── Startup ─────────────────────────────────────────────────────────────────
user_pref("browser.startup.homepage", "about:blank");
