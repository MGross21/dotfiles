{
  product = "G08_4K_US";
  takeHome = true;
  clockScreensaver = false; # leaves the current screensaver

  launcher = {
    theme = "tomorrow-night-burns";
    liveTv = "com.tcl.tv";

    # User apps missing from home and more are uninstalled.
    apps = {
      home = [
        "com.google.android.youtube.tv"
        "com.disney.disneyplus"
        "tv.twitch.android.app"
        "com.netflix.ninja"
        "com.peacocktv.peacockandroid"
        "com.spotify.tv.android"
      ];
      more = [
        "com.amazon.amazonvideo.livingroom"
        "com.tubitv"
        "com.hulu.livingroomplus"
        "com.instagram.airwave"
      ];
      hidden = [
        "com.android.tv.settings"
        "com.tcl.suspension"
      ];
    };

    labels = {
      "com.tcl.tv" = "Live TV";
      "com.tcl.ui_mediaCenter" = "Media Player";
      "com.android.vending" = "Play Store";
      "com.peacocktv.peacockandroid" = "Peacock";
    };

    # Arcticons names. Apps missing here get a generic icon.
    icons = {
      "com.amazon.amazonvideo.livingroom" = "amazon_prime_video";
      "com.android.vending" = "google_play_store";
      "com.disney.disneyplus" = "disney";
      "com.google.android.youtube.tv" = "youtube";
      "com.google.android.youtube.tvmusic" = "youtube_music";
      "com.hulu.livingroomplus" = "hulu";
      "com.instagram.airwave" = "instagram";
      "com.netflix.ninja" = "netflix";
      "com.peacocktv.peacockandroid" = "peacock";
      "com.spotify.tv.android" = "spotify";
      "com.tcl.tv" = "tv";
      "com.tcl.ui_mediaCenter" = "mediaplayer";
      "com.tubitv" = "tubi";
      "tv.twitch.android.app" = "twitch";
    };

    # Remote buttons by keycode.
    keys = {
      "190" = "com.google.android.youtube.tv";
      "4062" = "com.netflix.ninja";
      "4099" = "com.amazon.amazonvideo.livingroom";
    };
  };

  disabled = [
    "com.android.adservices.api"
    "com.android.federatedcompute.services"
    "com.android.ondevicepersonalization.services"
    "com.android.printspooler"
    "com.android.tv.feedbackconsent"
    "com.google.android.feedback"
    "com.google.android.onetimeinitializer"
    "com.google.android.play.games"
    "com.google.android.syncadapters.calendar"
    "com.tcl.browser"
    "com.tcl.channelplus"
    "com.tcl.dashboard"
    "com.tcl.esticker"
    "com.tcl.exhibit"
    "com.tcl.hearaid"
    "com.tcl.hotelmenu"
    "com.tcl.logkit"
    "com.tcl.messagebox"
    "com.tcl.ocean.instructions"
    "com.tcl.repairguide"
    "com.tcl.smartalexa"
    "com.tcl.t_solo"
    "com.tcl.tv.plus"
    "com.tcl.tv.tclhome_passive"
    "com.tcl.usercenter"
  ];

  # Disabled in this order once takeHome has succeeded.
  stockHome = [
    "com.google.android.tungsten.setupwraith"
    "com.google.android.apps.tv.launcherx"
  ];
}
