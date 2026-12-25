-- https://wiki.hypr.land/Configuring/Basics/Autostart/

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    hl.exec_cmd('[ -n "$QT_QPA_PLATFORMTHEME" ] && systemctl --user import-environment QT_QPA_PLATFORMTHEME')
end)
